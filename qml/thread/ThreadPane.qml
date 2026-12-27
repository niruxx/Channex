import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import QtQuick.Window
import io.github.niruxx.Channex

/// The open thread.
Rectangle {
    id: pane

    readonly property ThreadFeed feed: App.feed
    readonly property var site: App.siteInfo(feed.site)
    readonly property bool booru: site?.booru ?? false
    /// Whose thread the lists below are about; kept while a new one loads.
    property string shownKey

    // What the user has done in this thread.
    property var revealed: ({})
    property var spoilers: ({})
    property var jumps: []
    property var matches: []
    property int match: -1
    property string flashing

    color: Theme.background

    // ---- Moving through the thread ----

    function topPost() {
        const index = list.indexAt(10, list.contentY + 4)
        return index >= 0 ? feed.model.get(index).key : ""
    }

    function show(id, flash) {
        const index = feed.model.indexOf(id)
        if (index < 0)
            return false
        glide.stop()
        list.cancelFlick()
        list.currentIndex = index
        list.positionViewAtIndex(index, ListView.Beginning)
        // Posts vary in height: once those above are laid out for real,
        // settle on the exact spot.
        list.forceLayout()
        list.positionViewAtIndex(index, ListView.Beginning)
        if (flash) {
            flashing = ""
            flashing = id
            fade.restart()
        }
        return true
    }

    function jump(id) {
        const from = topPost()
        if (!show(id, true)) {
            App.toast(qsTr("Post %1 isn't in this thread").arg(id))
            return
        }
        if (from && from !== id)
            jumps = jumps.concat([from]).slice(-50)
    }

    /// Returns to where the last jump started. False if there was none.
    function jumpBack() {
        if (jumps.length === 0)
            return false
        const to = jumps[jumps.length - 1]
        jumps = jumps.slice(0, -1)
        return show(to, true)
    }

    function toStart() {
        glide.stop()
        list.positionViewAtBeginning()
    }
    /// Scrolls smoothly; pressing again adds to where it was going.
    function scrollBy(distance) {
        const from = glide.running ? glide.to : list.contentY
        const last = Math.max(list.originY, list.originY + list.contentHeight + list.bottomMargin - list.height)
        const to = Math.max(list.originY, Math.min(last, from + distance))
        glide.stop()
        if (Theme.animated) {
            glide.to = to
            glide.start()
        } else {
            list.contentY = to
        }
    }
    function toEnd() {
        glide.stop()
        list.positionViewAtEnd()
        list.forceLayout()
        list.positionViewAtEnd()
    }

    function rememberPosition() {
        if (shownKey && list.count > 0)
            App.positions[shownKey] = topPost()
    }

    function find(text) {
        matches = feed.find(text)
        match = matches.length ? 0 : -1
        if (match >= 0)
            show(matches[0], false)
    }

    function step(by) {
        if (!matches.length)
            return
        match = (match + by + matches.length) % matches.length
        show(matches[match], false)
    }

    function openFile(id, index) {
        const first = feed.files.findIndex(f => f.post === id)
        App.viewerRequested(feed.files, first + index)
    }

    NumberAnimation { id: glide; target: list; property: "contentY"; duration: Theme.normal; easing.type: Easing.OutCubic }
    /// Posts from this one on came with the last refresh.
    property int freshFrom: -1
    NumberAnimation {
        id: fresh
        property real level: 0
        target: fresh
        property: "level"
        from: 1
        to: 0
        duration: 2200
        easing.type: Easing.InQuad
    }
    SequentialAnimation {
        id: fade
        property real level: 0
        PropertyAction { target: fade; property: "level"; value: 1 }
        PauseAnimation { duration: 700 }
        NumberAnimation { target: fade; property: "level"; to: 0; duration: 900 }
    }

    Connections {
        target: App
        function onJumpRequested(post) { pane.jump(post) }
        function onSearchRequested() {
            if (pane.visible && App.threadOpen && App.reading) {
                search.forceActiveFocus()
                search.selectAll()
            }
        }
    }
    Connections {
        target: pane.feed
        function onLoaded(added) {
            pane.shownKey = App.threadKey(pane.feed.site, pane.feed.board, pane.feed.thread)
            if (added < 0) {
                const saved = App.positions[pane.shownKey]
                if (App.targetPost)
                    Qt.callLater(pane.jump, App.targetPost)
                else if (saved)
                    Qt.callLater(pane.show, saved, false)
                else
                    list.positionViewAtBeginning()
                App.targetPost = ""
                arrival.play()
            } else if (added > 0) {
                pane.freshFrom = pane.feed.postCount - added
                fresh.restart()
            }
            if (search.text)
                pane.matches = pane.feed.find(search.text)
        }
        function onThreadChanged() {
            pane.shownKey = ""
            pane.freshFrom = -1
            glide.stop()
            pane.revealed = {}
            pane.spoilers = {}
            pane.jumps = []
            pane.matches = []
            pane.match = -1
            search.clear()
            quotePreview.close()
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0
        visible: App.threadOpen

        RowLayout {
            Layout.fillWidth: true
            Layout.margins: Theme.spaceM
            Layout.leftMargin: Theme.spaceL
            Layout.bottomMargin: 2
            spacing: 6

            IrisIconButton {
                visible: !(pane.Window.window?.listShown ?? true)
                objectName: "threadBack"
                iconName: "back"
                tip: qsTr("Back")
                shortcutText: "Alt+Left"
                outlined: true
                onClicked: App.canGoBack ? App.goBack() : App.reading = false
            }
            IrisText {
                id: crumb
                objectName: "crumbBoard"
                visible: !pane.booru
                text: "/" + pane.feed.board + "/"
                color: Theme.accent
                font { weight: Font.Bold; underline: crumbHover.hovered }
                Accessible.role: Accessible.Link
                Accessible.name: qsTr("Board %1").arg(text)
                Accessible.onPressAction: App.openBoard(pane.feed.site, pane.feed.board)
                HoverHandler { id: crumbHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: App.openBoard(pane.feed.site, pane.feed.board) }
            }
            IrisIcon { visible: boardName.visible && crumb.visible; name: "chevron-right"; size: 12; color: Theme.textMuted }
            IrisText {
                id: boardName
                visible: text !== "" && pane.width > 560
                Layout.maximumWidth: 180
                text: pane.booru ? pane.site.name : App.boards.total >= 0 ? App.boards.titleOf(pane.feed.site, pane.feed.board) : ""
                color: Theme.textSecondary
            }
            IrisIcon { visible: boardName.visible || crumb.visible; name: "chevron-right"; size: 12; color: Theme.textMuted }
            IrisText {
                Layout.fillWidth: true
                text: (pane.booru ? qsTr("Post #%1") : qsTr("Thread #%1")).arg(pane.feed.thread)
                font.weight: Font.Medium
            }
            IrisText {
                visible: pane.width > 680
                Layout.rightMargin: 6
                text: pane.feed.stats
                color: Theme.textMuted
                font.pixelSize: Theme.fontSmall
            }
            IrisIconButton {
                objectName: "reply"
                visible: !pane.booru
                enabled: pane.feed.postCount > 0 && !pane.feed.closed && !pane.feed.archived
                iconName: "reply"
                tip: qsTr("Reply…")
                onClicked: App.replyRequested("")
            }
            IrisIconButton {
                objectName: "threadBookmark"
                iconName: pane.feed.bookmarked ? "bookmark-filled" : "bookmark"
                active: pane.feed.bookmarked
                tip: pane.feed.bookmarked ? qsTr("Remove Bookmark") : qsTr("Bookmark Thread")
                shortcutText: "Ctrl+D"
                onClicked: App.toggleBookmark()
            }
            IrisIconButton {
                objectName: "threadDownload"
                enabled: pane.feed.files.length > 0
                iconName: "download"
                tip: qsTr("Download Files…")
                onClicked: App.downloadRequested(pane.feed.files)
            }
            Item {
                implicitWidth: Theme.controlHeight
                implicitHeight: Theme.controlHeight
                IrisIconButton {
                    objectName: "threadRefresh"
                    visible: !pane.feed.loading
                    iconName: "refresh"
                    tip: qsTr("Refresh")
                    shortcutText: "F5"
                    onClicked: pane.feed.refresh()
                }
                IrisLoadingIndicator { anchors.centerIn: parent; size: 18; running: pane.feed.loading }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Theme.spaceL
            Layout.rightMargin: Theme.spaceM
            Layout.bottomMargin: Theme.spaceS
            spacing: 4
            IrisText {
                objectName: "threadTitle"
                Layout.fillWidth: true
                text: pane.feed.title
                color: Theme.textSecondary
                HoverHandler { id: titleHover }
                IrisTooltip { text: pane.feed.title; visible: titleHover.hovered && parent.truncated }
            }
            IrisText {
                visible: search.text !== ""
                text: pane.matches.length ? qsTr("%1 of %2").arg(pane.match + 1).arg(pane.matches.length) : qsTr("No matches")
                objectName: "matchCount"
                color: Theme.textMuted
                font.pixelSize: Theme.fontSmall
            }
            IrisIconButton { visible: pane.matches.length > 1; implicitWidth: 28; iconName: "chevron-up"; iconSize: 15; tip: qsTr("Previous Match"); onClicked: pane.step(-1) }
            IrisIconButton { objectName: "nextMatch"; visible: pane.matches.length > 1; implicitWidth: 28; iconName: "chevron-down"; iconSize: 15; tip: qsTr("Next Match"); onClicked: pane.step(1) }
            IrisSearchField {
                id: search
                objectName: "threadSearch"
                Layout.preferredWidth: Math.min(210, pane.width * 0.4)
                placeholderText: qsTr("Search thread…")
                onEdited: text => pane.find(text)
                Keys.onReturnPressed: event => event.modifiers & Qt.ShiftModifier ? pane.step(-1) : pane.step(1)
                onActiveFocusChanged: if (activeFocus) App.reading = true
            }
            IrisIconButton {
                id: more
                objectName: "threadMore"
                iconName: "more"
                tip: qsTr("More")
                active: menu.visible
                onClicked: menu.visible ? menu.close() : menu.popup(more, more.width - menu.width, more.height + 4)
                IrisMenu {
                    id: menu
                    IrisMenuItem { objectName: "openInBrowser"; text: qsTr("Open in Browser"); iconName: "external"; onTriggered: App.openInBrowser(pane.feed.webUrl) }
                    IrisMenuItem { objectName: "copyThreadLink"; text: qsTr("Copy Thread Link"); iconName: "link"; onTriggered: App.copy(pane.feed.webUrl, qsTr("Link copied")) }
                    IrisMenuItem { text: qsTr("Open Download Folder"); iconName: "folder"; onTriggered: App.openFolder(pane.feed.folder()) }
                    IrisMenuSeparator {}
                    IrisMenuItem { objectName: "closeThread"; text: qsTr("Close Thread"); iconName: "close"; onTriggered: { App.leave(); App.reading = false; pane.feed.close() } }
                }
            }
        }
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.border }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            ListView {
                id: list
                objectName: "postList"
                anchors.fill: parent
                clip: true
                model: pane.feed.model
                cacheBuffer: 900
                boundsBehavior: Flickable.StopAtBounds
                activeFocusOnTab: true
                highlightFollowsCurrentItem: false
                highlightMoveDuration: 0
                bottomMargin: 40
                Accessible.role: Accessible.List
                Accessible.name: qsTr("Posts")
                T.ScrollBar.vertical: IrisScrollBar {}
                Arrival { id: arrival; view: list }
                onMovementStarted: glide.stop()
                onMovementEnded: pane.rememberPosition()
                onContentYChanged: remember.restart()
                onActiveFocusChanged: if (activeFocus) App.reading = true

                Keys.onPressed: event => {
                    const page = height * 0.9
                    const moves = {
                        [Qt.Key_Up]: -70, [Qt.Key_Down]: 70, [Qt.Key_PageUp]: -page, [Qt.Key_PageDown]: page,
                        [Qt.Key_Space]: event.modifiers & Qt.ShiftModifier ? -page : page
                    }
                    if (event.key === Qt.Key_Home)
                        pane.toStart()
                    else if (event.key === Qt.Key_End)
                        pane.toEnd()
                    else if (moves[event.key]) {
                        pane.scrollBy(moves[event.key])
                    } else
                        return
                    event.accepted = true
                }

                delegate: IrisPost {
                    id: entry
                    required property int index
                    required property var model
                    readonly property string key: model.key

                    objectName: "post-" + key
                    width: ListView.view.width
                    data_: model
                    sensitive: pane.site?.nsfw ?? false
                    revealed: pane.revealed[key] ?? {}
                    spoilersShown: pane.spoilers[key] === true
                    flash: Math.max(pane.flashing === key ? fade.level : 0, pane.freshFrom >= 0 && index >= pane.freshFrom ? fresh.level : 0)
                    opacity: arrival.levelOf(entry)
                    found: pane.match >= 0 && pane.matches[pane.match] === key
                    onLinkActivated: link => { quotePreview.close(); App.openLink(link) }
                    onLinkHovered: link => quotePreview.hover(link)
                    onFileActivated: i => pane.openFile(key, i)
                    onRevealFile: i => pane.revealed = Object.assign({}, pane.revealed, { [key]: Object.assign({}, revealed, { [i]: true }) })
                    onRevealSpoilers: pane.spoilers = Object.assign({}, pane.spoilers, { [key]: true })
                    onMenuRequested: (x, y) => {
                        postMenu.post = pane.feed.model.get(index)
                        postMenu.popup(entry, x, y)
                    }
                }
            }
            Timer { id: remember; interval: 250; onTriggered: pane.rememberPosition() }

            IrisLoadingIndicator { anchors.centerIn: parent; running: pane.feed.loading && list.count === 0 }
            IrisErrorState {
                objectName: "threadError"
                anchors.fill: parent
                visible: pane.feed.error !== ""
                title: qsTr("Couldn't Load This Thread")
                message: pane.feed.error
                onAction: pane.feed.refresh()
            }
            IrisButton {
                id: jumpBackButton
                objectName: "jumpBack"
                opacity: jumpIn.level
                transform: Translate { y: (1 - jumpIn.level) * 20 }
                Entrance { id: jumpIn; target: jumpBackButton }
                visible: pane.jumps.length > 0
                anchors { right: parent.right; bottom: parent.bottom; margins: 18 }
                iconName: "undo"
                text: qsTr("Back to No.%1").arg(pane.jumps[pane.jumps.length - 1] ?? "")
                onClicked: pane.jumpBack()
            }
        }
    }

    IrisEmptyState {
        anchors.fill: parent
        visible: !App.threadOpen
        iconName: "chat"
        title: qsTr("No Thread Open")
        message: qsTr("Pick a thread from the list to read it here.")
    }

    IrisMenu {
        id: postMenu
        property var post: ({})
        readonly property string id: post.key ?? ""
        IrisMenuItem { objectName: "menuReply"; visible: !pane.booru; enabled: !pane.feed.closed && !pane.feed.archived; text: qsTr("Reply"); iconName: "reply"; onTriggered: App.replyRequested(postMenu.id) }
        IrisMenuItem { objectName: "menuCopyText"; text: qsTr("Copy Text"); iconName: "copy"; enabled: (postMenu.post.html ?? "") !== ""; onTriggered: App.copy(pane.feed.postText(postMenu.id), qsTr("Text copied")) }
        IrisMenuItem { objectName: "menuCopyLink"; text: qsTr("Copy Link"); iconName: "link"; onTriggered: App.copy(pane.feed.postLink(postMenu.id), qsTr("Link copied")) }
        IrisMenuItem { objectName: "menuDownload"; visible: (postMenu.post.files ?? []).length > 0; text: qsTr("Download Files…"); iconName: "download"; onTriggered: App.downloadRequested(pane.feed.files.filter(f => f.post === postMenu.id)) }
        IrisMenuItem { objectName: "menuReport"; visible: pane.feed.site === "4chan"; text: qsTr("Report Post"); iconName: "flag"; onTriggered: App.openInBrowser(pane.feed.reportLink(postMenu.id)) }
    }

    // ---- Quote previews ----

    T.Popup {
        id: quotePreview

        property string wanted
        property point at

        function hover(link) {
            const id = link.startsWith("quote:") ? link.slice(6) : ""
            wanted = id
            if (id) {
                wait.restart()
            } else {
                wait.stop()
                close()
            }
        }

        objectName: "quotePreview"
        parent: pane
        padding: 0
        width: Math.min(520, pane.width - 40)
        height: Math.min(card.implicitHeight + 2, pane.height * 0.6)
        x: Math.max(10, Math.min(pane.width - width - 10, at.x + 14))
        y: at.y + height + 24 < pane.height ? at.y + 18 : Math.max(8, at.y - height - 14)
        // A popup that closes on Escape turns the window's shortcuts off.
        closePolicy: T.Popup.NoAutoClose
        transformOrigin: T.Popup.Center
        enter: Transition {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.fast }
            NumberAnimation { property: "scale"; from: Theme.animated ? 0.94 : 1; to: 1; duration: Theme.normal; easing.type: Easing.OutCubic }
        }
        exit: Transition { NumberAnimation { property: "opacity"; to: 0; duration: Theme.fast } }
        background: Rectangle { color: Theme.elevated; radius: Theme.radiusM; border.color: Theme.accent }
        contentItem: Item {
            clip: true
            Loader {
                id: card
                width: parent.width
                active: quotePreview.visible && quotePreview.wanted !== ""
                sourceComponent: IrisPost {
                    data_: pane.feed.model.get(pane.feed.model.indexOf(quotePreview.wanted))
                    preview: true
                    sensitive: pane.site?.nsfw ?? false
                    revealed: pane.revealed[quotePreview.wanted] ?? {}
                    spoilersShown: pane.spoilers[quotePreview.wanted] === true
                }
            }
        }
    }
    HoverHandler { id: pointer }
    Timer {
        id: wait
        interval: 220
        onTriggered: {
            if (pane.feed.model.indexOf(quotePreview.wanted) < 0)
                return
            quotePreview.at = pointer.point.position
            quotePreview.open()
        }
    }
}
