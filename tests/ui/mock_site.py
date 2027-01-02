#!/usr/bin/env python3
"""A made-up imageboard for UI tests: a 4chan-style site, a LynxChan site and
a Danbooru-style booru, with generated pictures and clips.

    mock_site.py PORT MEDIA_DIR

serves the 4chan-style site on PORT, LynxChan on PORT+1 and the booru on
PORT+2, all on 127.0.0.1. `mock_site.py --media MEDIA_DIR` only makes the
media. Needs ffmpeg the first time, to make the media.

Special boards: /empty/ has no threads, /err/ always answers 500, /big/ has a
1200-post thread. POST /_control {"more": n} adds n posts to every thread;
{"down": true} makes every API request fail. GET /_log lists requests.
"""

import json
import os
import random
import re
import subprocess
import sys
import threading
import time
from concurrent.futures import ThreadPoolExecutor
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

BOARDS = """3 3DCG|a Anime & Manga|aco Adult Cartoons|adv Advice|an Animals & Nature
b Random|bant International/Random|biz Business & Finance|c Anime/Cute|cgl Cosplay & EGL
ck Food & Cooking|cm Cute/Male|co Comics & Cartoons|d Hentai/Alternative|diy Do-It-Yourself
e Ecchi|f Flash|fa Fashion|fit Fitness|g Technology|gd Graphic Design|gif Adult GIF
h Hentai|hc Hardcore|his History & Humanities|hm Handsome Men|hr High Resolution
i Oekaki|ic Artwork/Critique|int International|jp Otaku Culture|k Weapons|lgbt LGBT
lit Literature|m Mecha|mlp Pony|mu Music|n Transportation|news Current News|o Auto
out Outdoors|p Photography|po Papercraft & Origami|pol Politically Incorrect|pw Wrestling
qa Question & Answer|qst Quests|r Adult Requests|r9k ROBOT9001|s Beautiful Women
s4s Shit 4chan Says|sci Science & Math|soc Cams & Meetups|sp Sports|t Torrents
tg Traditional Games|toy Toys|trash Off-Topic|trv Travel|tv Television & Film|u Yuri
v Video Games|vg Video Game Generals|vip Very Important Posts|vm Multiplayer
vmg Mobile Games|vp Pokemon|vr Retro Games|vrpg RPGs|vst Strategy|vt Virtual YouTubers
w Anime/Wallpapers|wg Wallpapers/General|wsg Worksafe GIF|x Paranormal|y Yaoi
big Long Threads|empty No Threads|err Broken""".replace("\n", "|").split("|")

SUBJECTS = [
    ("/WIP/ Post your work in progress", "Old thread is full. Post what you are working on, no matter how rough it is."),
    ("Moving to a new modeling workflow for environment art", "How do you keep large scenes manageable? I keep running out of memory at the lighting stage."),
    ("", "Does anyone still make low-poly characters? Post references and wireframes."),
    ("Daily sculpting thread", "Thirty minutes a day. Heads, hands, anything."),
    ("Procedural terrain without heightmaps: a long subject line that has to wrap over several lines before it is cut off", "Noise in, mountains out."),
    ("Rendering questions", "Why is my glass black?"),
    ("Hard surface general", "Bevels and shading."),
    ("", "What would you render on a machine with 256 threads?"),
]
WORDS = """the a scene light mesh render sample noise curve edge normal texture bake rig
frame camera depth soft hard surface looks better with less detail because shadows read
first and color comes later try this again tomorrow after fixing topology around corners""".split()

IMAGES = [(1860, 1713), (1280, 720), (900, 1400), (1024, 1024), (2400, 900), (640, 480), (1200, 1600), (3000, 2000)]
state = {"more": 0, "down": False}
log = []
lock = threading.Lock()


