import QtQuick
import QtQuick.Layouts
import io.github.niruxx.Channex

/// One quiet line: what just happened, and where in the thread this is.
Rectangle {
    id: bar

    property int bottomRadius: 0
    required property var threadPane
    readonly property bool inThread: App.page === "browse" && App.threadOpen && threadPane.visible

    implicitHeight: 32
    color: Theme.sidebar
    bottomLeftRadius: bottomRadius
    bottomRightRadius: bottomRadius

    readonly property var status: {
        const feed = App.feed, catalog = App.catalog
        if (App.page === "downloads")
            return Backend.activeDownloads > 0 ? ["download", qsTr("%1 files left to download").arg(Backend.activeDownloads)] : ["check", qsTr("No active downloads")]
        if (App.page === "settings")
            return ["info", qsTr("Changes are saved as you make them")]
        if (inThread) {
            if (feed.loading)
                return ["", feed.postCount > 0 ? qsTr("Refreshing thread #%1…").arg(feed.thread) : qsTr("Loading thread #%1…").arg(feed.thread)]
            if (feed.error)
                return ["warning", qsTr("Thread #%1 couldn't be loaded").arg(feed.thread)]
            return ["info", feed.archived ? qsTr("Thread archived: #%1").arg(feed.thread)
                            : feed.closed ? qsTr("Thread closed: #%1").arg(feed.thread) : qsTr("Thread loaded: #%1").arg(feed.thread)]
        }
        if (App.list === "bookmarks")
            return ["bookmark", Backend.checkingBookmarks ? qsTr("Checking for new replies…") : qsTr("%1 bookmarks").arg(Backend.bookmarkCount)]
        if (catalog.loading)
            return ["", qsTr("Loading /%1/…").arg(catalog.board)]
        if (catalog.error)
            return ["warning", qsTr("/%1/ couldn't be loaded").arg(catalog.board)]
        return ["info", catalog.board ? qsTr("%1 threads in /%2/").arg(catalog.total).arg(catalog.board) : qsTr("Choose a board to begin")]
    }

    RowLayout {
        anchors { fill: parent; leftMargin: 14; rightMargin: 8 }
        spacing: 8
        IrisIcon { visible: bar.status[0] !== ""; name: bar.status[0]; size: 15; color: Theme.accent }
        IrisLoadingIndicator { size: 14; running: bar.status[0] === "" }
        IrisText {
            id: statusLine
            objectName: "statusText"
            Layout.fillWidth: true
            text: bar.status[1]
            opacity: news.level
            transform: Translate { y: (1 - news.level) * 8 }
            onTextChanged: if (App.page !== "downloads") news.play()
            Entrance { id: news; target: statusLine; automatic: false }
            color: Theme.textSecondary
            font.pixelSize: Theme.fontSmall
            Accessible.role: Accessible.StatusBar
            Accessible.name: text
        }
        IrisText {
            visible: bar.inThread && bar.width > 480
            text: App.feed.stats
            color: Theme.textSecondary
            font.pixelSize: Theme.fontSmall
        }
        IrisIconButton {
            visible: bar.inThread
            objectName: "toTop"
            implicitWidth: 26
            implicitHeight: 26
            iconName: "arrow-up"
            iconSize: 15
            tip: qsTr("First Post")
            shortcutText: "Home"
            onClicked: bar.threadPane.toStart()
        }
        IrisIconButton {
            visible: bar.inThread
            objectName: "toBottom"
            implicitWidth: 26
            implicitHeight: 26
            iconName: "arrow-down"
            iconSize: 15
            tip: qsTr("Last Post")
            shortcutText: "End"
            onClicked: bar.threadPane.toEnd()
        }
    }
}
