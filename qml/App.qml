pragma Singleton

import QtQuick
import io.github.niruxx.Channex

/// Where the user is, how they got there, and what they can do from
/// anywhere. The panes and pages only show what this says.
QtObject {
    id: app

    /// "browse", "downloads" or "settings".
    property string page: "browse"
    /// What the middle pane lists: "catalog" or "bookmarks".
    property string list: "catalog"
    /// Which pane shows when there's room for only one.
    property bool reading: false
    property string settingsSection: "appearance"

    readonly property Catalog catalog: Catalog {
        onRefreshFailed: reason => app.toast(qsTr("Couldn't refresh: %1").arg(reason))
    }
    readonly property ThreadFeed feed: ThreadFeed {
        onRefreshFailed: reason => app.toast(qsTr("Couldn't refresh: %1").arg(reason))
        onLoaded: added => {
            if (added > 0)
                app.toast(added === 1 ? qsTr("1 new post") : qsTr("%1 new posts").arg(added))
        }
    }
    readonly property Boards boards: Boards {}
    readonly property Bookmarks bookmarks: Bookmarks {}
    readonly property Downloads downloads: Downloads {}

    readonly property string siteId: boards.site
    readonly property var site: siteInfo(siteId)
    readonly property bool threadOpen: feed.thread !== ""

    /// Places to go back to, latest last.
    property var trail: []
    readonly property bool canGoBack: trail.length > 0
    /// The post last at the top of each thread read this session.
    property var positions: ({})
    /// Reply drafts by thread, kept until posted or the app closes.
    property var drafts: ({})
    /// The post to show once the thread being opened has loaded.
    property string targetPost

    signal toastRequested(string text, string actionText, var action)
    signal viewerRequested(var files, int index)
    signal replyRequested(string quoted)
    signal downloadRequested(var files)
    signal directoryRequested()
    signal webRequested(string address)
    signal addSiteRequested()
    signal addTagRequested()
    signal aboutRequested()
    signal shortcutsRequested()
    signal welcomeRequested()
    /// Ctrl+F: whichever pane is in use focuses its search field.
    signal searchRequested()

    function toast(text, actionText = "", action = null) {
        toastRequested(text, actionText, action)
    }

    function siteInfo(id) {
        return (Backend.sites ?? []).find(s => s.id === id) ?? null
    }

    /// Text made safe to put in rich text.
    function escaped(text) {
        return String(text).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;")
    }

    function threadKey(site, board, thread) {
        return site + "/" + board + "/" + thread
    }

    // ---- Moving around ----

    function here() {
        return {
            page, list, reading, settingsSection,
            shownSite: siteId,
            site: catalog.site, board: catalog.board, query: catalog.query,
            threadSite: feed.site, threadBoard: feed.board, thread: feed.thread
        }
    }

    function leave() {
        trail = trail.concat([here()]).slice(-60)
    }

    function goBack() {
        if (!canGoBack)
            return
        const to = trail[trail.length - 1]
        trail = trail.slice(0, -1)
        page = to.page
        list = to.list
        settingsSection = to.settingsSection
        boards.site = to.shownSite
        if (to.site && (catalog.site !== to.site || catalog.board !== to.board))
            catalog.open(to.site, to.board, to.query)
        if (to.thread === "") {
            feed.close()
        } else if (feed.thread !== to.thread || feed.board !== to.threadBoard || feed.site !== to.threadSite) {
            targetPost = ""
            feed.open(to.threadSite, to.threadBoard, to.thread)
        }
        reading = to.reading && threadOpen
    }

    function openSite(id) {
        if (id === siteId)
            return
        boards.site = id
        // Boorus have the one list.
        if (siteInfo(id)?.booru)
            openBoard(id, "posts")
        else
            page = "browse"
    }

    function openBoard(site, board, query = "") {
        const same = catalog.site === site && catalog.board === board && catalog.query === query
        if (same && page === "browse" && list === "catalog" && !reading) {
            catalog.refresh()
            return
        }
        leave()
        page = "browse"
        list = "catalog"
        reading = false
        boards.site = site
        if (!same)
            catalog.open(site, board, query)
    }

    function openThread(site, board, thread, post = "") {
        if (feed.site === site && feed.board === board && feed.thread === thread) {
            page = "browse"
            reading = true
            if (post)
                jumpRequested(post)
            return
        }
        leave()
        targetPost = post
        page = "browse"
        reading = true
        feed.open(site, board, thread)
    }

    /// Scroll the open thread to a post.
    signal jumpRequested(string post)

    /// Opens a thread address from a known site. False if it isn't one.
    function openAddress(text) {
        const found = Backend.resolveLink(text)
        if (!found)
            return false
        const post = (/#[pq]?(\d+)$/.exec(text.trim()) ?? [])[1] ?? ""
        if (found.site !== siteId)
            boards.site = found.site
        openThread(found.site, found.board, found.thread, post)
        return true
    }

    function show(where) {
        if (where === "bookmarks") {
            if (page === "browse" && list === "bookmarks" && !reading)
                return
            leave()
            page = "browse"
            list = "bookmarks"
            reading = false
        } else if (page !== where) {
            leave()
            page = where
        }
    }

    function showSettings(section) {
        settingsSection = section
        show("settings")
    }

    // ---- Actions ----

    function refresh() {
        if (page !== "browse")
            return
        if (threadOpen && (reading || list === "bookmarks"))
            feed.refresh()
        else if (list === "bookmarks")
            Backend.checkBookmarks()
        else
            catalog.refresh()
    }

    function toggleBookmark() {
        if (page === "browse" && threadOpen)
            noteBookmark(feed.toggleBookmark())
    }

    function noteBookmark(added) {
        toast(added ? qsTr("Bookmarked") : qsTr("Bookmark removed"))
    }

    function openLink(link) {
        if (link.startsWith("quote:")) {
            jumpRequested(link.slice(6))
        } else if (link.startsWith("thread:")) {
            const parts = link.slice(7).split("/")
            openThread(feed.site, parts[0], parts[1], parts[2] ?? "")
        } else if (!openAddress(link)) {
            openInBrowser(link)
        }
    }

    function openInBrowser(address) {
        if (!Desktop.openUrl(address))
            toast(qsTr("Couldn't open the link"))
    }

    function openFolder(path) {
        if (!Desktop.openFolder(path))
            toast(qsTr("That folder doesn't exist yet"))
    }

    function copy(text, note) {
        Desktop.copy(text)
        toast(note)
    }

    function saveFiles(files) {
        feed.download(files)
        toast(files.length === 1 ? qsTr("Downloading 1 file") : qsTr("Downloading %1 files").arg(files.length),
              qsTr("Show"), () => show("downloads"))
    }

    function hideBoard(site, board) {
        Backend.setBoardHidden(site, board, true)
        toast(qsTr("/%1/ hidden").arg(board), qsTr("Undo"), () => Backend.setBoardHidden(site, board, false))
    }
}