def make_media(folder):
    os.makedirs(folder, exist_ok=True)
    jobs = []

    def ffmpeg(name, *args):
        path = os.path.join(folder, name)
        if not (os.path.exists(path) and os.path.getsize(path)):
            jobs.append(["ffmpeg", "-v", "error", "-y", *args, path])

    for i, (w, h) in enumerate(IMAGES):
        source = f"gradients=s={w}x{h}:n=4:seed={i * 7 + 3}:type={['linear','radial','circular','spiral'][i % 4]}"
        still = ["-f", "lavfi", "-i", source, "-vf", "noise=alls=6:allf=t,vignette", "-frames:v", "1"]
        ffmpeg(f"{i}.jpg", *still)
        ffmpeg(f"{i}s.jpg", *still[:4], "-vf", "vignette,scale=250:250:force_original_aspect_ratio=decrease", "-frames:v", "1")
    clip = ["-f", "lavfi", "-i", "gradients=s=640x360:r=25:speed=0.05:seed=9:type=spiral"]
    ffmpeg("clip.webm", *clip, "-f", "lavfi", "-i", "sine=330:r=48000", "-t", "4", "-pix_fmt", "yuv420p", "-c:v", "libvpx", "-b:v", "600k", "-c:a", "libvorbis")
    ffmpeg("clip.mp4", *clip, "-f", "lavfi", "-i", "sine=330:r=48000", "-t", "4", "-pix_fmt", "yuv420p", "-c:a", "aac")
    ffmpeg("clips.jpg", *clip, "-frames:v", "1", "-vf", "scale=250:-1")
    ffmpeg("loop.gif", "-f", "lavfi", "-i", "gradients=s=320x240:r=10:speed=0.1:seed=5", "-t", "1")
    with ThreadPoolExecutor(8) as pool:
        list(pool.map(lambda job: subprocess.run(job, check=True), jobs))


def text(rng, length):
    return " ".join(rng.choice(WORDS) for _ in range(length)).capitalize() + "."


def file_of(n):
    """The file of the nth post with one: mostly pictures, some moving."""
    if n % 11 == 3:
        return {"tim": f"clip{n}", "ext": ".webm", "filename": f"turntable {n}", "w": 640, "h": 360, "tn_w": 250, "tn_h": 141, "fsize": 310000}
    if n % 11 == 5:
        return {"tim": f"loop{n}", "ext": ".gif", "filename": f"loop {n}", "w": 320, "h": 240, "tn_w": 250, "tn_h": 188, "fsize": 90000}
    if n % 23 == 9:
        return {"tim": f"doc{n}", "ext": ".pdf", "filename": f"notes {n}", "w": 0, "h": 0, "fsize": 40000}
    i = n % len(IMAGES)
    w, h = IMAGES[i]
    scale = 250 / max(w, h)
    return {"tim": f"img{n}x{i}", "ext": ".jpg", "filename": f"render {n:03}", "w": w, "h": h,
            "tn_w": round(w * scale), "tn_h": round(h * scale), "fsize": 60000 + n * 1531 % 400000}


OP_TIME = 1725738360


def thread(board, number):
    rng = random.Random(number)
    index = number % len(SUBJECTS)
    subject, body = SUBJECTS[index]
    size = 1200 if board == "big" else 20 + number * 37 % 90
    posts = [{"no": number, "resto": 0, "time": OP_TIME - index * 86400, "name": "Anonymous", "sub": subject,
              "com": body + '<br><span class="quote">&gt;be me</span><br>See <a href="https://example.org/guide">the guide</a> '
              'or <s>this hidden part with <a href="https://example.org/x">a link</a></s>.<script>alert(1)</script>'
              f'<br><a href="/{board}/res/{number + 1}.html#{number + 1}" class="quotelink">&gt;&gt;{number + 1}</a>',
              **file_of(index)}]
    for i in range(1, size + state["more"]):
        no = number * 1 + i * 3 + 10
        post = {"no": no, "resto": number, "time": OP_TIME + i * 431, "name": "Anonymous"}
        parts = []
        if rng.random() < 0.6:
            target = rng.choice(posts)["no"]
            parts.append(f'<a href="#p{target}" class="quotelink">&gt;&gt;{target}</a>')
        if rng.random() < 0.2:
            parts.append(f'<span class="quote">&gt;{text(rng, 6)}</span>')
        parts.append(text(rng, rng.randint(4, 60)))
        if i == 4:
            parts.append('<span class="deadlink">&gt;&gt;1</span> <a href="javascript:alert(1)">not a link</a>'
                         '<img src="http://127.0.0.1:1/x.png"><pre class="prettyprint">for v in mesh:\n    v.z += 1</pre>')
            post.update(name="Maker", trip="!Ep8pui8Vw2", country="DE", country_name="Germany")
        if i == 6:
            post.update(capcode="mod", sub="Reminder")
        if i == 2:
            post["extra_files"] = [file_of(3), file_of(5), file_of(7)]
        if rng.random() < 0.45 or i == 2:
            post.update(file_of(i))
        post["com"] = "<br>".join(parts)
        posts.append(post)
    images = sum("tim" in p for p in posts)
    posts[0].update(replies=len(posts) - 1, images=images - 1)
    return posts


