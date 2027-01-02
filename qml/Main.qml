import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import io.github.niruxx.Channex

Window {
    id: window

    property bool webAvailable: false
    property string startUrl
    readonly property bool ownFrame: !(Backend.settings.systemTitleBar ?? false)
    readonly property bool filled: visibility === Window.Maximized || visibility === Window.FullScreen
    readonly property int cornerRadius: ownFrame && !filled ? Theme.radiusL : 0

    // How much fits: everything, the sidebar on demand, or one pane.
    readonly property bool roomy: width >= 1000
    readonly property bool narrow: width < 720
    property bool sidebarWanted: true
    property bool sidebarOpen: false
    property bool settled: false
    property bool listWanted: true
    property int sidebarWidth: 260
    property int listWidth: 390
    readonly property bool listShown: narrow ? !App.reading : listWanted || !App.threadOpen
    readonly property bool readerShown: narrow ? App.reading : true

    minimumWidth: 360
    minimumHeight: 294
    title: App.page === "browse" && App.feed.title ? App.feed.title + " – Channex" : "Channex"
    color: ownFrame ? "transparent" : Theme.background
    flags: ownFrame ? Qt.Window | Qt.FramelessWindowHint : Qt.Window

    function toggleSidebar() {
        if (roomy)
            sidebarWanted = !sidebarWanted
        else
            sidebarOpen = !sidebarOpen
    }

    function toggleMaximized() {
        if (visibility === Window.Maximized)
            showNormal()
        else
            showMaximized()
    }

    function goBack() {
        if (viewer.shown)
            viewer.close()
        else if (!(App.page === "browse" && threadPane.visible && threadPane.jumpBack()))
            App.goBack()
    }

    function saveState() {
        const state = {
            maximized: visibility === Window.Maximized,
            sidebar_width: sidebarWidth, catalog_width: listWidth,
            sidebar_visible: sidebarWanted, catalog_visible: listWanted
        }
        if (!filled)
            Object.assign(state, { width, height })
        if (App.catalog.site)
            Object.assign(state, { last_site: App.catalog.site, last_board: App.catalog.board })
        Backend.saveWindowState(state)
    }

    Component.onCompleted: {
        const state = Backend.windowState()
        width = Math.max(minimumWidth, Math.min(state.width, Screen.desktopAvailableWidth || state.width))
        height = Math.max(minimumHeight, Math.min(state.height, Screen.desktopAvailableHeight || state.height))
        sidebarWidth = Math.max(180, Math.min(420, state.sidebar_width))
        listWidth = Math.max(280, Math.min(720, state.catalog_width))
        sidebarWanted = state.sidebar_visible
        listWanted = state.catalog_visible
        const site = App.siteInfo(state.last_site) ? state.last_site : "4chan"
        App.boards.site = site
        if (state.last_board)
            App.catalog.open(site, state.last_board, "")
        if (state.maximized)
            showMaximized()
        else
            show()
        Qt.callLater(() => settled = true)
        if (startUrl && !App.openAddress(startUrl))
            App.toast(qsTr("That isn't a thread on a site Channex knows"))
        if (Backend.startNotice)
            App.toast(Backend.startNotice)
        if (!Backend.settings.hasCompletedOnboarding)
            App.welcomeRequested()
    }
    onClosing: saveState()
    Binding { target: Tide; property: "watched"; value: window.active && !viewer.shown }
    // Whatever had the focus is gone: keep keys coming.
    onActiveFocusItemChanged: if (activeFocusItem === contentItem) frame.forceActiveFocus()

    Connections {
        target: Desktop
        function onActivated(url) {
            window.raise()
            window.requestActivate()
            if (url && !App.openAddress(url))
                App.toast(qsTr("That isn't a thread on a site Channex knows"))
        }
    }
    Connections {
        target: Backend
        function onJobFinished(text, folder) {
            App.toast(text, qsTr("Open Folder"), () => App.openFolder(folder))
            if (!window.active && Backend.settings.notifyDownloads)
                Desktop.notify(qsTr("Downloads"), text)
        }
        function onBookmarksChecked(failed) {
            if (failed > 0)
                App.toast(failed === 1 ? qsTr("1 thread couldn't be checked") : qsTr("%1 threads couldn't be checked").arg(failed))
            else
                App.toast(qsTr("Bookmarks are up to date"))
        }
    }
    Timer {
        interval: 1000 * (Backend.settings.threadRefreshSeconds || 60)
        running: Backend.settings.threadRefreshSeconds > 0 && window.active && App.page === "browse" && App.threadOpen
                 && !App.feed.closed && !App.feed.archived
        repeat: true
        onTriggered: App.feed.refresh()
    }

    // ---- Keyboard ----

    Shortcut { sequence: "Ctrl+Q"; context: Qt.ApplicationShortcut; onActivated: window.close() }
    Shortcut { sequence: "Ctrl+W"; onActivated: window.close() }
    Shortcut { sequences: ["Ctrl+?", "Ctrl+/"]; onActivated: App.shortcutsRequested() }
    Shortcut { sequence: "Ctrl+,"; onActivated: App.show("settings") }
    Shortcut { sequence: "F9"; onActivated: window.toggleSidebar() }
    Shortcut { sequence: "Shift+F9"; onActivated: window.listWanted = !window.listWanted }
    Shortcut { sequence: "F11"; onActivated: window.visibility === Window.FullScreen ? window.showNormal() : window.showFullScreen() }
    Shortcut { sequence: "Ctrl+F"; enabled: !viewer.shown; onActivated: App.searchRequested() }
    Shortcut { sequences: ["F5", "Ctrl+R"]; enabled: !viewer.shown; onActivated: App.refresh() }
    Shortcut { sequence: "Ctrl+D"; onActivated: App.toggleBookmark() }
    Shortcut { sequences: ["Alt+Left", "Back"]; onActivated: window.goBack() }
    Shortcut { sequence: "Ctrl+J"; onActivated: App.show("downloads") }
    Shortcut { sequence: "Ctrl+B"; onActivated: App.show("bookmarks") }

    // ---- What's on screen ----

    Rectangle {
        id: frame
        focus: true
        // Typing with nothing else to take it searches the catalog.
        Keys.onPressed: event => {
            const plain = !(event.modifiers & ~(Qt.ShiftModifier | Qt.KeypadModifier))
            if (plain && /^[^\s\x00-\x1f\x7f]$/u.test(event.text) && catalogPane.visible && !viewer.shown) {
                catalogPane.typeToSearch(event.text)
                event.accepted = true
            }
        }
        anchors.fill: parent
        color: Theme.background
        Behavior on color { ColorAnimation { duration: Theme.slow } }
        radius: window.cornerRadius
        border { width: window.cornerRadius ? 1 : 0; color: Theme.border }

        // The mouse's back button.
        TapHandler { acceptedButtons: Qt.BackButton; onTapped: window.goBack() }

        DropArea {
            anchors.fill: parent
            keys: ["text/uri-list", "text/plain"]
            onDropped: drop => {
                const text = drop.hasUrls ? drop.urls[0].toString() : drop.text
                if (App.openAddress(text))
                    drop.accept()
                else
                    App.toast(qsTr("That isn't a thread on a site Channex knows"))
            }
        }

        ColumnLayout {
            anchors { fill: parent; margins: frame.border.width }
            spacing: 0

            HeaderBar {
                Layout.fillWidth: true
                window: window
            }
            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.border }

            Item {
                id: middle
                Layout.fillWidth: true
                Layout.fillHeight: true

                RowLayout {
                    anchors.fill: parent
                    spacing: 0

                    Sidebar {
                        id: docked
                        opacity: dockedIn.level
                        transform: Translate { x: (dockedIn.level - 1) * 24 }
                        Entrance { id: dockedIn; target: docked }
                        visible: window.roomy && window.sidebarWanted
                        Layout.preferredWidth: window.sidebarWidth
                        Layout.fillHeight: true
                    }
                    IrisSplitPane {
                        visible: docked.visible
                        Layout.fillHeight: true
                        label: qsTr("Sidebar width")
                        size: window.sidebarWidth
                        minimum: 180
                        maximum: 420
                        onResized: size => window.sidebarWidth = size
                    }

                    CatalogPane {
                        id: catalogPane
                        opacity: catalogIn.level
                        transform: Translate { x: (catalogIn.level - 1) * 18 }
                        Entrance { id: catalogIn; target: catalogPane }
                        visible: App.page === "browse" && App.list === "catalog" && window.listShown
                        Layout.fillHeight: true
                        Layout.fillWidth: window.narrow
                        Layout.preferredWidth: splitter.size
                    }
                    BookmarksPane {
                        id: bookmarksPane
                        opacity: bookmarksIn.level
                        transform: Translate { x: (bookmarksIn.level - 1) * 18 }
                        Entrance { id: bookmarksIn; target: bookmarksPane }
                        visible: App.page === "browse" && App.list === "bookmarks" && window.listShown
                        Layout.fillHeight: true
                        Layout.fillWidth: window.narrow
                        Layout.preferredWidth: splitter.size
                    }
                    IrisSplitPane {
                        id: splitter
                        visible: App.page === "browse" && !window.narrow && window.listShown
                        Layout.fillHeight: true
                        label: qsTr("Thread list width")
                        minimum: 280
                        maximum: Math.max(280, middle.width - (docked.visible ? window.sidebarWidth : 0) - 340)
                        size: Math.min(window.listWidth, maximum)
                        onResized: size => window.listWidth = size
                    }
                    ThreadPane {
                        id: threadPane
                        opacity: threadIn.level
                        transform: Translate { x: (threadIn.level - 1) * -18 }
                        Entrance { id: threadIn; target: threadPane }
                        visible: App.page === "browse" && window.readerShown
                        Layout.fillHeight: true
                        Layout.fillWidth: true
                    }

                    DownloadsPage {
                        id: downloadsPage
                        opacity: downloadsIn.level
                        transform: Translate { y: (downloadsIn.level - 1) * -18 }
                        Entrance { id: downloadsIn; target: downloadsPage }
                        visible: App.page === "downloads"
                        Layout.fillHeight: true
                        Layout.fillWidth: true
                    }
                    SettingsPage {
                        id: settingsPage
                        opacity: settingsIn.level
                        transform: Translate { y: (settingsIn.level - 1) * -18 }
                        Entrance { id: settingsIn; target: settingsPage }
                        visible: App.page === "settings"
                        Layout.fillHeight: true
                        Layout.fillWidth: true
                    }
                }

                // Without room for it, the sidebar slides over the rest.
                Rectangle {
                    anchors.fill: parent
                    visible: opacity > 0
                    opacity: !window.roomy && window.sidebarOpen ? 1 : 0
                    color: Theme.scrim
                    Behavior on opacity { NumberAnimation { duration: Theme.normal } }
                    MouseArea { anchors.fill: parent; hoverEnabled: true; onClicked: window.sidebarOpen = false; onWheel: {} }
                }
                Sidebar {
                    id: drawer
                    width: Math.min(300, middle.width - 48)
                    height: parent.height
                    x: !window.roomy && window.sidebarOpen ? 0 : -width - 1
                    visible: x > -width
                    onNavigated: window.sidebarOpen = false
                    // Only when it's used, not while the window finds its size.
                    Behavior on x { enabled: !window.roomy && window.settled; NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
                    Rectangle { anchors { left: parent.right }  width: 1; height: parent.height; color: Theme.border }
                }

                ToastArea { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 18 } }
            }

            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.border }
            IrisStatusBar {
                Layout.fillWidth: true
                bottomRadius: window.cornerRadius
                threadPane: threadPane
            }
        }

        MediaViewer {
            id: viewer
            anchors { fill: parent; margins: frame.border.width }
            window: window
        }
        ResizeEdges {
            anchors.fill: parent
            window: window
            enabled: window.ownFrame && !window.filled
        }
    }

    Dialogs { anchors.fill: parent }
    Connections {
        target: App
        function onWebRequested(address) {
            if (!window.webAvailable) {
                App.openInBrowser(address)
                return
            }
            const component = Qt.createComponent("qrc:/web/BoardWindow.qml")
            if (component.status !== Component.Ready || !component.createObject(window, { address: address })) {
                console.warn(component.errorString())
                App.openInBrowser(address)
            }
        }
    }
}
