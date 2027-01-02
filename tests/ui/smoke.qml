import QtQuick
import io.github.niruxx.Channex

/// Drives the app through its features against tests/ui/mock_site.py, with
/// real mouse and key events. Each step runs once the one before it is done;
/// `until` waits (up to `limit`) for something to become true.
QtObject {
    id: t

    property var app
    property var dev
    property int at: -1
    property int failures: 0
    property int checks: 0
    property double since: 0
    property bool acted: false
    property int held: 0
    readonly property string site: "http://127.0.0.1:" + dev.env("PORT")
    readonly property string only: dev.env("ONLY")

    function item(name) { return dev.find(name) }
    function click(name) {
        const found = dev.find(name)
        if (!found) {
            fail("nothing called " + name + " to click")
            return
        }
        dev.click(found)
    }
    function text(name) { return dev.find(name)?.text ?? "" }
    function fail(what) { failures++; dev.log("FAIL  " + (steps[at]?.name ?? "") + ": " + what) }
    function check(ok, what) { checks++; if (!ok) fail(what) }
    function same(got, want, what) { check(got === want, what + ": got " + JSON.stringify(got) + ", wanted " + JSON.stringify(want)) }
    function shot(name) { dev.grab(dev.env("SHOTS") + "/" + name + ".png") }
    /// `then` runs once the mock site has made the change.
    function control(body, then) {
        const request = new XMLHttpRequest()
        request.onreadystatechange = () => { if (request.readyState === 4 && request.status === 200) then?.() }
        request.open("POST", site + "/_control")
        request.send(JSON.stringify(body))
    }
    function saved() { return JSON.parse(dev.readFile(dev.env("XDG_DATA_HOME") + "/channex/channex.json")) }
    function requests(then) {
        const request = new XMLHttpRequest()
        request.open("GET", site + "/_log")
        request.onreadystatechange = () => { if (request.readyState === 4) then(JSON.parse(request.responseText)) }
        request.send()
    }
    property var scratch: ({})

    readonly property var suites: ({
        browse: [
            { name: "boards and catalog load", until: () => App.boards.total === 79 && App.catalog.total === 60, then: () => {
                same(App.catalog.board, "3", "last board reopened")
                check(item("board-3").current, "board is marked current")
                same(App.catalog.model.get(0).sticky, true, "sticky comes first")
                same(text("statusText"), "60 threads in /3/", "status")
            } },
            { name: "filter boards", act: () => { click("boardFilter"); dev.type("tech") }, until: () => App.boards.model.count === 1,
              then: () => same(App.boards.model.get(0).key, "g", "found") },
            { name: "no such board", act: () => dev.type("zzz"), until: () => App.boards.model.count === 0, then: () => dev.key("Escape") },
            { name: "filter cleared", until: () => App.boards.model.count === 79 },
            { name: "sort by newest", act: () => App.catalog.sort = "newest", until: () => App.catalog.model.get(1).key === "994624" },
            { name: "scroll to a thread", act: () => item("catalogView").positionViewAtIndex(App.catalog.model.indexOf("994610"), ListView.Center), wait: 100 },
            { name: "open a thread", act: () => click("thread-994610"), until: () => App.feed.postCount > 0, then: () => {
                same(text("statusText"), "Thread loaded: #994610", "status")
                check(item("thread-994610").current, "row is selected")
                check(item("post-994610") !== null, "first post is shown")
                same(App.catalog.board, "3", "catalog stays")
                shot("thread")
            } },
            { name: "blurred thumbnail opens on the second click", act: () => {
                scratch.key = "994645"
                item("catalogView").positionViewAtIndex(App.catalog.model.indexOf(scratch.key), ListView.Center)
              }, until: () => item("thread-994645") !== null, then: () => { check(item("thread-994645").concealed, "blurred"); click("thread-994645"); check(!item("thread-994645").concealed, "revealed"); same(App.feed.thread, "994610", "not opened yet") } },
            { name: "quote jump", act: () => { scratch.last = App.feed.model.get(App.feed.model.count - 1).key; App.openLink("quote:" + scratch.last) },
              until: () => item("post-" + scratch.last) !== null, then: () => check(item("jumpBack") !== null, "can go back") },
            { name: "back from the jump", act: () => dev.key("Alt+Left"), until: () => item("post-994610") !== null, then: () => { check(item("jumpBack") === null, "nothing left to go back to"); same(App.feed.thread, "994610", "still in the thread") } },
            { name: "spoiler", act: () => { scratch.before = item("body-994610").html; item("body-994610").linkActivated("spoiler:") }, wait: 50,
              then: () => check(item("body-994610").html !== scratch.before, "revealed") },
            { name: "nothing from the post runs or loads", then: () => {
                const html = App.feed.model.get(0).html + App.feed.model.get(4).html
                check(!/<script|<img|javascript:/i.test(html), "markup is gone")
            } },
            { name: "hover preview", act: () => { const replies = item("replies-994610"); dev.hover(replies, 80, 8) }, until: () => dev.countOf("post-994610") > 0 && App.feed.model.count > 0, wait: 700, then: () => shot("preview") },
            { name: "search in thread", act: () => { dev.key("Ctrl+F"); dev.type("topology") }, until: () => text("matchCount").includes(" of "), then: () => { scratch.count = text("matchCount"); dev.key("Return") } },
            { name: "next match", until: () => text("matchCount").startsWith("2 of"), then: () => { dev.key("Escape"); shot("found") } },
            { name: "cross-thread link opens here", act: () => App.openLink("thread:3/994611/994611"), until: () => App.feed.thread === "994611" && App.feed.postCount > 0 },
            { name: "back to the thread before", act: () => dev.key("Alt+Left"), until: () => App.feed.thread === "994610" && App.feed.postCount > 0 },
            { name: "a refresh adds posts in place", act: () => { scratch.count = App.feed.postCount; item("postList").contentY = 400; scratch.y = item("postList").contentY; scratch.more = false; control({ more: 3 }, () => scratch.more = true) }, until: () => scratch.more,
              then: () => dev.key("F5") },
            { name: "new posts arrived", until: () => App.feed.postCount === scratch.count + 3, then: () => { same(item("postList").contentY, scratch.y, "scroll position kept"); same(item("toast").text, "3 new posts", "toast"); control({ more: 0 }) } },
            { name: "back at the top", act: () => click("toTop"), until: () => item("postList").atYBeginning, wait: 200 },
            { name: "post menu", act: () => click("postNumber-994610"), until: () => item("menuCopyLink") !== null, wait: 250, then: () => { shot("menu"); click("menuCopyLink") } },
            { name: "link copied", wait: 100, then: () => same(dev.clipboard(), site + "/3/res/994610.html#994610", "clipboard") },
            { name: "paste a thread link", act: () => { click("catalogSearch"); dev.type(site + "/g/res/994617.html"); dev.key("Return") }, until: () => App.feed.board === "g" && App.feed.postCount > 0 },
            { name: "search threads", act: () => { click("catalogSearch"); dev.type("terrain") }, until: () => App.catalog.model.count > 0 && App.catalog.model.count < 60, then: () => { shot("search"); dev.key("Escape") } },
            { name: "search cleared", until: () => App.catalog.model.count === 60 },
            { name: "just typing searches", act: () => dev.type("terrain"), until: () => item("catalogSearchField")?.text === "terrain" && App.catalog.model.count < 60, then: () => dev.key("Escape") },
            { name: "and clears again", until: () => App.catalog.model.count === 60 },
            { name: "grid", act: () => click("view-grid"), wait: 700, then: () => { shot("grid"); same(saved().catalogViewMode, "grid", "saved") } },
            { name: "compact grid", act: () => click("view-compact"), wait: 700, then: () => { shot("compact"); click("view-list") } },
            { name: "a board that fails", act: () => App.openBoard("mock", "err"), until: () => App.catalog.error !== "", then: () => { check(item("catalogError") !== null, "error page"); shot("error") } },
            { name: "an empty board", act: () => App.openBoard("mock", "empty"), until: () => !App.catalog.loading, then: () => check(item("catalogEmpty") !== null, "empty page") },
            { name: "a missing thread", act: () => App.openThread("mock", "3", "404"), until: () => App.feed.error !== "", then: () => { check(item("threadError") !== null, "error page"); check(App.feed.error.includes("404"), "says why: " + App.feed.error) } },
            { name: "refresh failing keeps the threads", act: () => { App.openBoard("mock", "3") }, until: () => App.catalog.total === 60, then: () => { scratch.down = false; control({ down: true }, () => scratch.down = true) } },
            { name: "site down", until: () => scratch.down },
            { name: "catalog refresh fails", wait: 150, act: () => App.catalog.refresh(), until: () => !App.catalog.loading && item("toast").text.startsWith("Couldn't refresh"), then: () => { same(App.catalog.total, 60, "threads kept"); control({ down: false }) } }
        ],
        library: [
            { name: "ready", until: () => App.catalog.total === 60 },
            { name: "bookmark from the catalog", act: () => { dev.hover(item("thread-994624")); click("bookmark-994624") }, until: () => Backend.bookmarkCount === 1,
              then: () => { same(saved().bookmarks[0].threadId, "994624", "saved"); check(App.catalog.model.get(App.catalog.model.indexOf("994624")).bookmarked, "row knows") } },
            { name: "bookmark the open thread", act: () => App.openThread("mock", "3", "994610"), until: () => App.feed.postCount > 0, then: () => dev.key("Ctrl+D") },
            { name: "two bookmarks", until: () => Backend.bookmarkCount === 2, then: () => { check(App.feed.bookmarked, "button knows"); scratch.more = false; control({ more: 4 }, () => scratch.more = true); dev.key("Ctrl+B") } },
            { name: "bookmarks listed", until: () => item("bookmarkRow-994624") !== null && scratch.more, then: () => click("checkBookmarks") },
            { name: "new replies found", until: () => Backend.unreadCount === 2, then: () => { same(App.bookmarks.model.get(0).newReplies, 4, "count"); shot("bookmarks") } },
            { name: "opening one marks it read", act: () => click("bookmarkRow-994624"), until: () => App.feed.thread === "994624" && Backend.unreadCount === 1 },
            { name: "search bookmarks", act: () => { click("bookmarkSearch"); dev.type("wip") }, until: () => App.bookmarks.model.count === 1, then: () => dev.key("Escape") },
            { name: "sort bookmarks", act: () => App.bookmarks.sort = "title", until: () => App.bookmarks.model.count === 2, then: () => same(App.bookmarks.model.get(0).threadId, "994624", "/WIP/ first") },
            { name: "remove a bookmark", act: () => { dev.hover(item("bookmarkRow-994624")); click("removeBookmark-994624") }, until: () => Backend.bookmarkCount === 1, then: () => control({ more: 0 }) },

            { name: "download dialog", act: () => click("threadDownload"), until: () => item("downloadStart") !== null, wait: 500, then: () => { shot("download-dialog"); click("selectNone"); check(!item("downloadStart").enabled, "nothing to download") } },
            { name: "pick two", act: () => { click("tile-0"); click("tile-1") }, wait: 50, then: () => { same(item("downloadStart").text, "Download 2 Files", "label"); click("downloadStart") } },
            { name: "downloaded", until: () => App.downloads.model.count === 1 && App.downloads.model.get(0).state !== "active", then: () => {
                const job = App.downloads.model.get(0)
                same(job.state, "done", "state"); same(job.files.length, 2, "files")
                check(job.folder.startsWith(Backend.downloadDir), "folder"); check(job.folder.endsWith("mock-3-994624"), "named by number: " + job.folder)
            } },
            { name: "a file that's gone", act: () => App.feed.download([{ url: site + "/3/src/none.jpg", name: "none.jpg" }]), until: () => App.downloads.model.count === 2 && App.downloads.model.get(0).state === "failed",
              then: () => dev.key("Ctrl+J") },
            { name: "downloads page", until: () => item("jobRetry") !== null, then: () => { click("jobFiles"); } },
            { name: "file list", wait: 300, then: () => { shot("downloads"); click("jobRetry") } },
            { name: "retried", wait: 300, until: () => App.downloads.model.get(0).state === "failed", then: () => click("jobRemove") },
            { name: "removed", until: () => App.downloads.model.count === 1, then: () => click("clearHistory") },
            { name: "cleared", until: () => App.downloads.model.count === 0, then: () => { check(item("downloadsEmpty") !== null, "empty page"); dev.key("Alt+Left") } },
            { name: "back to browsing", until: () => App.page === "browse", then: () => same(App.feed.thread, "994624", "thread still open") }
        ],
        viewer: [
            { name: "ready", until: () => App.catalog.total === 60 },
            { name: "open", act: () => App.openThread("mock", "3", "994610"), until: () => App.feed.postCount > 0, then: () => click("file-994610-0") },
            { name: "image shown", until: () => item("imageStage")?.ready ?? false, wait: 200, then: () => { check(text("viewerInfo").includes("900×1400"), "info: " + text("viewerInfo")); same(text("viewerName"), "render 002.jpg", "name"); shot("viewer") } },
            { name: "click zooms to actual size", act: () => dev.click(item("imageStage")), wait: 50, then: () => { const s = item("imageStage"); check(Math.abs(s.zoom * s.fit - 1) < 0.01, "1:1, zoom " + s.zoom); } },
            { name: "drag pans", act: () => dev.drag(item("imageStage"), 0, 60), wait: 50, then: () => { check(item("imageStage").panY > 20, "moved " + item("imageStage").panY); dev.click(item("imageStage")) } },
            { name: "ctrl+scroll", act: () => { scratch.zoom = item("imageStage").zoom; dev.wheel(item("imageStage"), 120, Qt.ControlModifier) }, wait: 50, then: () => { same(item("imageStage").zoom.toFixed(2), "1.25", "zoom"); dev.key("0") } },
            { name: "arrow keys", act: () => dev.key("Right"), until: () => item("viewer").index === 1, then: () => dev.key("Left") },
            { name: "a video plays", act: () => { const i = App.feed.files.findIndex(f => f.kind === "video"); item("viewer").index = i }, until: () => item("videoStage")?.started ?? false, limit: 15000, wait: 500,
              then: () => { const v = item("videoStage"); same(v.problem, "", "no problem"); check(v.player.duration > 3000, "duration " + v.player.duration); check(v.muted, "muted by default"); shot("video") } },
            { name: "pause, mute, seek", act: () => { dev.key("Space"); dev.key("M") }, wait: 200, then: () => { const v = item("videoStage"); same(v.player.playbackState, 2, "paused"); check(!v.muted, "unmuted"); v.player.position = 2500 } },
            { name: "sought", until: () => Math.abs((item("videoStage")?.player.position ?? 0) - 2500) < 200 },
            { name: "a gif moves", act: () => item("viewer").index = App.feed.files.findIndex(f => f.kind === "gif"), until: () => (item("imageStage")?.ready ?? false) && item("imageStage").loader.animated, wait: 150, then: () => { scratch.frame = item("imageStage").shown.frame } },
            { name: "still moving after a loop", wait: 1600, then: () => check(item("imageStage").shown.frame > scratch.frame + 11, "looping, frames " + scratch.frame + " to " + item("imageStage").shown.frame) },
            { name: "a kind it can't show", act: () => App.viewerRequested([{ url: site + "/3/src/doc.pdf", thumb: "", name: "doc.pdf", ext: "PDF", details: "PDF", kind: "other", width: 0, height: 0, size: 1 }], 0), wait: 100, then: () => check(item("viewerTrouble")?.text.includes("PDF") ?? false, "explains") },
            { name: "a missing image", act: () => App.viewerRequested([{ url: site + "/3/src/gone.jpg", thumb: "", name: "gone.jpg", ext: "JPG", details: "JPG", kind: "image", width: 9, height: 9, size: 1 }], 0), until: () => (item("viewerTrouble")?.text ?? "") !== "", then: () => { check(item("viewerTrouble").text.includes("404"), "says why"); shot("viewer-error") } },
            { name: "a missing video", act: () => App.viewerRequested([{ url: site + "/3/src/gone.webm", thumb: "", name: "gone.webm", ext: "WEBM", details: "WEBM", kind: "video", width: 9, height: 9, size: 1 }], 0), until: () => (item("viewerTrouble")?.text ?? "") !== "", then: () => check(item("viewerTrouble").text.includes("404"), "says why: " + item("viewerTrouble").text) },
            { name: "save from the viewer", act: () => { App.viewerRequested(App.feed.files, 0); dev.key("S") }, until: () => App.downloads.model.count === 1 },
            { name: "escape closes", act: () => dev.key("Escape"), until: () => item("viewer") === null }
        ],
        sites: [
            { name: "ready", until: () => App.catalog.total === 60 },
            { name: "site switcher", act: () => click("siteSwitcher"), until: () => item("site-mocklynx") !== null, wait: 300, then: () => { shot("sites"); click("site-mocklynx") } },
            { name: "lynxchan boards", until: () => App.siteId === "mocklynx" && item("board-tech") !== null, then: () => click("board-tech") },
            { name: "lynxchan catalog", until: () => App.catalog.total === 12, then: () => { check(App.catalog.model.get(0).sensitive, "NSFW site blurs"); App.openThread("mocklynx", "tech", "500") } },
            { name: "lynxchan thread", until: () => App.feed.postCount > 0, then: () => click("reply") },
            { name: "captcha loads", wait: 250, until: () => (item("captchaImage")?.status ?? 0) === Image.Ready, then: () => { check(!item("replySend").enabled, "can't post yet"); check(item("replySend").width > 50, "buttons show their labels"); dev.type("hello from the test"); click("captchaAnswer"); dev.type("wrong") } },
            { name: "wrong captcha", wait: 100, act: () => { shot("reply"); click("replySend") }, until: () => text("replyProblem") !== "", then: () => { same(text("replyProblem"), "Incorrect captcha.", "reason") } },
            { name: "new captcha after an error", until: () => (item("captchaImage")?.status ?? 0) === Image.Ready, wait: 200, then: () => { click("captchaAnswer"); dev.type("right"); click("replySend") } },
            { name: "reply posted and shown", until: () => App.feed.model.indexOf("900000") >= 0 && item("post-900000") !== null, then: () => check(item("body-900000").html.includes("hello from the test"), "text") },
            { name: "external reply hands over", act: () => { App.openThread("mock", "3", "994610") }, until: () => App.feed.postCount > 0, then: () => App.replyRequested("994610") },
            { name: "draft typed while the dialog opens", until: () => item("replyContinue") !== null, then: () => { same(item("replyText").text, ">>994610\n", "quoted"); dev.type("draft"); dev.key("Escape") } },
            { name: "reply closed", until: () => item("replyText") === null, wait: 300 },
            { name: "draft kept", act: () => click("reply"), until: () => item("replyText") !== null, wait: 250, then: () => { same(item("replyText").text, ">>994610\ndraft", "kept"); shot("reply-external"); dev.key("Escape") } },

            { name: "booru", wait: 300, act: () => App.openSite("mockbooru"), until: () => App.catalog.site === "mockbooru" && App.catalog.total > 0, then: () => { check(item("tag-landscape") !== null, "starter tags"); shot("booru") } },
            { name: "next page", act: () => click("nextBooruPage"), until: () => App.catalog.page === 2 && !App.catalog.loading, then: () => check(!App.catalog.hasNext, "short final page") },
            { name: "previous page", act: () => click("previousBooruPage"), until: () => App.catalog.page === 1 && App.catalog.total === 100 },
            { name: "tag search", act: () => click("tag-landscape"), until: () => App.catalog.query === "landscape" && !App.catalog.loading, then: () => check(App.catalog.model.count > 0, "results") },
            { name: "rating filter", act: () => App.catalog.rating = "s", until: () => !App.catalog.loading && App.catalog.total > 0 && App.catalog.total < 12, then: () => check(App.catalog.model.get(0).stats.includes("Sensitive"), "stats: " + App.catalog.model.get(0).stats) },
            { name: "character filter", act: () => App.catalog.tagType = "character", until: () => !App.catalog.loading && App.catalog.total === 0 },
            { name: "artist filter", act: () => App.catalog.tagType = "artist", until: () => !App.catalog.loading && App.catalog.total > 0 },
            { name: "clear category", act: () => App.catalog.tagType = "", until: () => !App.catalog.loading && App.catalog.total > 0 },
            { name: "booru post opens at once", act: () => App.openThread("mockbooru", "posts", App.catalog.model.get(0).key), then: () => { same(App.feed.postCount, 1, "no waiting"); check(item("reply") === null, "no replying") } },
            { name: "add a tag", act: () => click("sectionAction"), until: () => item("tagEntry") !== null, wait: 250, then: () => { dev.type("night sky"); dev.key("Return") } },
            { name: "tag added", until: () => item("tag-night sky") !== null, then: () => dev.hover(item("tag-night sky")) },
            { name: "remove a tag", wait: 200, then: () => click("removeTag-night sky") },
            { name: "tag removed", until: () => item("tag-night sky") === null, then: () => same(saved().booruTags.mockbooru.length, 3, "saved") },

            { name: "hide a board", act: () => App.openSite("mock"), until: () => App.boards.total === 79, then: () => dev.click(item("board-a"), Qt.RightButton) },
            { name: "board menu", until: () => item("hideBoard") !== null, wait: 150, then: () => click("hideBoard") },
            { name: "hidden, with undo", until: () => App.boards.total === 78, then: () => { check(item("toastAction") !== null, "undo offered"); click("toastAction") } },
            { name: "undone", until: () => App.boards.total === 79 },
            { name: "add a site", act: () => App.addSiteRequested(), until: () => item("siteAdd") !== null, wait: 250, then: () => click("siteAdd") },
            { name: "needs a valid address", until: () => text("siteProblem") !== "", then: () => { shot("add-site"); click("siteName"); dev.type("Another"); click("siteAddress"); dev.key("Ctrl+A"); dev.type(site + "/"); click("siteAdd") } },
            { name: "site added and shown", until: () => App.site?.name === "Another" && App.boards.total === 79, then: () => App.showSettings("sites") },
            { name: "remove it", until: () => item("removeSite-Another") !== null, wait: 100, then: () => { shot("settings-sites"); click("removeSite-Another") } },
            { name: "removed", until: () => !Backend.sites.some(s => s.name === "Another"), then: () => same(saved().customSites.length, 3, "saved") },
            { name: "add booru by address", act: () => App.addSiteRequested(), until: () => item("siteAdd") !== null, wait: 250, then: () => {
                click("siteAddress"); dev.key("Ctrl+A"); dev.type(App.siteInfo("mockbooru").address); click("siteAdd")
            } },
            { name: "detected Danbooru opens Posts", until: () => !item("siteAdd") && App.site?.name === "127.0.0.1" && App.catalog.site === App.siteId && App.catalog.total > 0, then: () => {
                same(App.site.booruApi, "danbooru", "API family")
                same(App.catalog.board, "posts", "catalog")
                const id = App.siteId
                App.openSite("mock")
                Backend.removeSite(id)
            } },
            { name: "hiding NSFW sites", act: () => { Backend.setSetting("hideNsfwSites", true); App.openSite("mock"); click("siteSwitcher") }, until: () => item("site-mock") !== null, wait: 200, then: () => { check(item("site-mocklynx") === null, "hidden"); check(item("toggleHiddenSites") !== null, "offer to show") } }
        ],
        settings: [
            { name: "ready", until: () => App.catalog.total === 60 },
            { name: "open", act: () => dev.key("Ctrl+,"), until: () => item("theme-light") !== null, wait: 300, then: () => { shot("settings"); click("theme-light") } },
            { name: "light", until: () => !Theme.dark, wait: 300, then: () => { same(saved().theme, "light", "saved"); shot("settings-light"); click("theme-yotsuba") } },
            { name: "classic", until: () => Theme.classic, wait: 200, then: () => { shot("settings-yotsuba"); click("theme-system") } },
            { name: "system", until: () => Theme.system, wait: 200, then: () => { shot("settings-system"); click("theme-dark") } },
            { name: "accent", act: () => click("accent-teal"), until: () => Backend.settings.accentColor === "#2190a4", then: () => { check(Theme.accent.toString() !== "#bf96f4", "applied"); click("accent-default") } },
            { name: "accent reset", until: () => (Backend.settings.accentColor ?? null) === null, then: () => same(saved().accentColor, null, "saved") },
            { name: "content section", act: () => click("section-content"), until: () => item("setting-blurNsfw") !== null, wait: 50, then: () => click("setting-blurNsfw") },
            { name: "switch saved", until: () => Backend.settings.blurNsfw === false, then: () => { same(saved().blurNsfw, false, "saved"); shot("settings-content") } },
            { name: "number setting", act: () => Backend.setSetting("threadRefreshSeconds", 30), wait: 50, then: () => same(saved().threadRefreshSeconds, 30, "saved") },
            { name: "downloads section", act: () => { click("section-downloads"); Backend.setSetting("downloadDir", "/tmp/elsewhere") }, until: () => item("resetFolder") !== null, then: () => { same(Backend.downloadDir, "/tmp/elsewhere", "applied"); shot("settings-downloads"); click("resetFolder") } },
            { name: "folder reset", until: () => Backend.downloadDir.endsWith("/Channex") },
            { name: "folder names", act: () => { Backend.setSetting("downloadFolderNaming", "name"); App.openThread("mock", "3", "994617") }, until: () => App.feed.postCount > 0, then: () => check(App.feed.folder().endsWith("Moving to a new modeling workflow for environment art"), App.feed.folder()) },
            { name: "hidden boards", act: () => { Backend.setBoardHidden("mock", "b", true); App.showSettings("boards") }, until: () => item("showBoard-b") !== null, then: () => click("showBoard-b") },
            { name: "shown again", until: () => item("showBoard-b") === null },
            { name: "storage", act: () => App.settingsSection = "storage", until: () => item("clearCache") !== null && Backend.cacheUsage !== "", then: () => { check(Backend.cacheUsage !== "Empty", "usage " + Backend.cacheUsage); shot("settings-storage"); click("clearCache") } },
            { name: "cleared", until: () => Backend.cacheUsage === "Empty" },
            { name: "gelbooru", act: () => { App.settingsSection = "sites" }, until: () => item("gelbooruUser") !== null, wait: 50, then: () => { click("gelbooruUser"); dev.type("42"); click("gelbooruKey"); dev.type("k"); click("gelbooruSave") } },
            { name: "credentials saved", until: () => Backend.settings.gelbooruApiKey === "k", then: () => same(saved().gelbooruUserId, "42", "saved") },
            { name: "tour", act: () => App.welcomeRequested(), until: () => item("welcomeNext") !== null, wait: 250, then: () => { shot("welcome-1"); click("welcomeNext") } },
            { name: "tour 2", wait: 200, then: () => { shot("welcome-2"); click("welcomeNext"); click("welcomeNext") } },
            { name: "tour done", wait: 200, then: () => { same(item("welcomeNext").text, "Start Browsing", "last page"); click("welcomeNext") } },
            { name: "shortcuts and about", wait: 250, act: () => dev.key("Ctrl+?"), then: () => { shot("shortcuts"); dev.key("Escape"); App.aboutRequested() } },
            { name: "about", wait: 350, then: () => { shot("about"); dev.key("Escape") } },
            { name: "post styles", act: () => { Backend.setSetting("replyDisplayStyle", "compact"); App.page = "browse" }, wait: 500, then: () => { shot("posts-compact"); Backend.setSetting("replyDisplayStyle", "modern") } },
            { name: "modern", wait: 500, then: () => { shot("posts-modern"); Backend.setSetting("replyDisplayStyle", "standard"); Birthday.pretend = true } },
            { name: "birthday", wait: 400, then: () => { shot("birthday"); Birthday.pretend = false } }
        ],
        fresh: [
            { name: "tour on the first run", until: () => item("welcomeNext") !== null, wait: 400, then: () => { same(App.siteId, "4chan", "default site"); check(!Backend.startNotice, "nothing to report"); shot("welcome"); dev.key("Escape") } },
            { name: "no connection", until: () => item("catalogError") !== null && item("welcomeNext") === null, then: () => { same(App.boards.total, 16, "built-in boards"); same(saved().hasCompletedOnboarding, true, "tour seen"); shot("offline") } }
        ],
        legacy: [
            { name: "imported", until: () => text("toast").startsWith("Imported"), then: () => { check(item("welcomeNext") === null, "no tour"); same(App.bookmarks.model.count, 1, "bookmark"); same(Backend.settings.accentColor, "#6ee7c9", "accent"); same(saved().hiddenBoards["4chan"].length, 2, "hidden boards"); shot("imported") } }
        ],
        // Also passes with the desktop's reduced motion on, when nothing moves.
        motion: [
            { name: "ready", until: () => App.catalog.total === 60, wait: 1200, then: () => {
                scratch.frames = 0
                scratch.dimmest = 1
                app.frameSwapped.connect(() => {
                    scratch.frames++
                    const row = item("catalogView")?.itemAtIndex(3)
                    scratch.dimmest = Math.min(scratch.dimmest, row?.opacity ?? 1)
                })
                dev.log("INFO  animated: " + Theme.animated)
            } },
            { name: "open a board", act: () => App.openBoard("mock", "g"), until: () => App.catalog.board === "g" && App.catalog.total > 0, wait: 900, then: () => scratch.replayed = Date.now() },
            // A machine without a GPU can take longer over one frame than the
            // rows do to arrive, so they get a few chances to be seen.
            { name: "rows arrive", limit: 10000, until: () => {
                if (!Theme.animated || scratch.dimmest < 0.9)
                    return true
                if (Date.now() - scratch.replayed > 800) {
                    scratch.replayed = Date.now()
                    App.catalog.sort = App.catalog.sort === "newest" ? "bump" : "newest"
                }
                return false
            } },
            { name: "and are all there", wait: 900, then: () => {
                if (!Theme.animated)
                    same(scratch.dimmest, 1, "never faded")
                same(item("catalogView").itemAtIndex(3).opacity, 1, "opacity")
                click("view-grid")
            } },
            { name: "cards midway", wait: 130, then: () => shot("cards-midway") },
            { name: "a card lifts", wait: 700, act: () => scratch.key = App.catalog.model.get(1).key, then: () => dev.hover(item("thread-" + scratch.key)) },
            { name: "lifted", wait: 400, then: () => { same(item("thread-" + scratch.key).scale, Theme.animated ? 1.02 : 1, "scale"); shot("hover"); click("view-list") } },
            { name: "open a thread", act: () => App.openThread("mock", "3", "994610"), until: () => App.feed.postCount > 0, wait: 900, then: () => {
                const list = item("postList")
                list.forceActiveFocus()
                scratch.y = list.contentY
                dev.key("Down")
                dev.key("Down")
                check(Theme.animated ? list.contentY < scratch.y + 140 : list.contentY === scratch.y + 140, "on its way")
            } },
            { name: "scrolled by keys", wait: 400, then: () => { same(item("postList").contentY, scratch.y + 140, "both presses count"); dev.key("Home"); check(item("postList").atYBeginning, "Home is at once"); click("file-994610-0") } },
            { name: "zoom", until: () => item("imageStage")?.ready ?? false, wait: 500, then: () => {
                const canvas = item("imageStage").shown.parent
                scratch.width = canvas.width
                dev.key("+")
                check(Theme.animated ? canvas.width < scratch.width * 1.2 : Math.abs(canvas.width - scratch.width * 1.25) < 1, "smooth")
            } },
            { name: "zoomed", wait: 400, then: () => { const c = item("imageStage").shown.parent; check(Math.abs(c.width - scratch.width * 1.25) < 1, "exact size"); check(Math.abs(c.x + c.width / 2 - item("imageStage").width / 2) < 1, "still centered"); dev.key("Right") } },
            { name: "next file midway", wait: 60, then: () => shot("viewer-midway") },
            { name: "viewer closes", act: () => dev.key("Escape"), until: () => item("viewer") === null, then: () => App.aboutRequested() },
            { name: "dialog midway", wait: 90, then: () => shot("dialog-midway") },
            { name: "dialog closes", wait: 400, then: () => dev.key("Escape") },
            { name: "waves drift", wait: 3500, then: () => { scratch.frames = 0; scratch.phase = Tide.phase } },
            { name: "without redrawing too often", wait: 1000, then: () => {
                check(Theme.animated === (Tide.phase !== scratch.phase), "waves move only if anything may")
                check(scratch.frames <= (Theme.animated ? 45 : 3), scratch.frames + " frames in a second")
                App.viewerRequested(App.feed.files, 0)
            } },
            { name: "comes to rest under the viewer", wait: 3500, then: () => { scratch.frames = 0; scratch.phase = Tide.phase } },
            { name: "nothing redraws at rest", wait: 1000, then: () => {
                same(Tide.phase, scratch.phase, "waves rest")
                check(scratch.frames <= 3, scratch.frames + " frames in a second")
            } }
        ],
        corrupt: [
            { name: "says so", until: () => text("toast").includes("couldn't be read"), then: () => shot("corrupt") }
        ],
        desktop: [
            { name: "ready", until: () => App.catalog.total === 60 },
            // Comes 3 s after the start, however far this has got: so it goes first.
            { name: "opened by a second launch", until: () => App.feed.thread === "994624" && App.feed.postCount > 0, limit: 12000 },
            { name: "which then quits", until: () => dev.readFile(dev.env("SECOND_RESULT")) === "exit 0\n" },
            { name: "dropped link", act: () => dev.drop(site + "/g/res/994617.html"), until: () => App.feed.board === "g" && App.feed.postCount > 0 },
            { name: "dropped nonsense", act: () => dev.drop("file:///etc/passwd"), until: () => text("toast").startsWith("That isn't a thread") },
            { name: "auto-refresh", act: () => { scratch.count = App.feed.postCount; Backend.setSetting("threadRefreshSeconds", 1); control({ more: 2 }) }, until: () => App.feed.postCount === scratch.count + 2, then: () => { Backend.setSetting("threadRefreshSeconds", 0); control({ more: 0 }) } },
            { name: "in the background", act: () => app.showMinimized(), until: () => !app.active, then: () => App.feed.download(App.feed.files.slice(0, 1)) },
            { name: "notification", until: () => dev.readFile(dev.env("BUS_LOG")).includes("member=Notify"), then: () => check(dev.readFile(dev.env("BUS_LOG")).includes('string "io.github.niruxx.Channex"'), "with our icon") }
        ],
        layout: [
            { name: "ready", until: () => App.catalog.total === 60 },
            { name: "thread", act: () => App.openThread("mock", "3", "994610"), until: () => App.feed.postCount > 0 },
            { name: "sidebar key", act: () => dev.key("F9"), wait: 100, then: () => { check(item("boardList") === null, "hidden"); dev.key("F9") } },
            { name: "list key", act: () => dev.key("Shift+F9"), wait: 100, then: () => { check(item("catalogView") === null, "hidden"); dev.key("Shift+F9") } },
            { name: "medium", act: () => { app.width = 900; app.height = 700 }, wait: 500, then: () => { check(item("sidebarButton") !== null, "menu button"); shot("medium"); click("sidebarButton") } },
            { name: "drawer", wait: 400, then: () => { check(item("boardList") !== null, "sidebar over the rest"); shot("drawer"); click("board-c") } },
            { name: "drawer closes", until: () => App.catalog.board === "c" && item("boardList") === null },
            { name: "narrow", act: () => { app.width = 400; App.openThread("mock", "g", "994610") }, until: () => App.feed.postCount > 0, wait: 500, then: () => { check(item("catalogView") === null && item("postList") !== null, "one pane"); shot("narrow-thread"); click("threadBack") } },
            { name: "narrow list", until: () => item("catalogView") !== null, wait: 300, then: () => { check(item("postList") === null, "one pane"); shot("narrow-list"); App.show("settings") } },
            { name: "narrow settings", wait: 200, then: () => { shot("narrow-settings"); App.goBack(); app.width = 360; app.height = 294 } },
            { name: "smallest", wait: 300, then: () => { shot("smallest"); app.width = 1400; app.height = 900 } },
            { name: "a long thread", wait: 300, act: () => { scratch.start = Date.now(); App.openThread("mock", "big", "994610") }, until: () => App.feed.postCount === 1200, limit: 20000, then: () => { dev.log("INFO  1200 posts shown after " + (Date.now() - scratch.start) + " ms"); click("toBottom") } },
            { name: "its end", until: () => item("post-" + App.feed.model.get(1199).key) !== null, then: () => { shot("long"); App.jumpRequested(App.feed.model.get(600).key) } },
            { name: "its middle", until: () => item("post-" + App.feed.model.get(600).key) !== null, wait: 100, then: () => { const post = item("post-" + App.feed.model.get(600).key); check(Math.abs(post.mapToItem(item("postList"), 0, 0).y) < 2, "exactly at the top: " + post.mapToItem(item("postList"), 0, 0).y) } },
            { name: "scrolling it", act: () => { const list = item("postList"); let worst = 0; for (let i = 0; i < 20; i++) { const from = Date.now(); list.contentY += 900; worst = Math.max(worst, Date.now() - from) } check(worst < 100, "a screenful took " + worst + " ms") }, wait: 500 }
        ]
    })
    readonly property var steps: suites[only] ?? []

    function advance() {
        at = Math.min(at + 1, steps.length)
        acted = false
        held = 0
        since = Date.now()
        if (at >= steps.length) {
            dev.log((failures ? "FAILED" : "PASSED") + "  " + only + ": " + steps.length + " steps, " + checks + " checks, " + failures + " failed")
            timer.stop()
            app.close()
            dev.finish(failures ? 1 : 0)
        }
    }

    property Timer timer: Timer {
        interval: 25
        running: true
        repeat: true
        onTriggered: {
            if (t.at < 0)
                return t.app.active ? t.advance() : undefined
            const step = t.steps[t.at]
            if (!t.acted) {
                t.acted = true
                try { step.act?.() } catch (e) { t.fail("act: " + e) }
                return
            }
            const passed = Date.now() - t.since
            if (passed < (step.wait ?? 0))
                return
            let done = true
            try { done = step.until?.() ?? true } catch (e) { done = false; t.scratch.error = e }
            t.held = done ? t.held + 1 : 0
            if (!done) {
                if (passed < (step.limit ?? 6000))
                    return
                t.fail("timed out" + (t.scratch.error ? " (" + t.scratch.error + ")" : ""))
                t.shot("failed-" + t.only + "-" + t.at)
                // What follows would only fail because of this.
                t.at = t.steps.length
            }
            // New items need a moment to be laid out before they're clicked.
            if (done && step.until && t.held < 4)
                return
            t.scratch.error = null
            if (done)
                try { step.then?.() } catch (e) { t.fail("then: " + e) }
            t.advance()
        }
    }
}