def catalog(board):
    if board == "empty":
        return []
    count = 1 if board == "big" else 60
    threads = []
    for i in range(count):
        op = dict(thread(board, 994610 + i * 7)[0])
        op["time"] -= i * 5000
        if i == 3:
            op.update(sticky=1, closed=1)
        if i == 5:
            op["spoiler"] = 1
        threads.append(op)
    return [{"page": n + 1, "threads": threads[n * 15:n * 15 + 15]} for n in range((count + 14) // 15)]


def lynx_thread(number):
    posts = thread("tech", number)

    def file(p):
        if "tim" not in p:
            return []
        name = p["tim"] + p["ext"]
        mime = {".jpg": "image/jpeg", ".gif": "image/gif", ".webm": "video/webm"}.get(p["ext"], "application/pdf")
        return [{"path": f"/3/src/{name}", "thumb": f"/3/thumb/{p['tim']}.jpg", "mime": mime,
                 "originalName": p["filename"] + p["ext"], "size": p["fsize"], "width": p["w"], "height": p["h"]}]

    def common(p):
        return {"name": p["name"], "subject": p.get("sub", ""), "markdown": p["com"], "message": "",
                "creation": time.strftime("%Y-%m-%dT%H:%M:%S.000Z", time.gmtime(p["time"])), "files": file(p)}
    return {"threadId": number, "boardUri": "tech", **common(posts[0]),
            "posts": [{"postId": p["no"], **common(p)} for p in posts[1:]] + replies}


replies = []


def booru(origin, tags):
    names = ["sky", "landscape", "scenery", "blue_sky", "night", "city"]
    out = []
    for i in range(40):
        rating = "gsqe"[i % 4]
        f = file_of(i)
        if f["ext"] == ".pdf":
            continue
        name = f["tim"] + f["ext"]
        general = " ".join([names[i % 6], names[(i + 1) % 6], *[t for t in tags.split() if ":" not in t]])
        out.append({"id": 7000 + i, "tag_string": f"artist_{i % 3} {general}", "tag_string_artist": f"artist_{i % 3}",
                    "tag_string_general": general, "file_url": f"{origin}/3/src/{name}", "file_ext": f["ext"][1:],
                    "preview_file_url": f"{origin}/3/thumb/{f['tim']}.jpg", "rating": rating, "score": i * 3,
                    "image_width": f["w"], "image_height": f["h"], "file_size": f["fsize"],
                    "created_at": "2024-09-07T11:46:00.000Z"})
    wanted = re.search(r"rating:(\w)", tags)
    return [p for p in out if not wanted or p["rating"] == wanted[1]]


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *_):
        pass

    def send(self, body, kind="application/json", status=200, headers=()):
        if not isinstance(body, bytes):
            body = json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(body)))
        for name, value in headers:
            self.send_header(name, value)
        self.end_headers()
        try:
            self.wfile.write(body)
        except ConnectionError:
            pass

    def media(self, name, thumb):
        base = "clip" if name.startswith("clip") else "loop" if name.startswith("loop") else None
        if base == "clip":
            path = "clips.jpg" if thumb else "clip" + os.path.splitext(name)[1]
        elif base == "loop":
            path = "5s.jpg" if thumb else "loop.gif"
        elif found := re.match(r"img\d+x(\d)", name):
            path = found[1] + ("s.jpg" if thumb else ".jpg")
        else:
            return self.send(b"gone", "text/plain", 404)
        with open(os.path.join(MEDIA, path), "rb") as f:
            data = f.read()
        kind = {"jpg": "image/jpeg", "gif": "image/gif", "webm": "video/webm", "mp4": "video/mp4"}[path.rsplit(".")[-1]]
        wanted = re.match(r"bytes=(\d+)-(\d*)", self.headers.get("Range", ""))
        if not wanted:
            return self.send(data, kind)
        start, end = int(wanted[1]), int(wanted[2] or len(data) - 1)
        self.send(data[start:end + 1], kind, 206, [("Content-Range", f"bytes {start}-{min(end, len(data) - 1)}/{len(data)}")])

    def do_GET(self):
        path, _, query = self.path.partition("?")
        with lock:
            log.append(self.path)
        if path == "/_log":
            return self.send(log)
        if found := re.match(r"/\w+/(src|thumb)/(.+)", path):
            return self.media(found[2], found[1] == "thumb")
        if state["down"]:
            return self.send({}, status=503)
        kind = self.server.kind
        if path == "/captcha.js":
            with open(os.path.join(MEDIA, "5s.jpg"), "rb") as f:
                return self.send(f.read(), "image/jpeg", headers=[("Set-Cookie", "captchaid=abc")])
        if kind == "booru":
            from urllib.parse import parse_qs
            if path == "/posts.json":
                params = parse_qs(query)
                tags = params.get("tags", [""])[0]
                posts = booru(f"http://{self.headers['Host']}", tags)
                if "chartags:>0" in tags:
                    posts = []
                if "order:score" in tags:
                    posts.sort(key=lambda p: -p["score"])
                if not tags and params.get("page", ["1"])[0] == "1":
                    posts = [dict(posts[i % len(posts)], id=8000+i) for i in range(100)]
                return self.send(posts)
        elif kind == "lynxchan":
            if path == "/boards.js":
                return self.send({"boards": [{"boardUri": "tech", "boardName": "Technology", "boardDescription": "Computers"}]})
            if path.endswith("/catalog.json"):
                return self.send([{"threadId": t["threadId"], "subject": t["subject"], "message": "", "markdown": t["markdown"],
                                   "postCount": len(t["posts"]), "fileCount": 3, "lastBump": t["creation"],
                                   "thumb": t["files"][0]["thumb"], "mime": t["files"][0]["mime"]}
                                  for t in (lynx_thread(500 + i * 9) for i in range(12))])
            if found := re.match(r"/\w+/res/(\d+)\.json", path):
                return self.send(lynx_thread(int(found[1])))
        else:
            if path == "/boards.json":
                return self.send([{"uri": b.split(" ", 1)[0], "title": b.split(" ", 1)[1], "subtitle": "About " + b.split(" ", 1)[1], "sfw": 1} for b in BOARDS])
            if found := re.match(r"/(\w+)/catalog\.json", path):
                if found[1] == "err":
                    return self.send({}, status=500)
                return self.send(catalog(found[1]))
            if found := re.match(r"/(\w+)/res/(\d+)\.json", path):
                if int(found[2]) < 1000:
                    return self.send({}, status=404)
                return self.send({"posts": thread(found[1], int(found[2]))})
        self.send(b"not found", "text/plain", 404)

    def do_POST(self):
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        if self.path == "/_control":
            state.update(json.loads(body))
            return self.send({})
        fields = dict(re.findall(rb'name="(\w+)"\r\n(?:[^\r\n]+\r\n)*\r\n(.*?)\r\n--', body, re.S))
        with lock:
            log.append("POST " + json.dumps({k.decode(): v.decode() for k, v in fields.items()}))
        if fields.get(b"captcha") != b"right" or b"captchaid=abc" not in self.headers.get("Cookie", "").encode():
            return self.send({"status": "error", "data": "Incorrect captcha."})
        number = 900000 + len(replies)
        replies.append({"postId": number, "name": fields.get(b"name", b"").decode(), "subject": "",
                        "markdown": fields[b"message"].decode().replace("\n", "<br>"), "message": "",
                        "creation": "2024-09-09T12:00:00.000Z", "files": []})
        self.send({"status": "ok", "data": number})


if __name__ == "__main__":
    if sys.argv[1] == "--media":
        make_media(sys.argv[2])
        sys.exit()
    PORT, MEDIA = int(sys.argv[1]), sys.argv[2]
    make_media(MEDIA)
    for offset, kind in enumerate(["vichan", "lynxchan", "booru"]):
        server = ThreadingHTTPServer(("127.0.0.1", PORT + offset), Handler)
        server.kind = kind
        threading.Thread(target=server.serve_forever, daemon=offset < 2).start()
    print("ready", flush=True)
