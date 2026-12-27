import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import io.github.niruxx.Channex

/// The library and the current site's boards (and, on a booru, its saved
/// tag searches).
Rectangle {
    id: sidebar

    readonly property bool booru: App.site?.booru ?? false
    property var tags: []
    /// Something was picked.
    signal navigated()

    color: Theme.sidebar
    Behavior on color { ColorAnimation { duration: Theme.slow } }

    function loadTags() {
        tags = booru ? Backend.tags(App.siteId) : []
    }
    onBooruChanged: loadTags()
    Component.onCompleted: loadTags()
    Connections { target: Backend; function onTagsChanged() { sidebar.loadTags() } }
    Connections { target: App; function onSiteIdChanged() { filter.clear(); App.boards.filter = ""; sidebar.loadTags() } }

    Waves {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 110
        rising: true
        strength: Theme.classic ? 0.25 : 0.8
    }

    ColumnLayout {
        anchors { fill: parent; margins: Theme.spaceM; bottomMargin: 0 }
        spacing: 2

        IrisSearchField {
            id: filter
            objectName: "boardFilter"
            Layout.fillWidth: true
            placeholderText: qsTr("Filter boards…")
            delay: 90
            onEdited: text => App.boards.filter = text
            onAccepted: if (App.boards.model.count > 0) boardList.open(App.boards.model.get(0).key)
            Keys.onDownPressed: boardList.forceActiveFocus()
        }

        SectionLabel { text: qsTr("Library"); Layout.topMargin: Theme.spaceM }
        IrisNavigationItem {
            objectName: "navBookmarks"
            Layout.fillWidth: true
            iconName: "bookmark"
            text: qsTr("Bookmarks")
            badge: Backend.bookmarkCount
            badgeStrong: Backend.unreadCount > 0
            tip: Backend.unreadCount > 0 ? qsTr("%1 with new replies").arg(Backend.unreadCount) : ""
            current: App.page === "browse" && App.list === "bookmarks"
            onClicked: { App.show("bookmarks"); sidebar.navigated() }
        }
        IrisNavigationItem {
            objectName: "navDownloads"
            Layout.fillWidth: true
            iconName: "download"
            text: qsTr("Downloads")
            badge: Backend.activeDownloads
            badgeStrong: true
            current: App.page === "downloads"
            onClicked: { App.show("downloads"); sidebar.navigated() }
        }

        WavyLine { Layout.fillWidth: true; Layout.topMargin: 10; Layout.bottomMargin: 4 }

        SectionLabel {
            visible: sidebar.booru
            text: qsTr("Tags")
            count: sidebar.tags.length
            actionIcon: "plus"
            actionTip: qsTr("Add a Tag Search")
            onAction: App.addTagRequested()
        }
        IrisText {
            visible: sidebar.booru && sidebar.tags.length === 0
            Layout.leftMargin: 12
            Layout.bottomMargin: 8
            text: qsTr("No Saved Tags")
            color: Theme.textMuted
        }
        Repeater {
            model: sidebar.tags
            IrisNavigationItem {
                id: tagRow
                required property string modelData
                objectName: "tag-" + modelData
                Layout.fillWidth: true
                iconName: "tag"
                text: modelData
                current: App.page === "browse" && App.list === "catalog" && App.catalog.site === App.siteId && App.catalog.query === modelData
                onClicked: { App.openBoard(App.siteId, "posts", modelData); sidebar.navigated() }
                IrisIconButton {
                    objectName: "removeTag-" + tagRow.modelData
                    opacity: tagRow.hovered || hovered || activeFocus ? 1 : 0
                    anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                    implicitWidth: 26
                    implicitHeight: 26
                    iconName: "close"
                    iconSize: 13
                    tip: qsTr("Remove Tag")
                    onClicked: Backend.removeTag(App.siteId, tagRow.modelData)
                }
            }
        }

        SectionLabel {
            text: qsTr("Boards")
            count: App.boards.total
            busy: App.boards.loading
            Layout.topMargin: 2
        }
        IrisText {
            visible: text !== ""
            Layout.fillWidth: true
            Layout.margins: 12
            wrapMode: Text.Wrap
            color: Theme.textMuted
            text: App.boards.loading && App.boards.total === 0 ? qsTr("Loading boards…")
                  : App.boards.total === 0 && App.boards.error ? qsTr("Couldn't load the boards: %1").arg(App.boards.error)
                  : App.boards.model.count === 0 && App.boards.filter ? qsTr("No Matching Boards")
                  : App.boards.total === 0 ? qsTr("No Boards") : ""
        }
        IrisButton {
            visible: App.boards.total === 0 && App.boards.error !== "" && !App.boards.loading
            Layout.leftMargin: 12
            text: qsTr("Try Again")
            onClicked: App.boards.reload()
        }
        ListView {
            id: boardList
            objectName: "boardList"
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.rightMargin: -Theme.spaceM + 1
            rightMargin: 0
            clip: true
            model: App.boards.model
            activeFocusOnTab: true
            reuseItems: true
            boundsBehavior: Flickable.StopAtBounds
            bottomMargin: 12
            Accessible.role: Accessible.List
            Accessible.name: qsTr("Boards")
            T.ScrollBar.vertical: IrisScrollBar {}

            Arrival { id: arrival; view: boardList }
            Connections {
                target: App.boards.model
                // Not while filtering, which would flicker with every letter.
                function onModelReset() { if (!App.boards.filter) arrival.play() }
            }

            function open(code) {
                App.openBoard(App.siteId, code)
                sidebar.navigated()
            }
            Keys.onReturnPressed: if (currentIndex >= 0) open(App.boards.model.get(currentIndex).key)
            Keys.onEnterPressed: if (currentIndex >= 0) open(App.boards.model.get(currentIndex).key)

            delegate: Item {
                id: cell
                required property int index
                required property string key
                required property string title
                required property string description

                width: ListView.view.width
                implicitHeight: row.implicitHeight
                opacity: arrival.levelOf(cell)
                transform: Translate { x: (cell.opacity - 1) * 16 }
                IrisNavigationItem {
                    id: row
                    objectName: "board-" + cell.key
                    width: parent.width - Theme.spaceM
                    focusPolicy: Qt.NoFocus
                    code: "/" + cell.key + "/"
                    text: cell.title
                    tip: cell.description
                    current: App.page === "browse" && App.list === "catalog" && App.catalog.site === App.siteId && App.catalog.board === cell.key
                    onClicked: boardList.open(cell.key)
                    onPressAndHold: menu.popup(row, pressX, pressY)
                    TapHandler { acceptedButtons: Qt.RightButton; onTapped: at => menu.popup(row, at.position.x, at.position.y) }
                    FocusRing { anchors.margins: 0; visible: boardList.activeFocus && cell.ListView.isCurrentItem }
                }
                IrisMenu {
                    id: menu
                    IrisMenuItem { text: qsTr("Open"); iconName: "chevron-right"; onTriggered: boardList.open(cell.key) }
                    IrisMenuItem { objectName: "hideBoard"; text: qsTr("Hide from Sidebar"); iconName: "hidden"; onTriggered: App.hideBoard(App.siteId, cell.key) }
                }
            }
        }
    }
}
