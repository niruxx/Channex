import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import io.github.niruxx.Channex

Rectangle {
    id: pane

    readonly property var bookmarks: App.bookmarks

    color: Theme.background

    Connections {
        target: App
        function onSearchRequested() {
            if (pane.visible && !(App.reading && App.threadOpen))
                search.forceActiveFocus()
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        PaneHeader {
            title: qsTr("Bookmarks")
            IrisIconButton {
                objectName: "checkBookmarks"
                visible: !Backend.checkingBookmarks
                enabled: Backend.bookmarkCount > 0
                iconName: "refresh"
                tip: qsTr("Check for New Replies")
                onClicked: Backend.checkBookmarks()
            }
            Item {
                visible: Backend.checkingBookmarks
                implicitWidth: Theme.controlHeight
                implicitHeight: Theme.controlHeight
                IrisLoadingIndicator { anchors.centerIn: parent; size: 18 }
            }
        }
        RowLayout {
            visible: Backend.bookmarkCount > 0
            Layout.fillWidth: true
            Layout.margins: Theme.spaceM
            Layout.topMargin: Theme.spaceXs
            Layout.bottomMargin: Theme.spaceS
            spacing: Theme.spaceXs
            IrisSearchField {
                id: search
                objectName: "bookmarkSearch"
                Layout.fillWidth: true
                placeholderText: qsTr("Search bookmarks")
                onEdited: text => pane.bookmarks.query = text
            }
            IrisComboBox {
                objectName: "bookmarkSort"
                plain: true
                label: qsTr("Sort")
                model: [
                    { id: "added", name: qsTr("Recently added") },
                    { id: "new", name: qsTr("New replies") },
                    { id: "title", name: qsTr("Title") }
                ]
                current: pane.bookmarks.sort
                onChosen: id => pane.bookmarks.sort = id
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            ListView {
                id: list
                objectName: "bookmarkList"
                anchors.fill: parent
                clip: true
                model: pane.bookmarks.model
                boundsBehavior: Flickable.StopAtBounds
                activeFocusOnTab: true
                bottomMargin: 8
                onVisibleChanged: if (visible) arrival.play()
                Arrival { id: arrival; view: list }
                displaced: Transition { NumberAnimation { property: "y"; duration: Theme.slow; easing.type: Easing.OutCubic } }
                Accessible.role: Accessible.List
                Accessible.name: qsTr("Bookmarks")
                T.ScrollBar.vertical: IrisScrollBar {}
                Keys.onReturnPressed: if (currentIndex >= 0) open(currentIndex)
                Keys.onEnterPressed: if (currentIndex >= 0) open(currentIndex)
                Keys.onDeletePressed: if (currentIndex >= 0) removeAt(currentIndex)

                function open(index) {
                    const b = pane.bookmarks.model.get(index)
                    App.openThread(b.siteId, b.board, b.threadId)
                }
                function removeAt(index) {
                    const b = pane.bookmarks.model.get(index)
                    Backend.removeBookmark(b.siteId, b.board, b.threadId)
                    App.toast(qsTr("Bookmark removed"))
                }

                delegate: T.ItemDelegate {
                    id: row
                    required property int index
                    required property var model
                    readonly property bool current: App.feed.thread === model.threadId && App.feed.board === model.board && App.feed.site === model.siteId

                    objectName: "bookmarkRow-" + model.threadId
                    width: ListView.view.width
                    height: Math.round(78 * Math.max(1, Theme.textScale))
                    opacity: arrival.levelOf(row)
                    hoverEnabled: true
                    focusPolicy: Qt.NoFocus
                    Accessible.name: model.title + ", " + model.place + (model.newReplies > 0 ? ", " + qsTr("%1 new").arg(model.newReplies) : "")
                    onClicked: { list.currentIndex = index; list.open(index) }
                    background: Item {
                        Rectangle {
                            anchors { fill: parent; leftMargin: 6; rightMargin: 10; topMargin: 2; bottomMargin: 2 }
                            radius: Theme.radiusM
                            color: row.current ? Qt.alpha(Theme.selected, 0.62) : row.down ? Theme.pressed : row.hovered ? Theme.hover : "transparent"
                            border { width: 1; color: Qt.alpha(Theme.accent, row.current ? 1 : 0) }
                            Behavior on color { ColorAnimation { duration: Theme.fast } }
                            Behavior on border.color { ColorAnimation { duration: Theme.normal } }
                            PressGlow { control: row }
                            FocusRing { visible: list.activeFocus && row.ListView.isCurrentItem; anchors.margins: 0 }
                        }
                    }
                    contentItem: Item {
                        IrisMediaThumbnail {
                            id: picture
                            x: 14
                            anchors.verticalCenter: parent.verticalCenter
                            width: 60
                            height: parent.height - 20
                            url: row.model.thumb
                            hidden: row.model.sensitive && (Backend.settings.blurNsfw ?? true)
                            fallbackIcon: "bookmark"
                            scale: Theme.animated && row.hovered ? 1.05 : 1
                            Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
                        }
                        Column {
                            anchors { left: picture.right; leftMargin: 12; right: remove.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                            spacing: 3
                            IrisText {
                                width: parent.width
                                text: row.model.title
                                wrapMode: Text.Wrap
                                elide: Text.ElideRight
                                maximumLineCount: 2
                                font.weight: Font.Medium
                            }
                            Row {
                                width: parent.width
                                spacing: 8
                                Rectangle {
                                    visible: row.model.newReplies > 0
                                    height: 17
                                    width: fresh.implicitWidth + 12
                                    radius: 8.5
                                    color: Theme.accent
                                    IrisText {
                                        id: fresh
                                        anchors.centerIn: parent
                                        text: qsTr("%1 new").arg(row.model.newReplies)
                                        color: Theme.accentText
                                        font { pixelSize: Theme.fontTiny; weight: Font.Bold }
                                    }
                                }
                                IrisText {
                                    width: parent.width - (row.model.newReplies > 0 ? fresh.implicitWidth + 20 : 0)
                                    text: row.model.place
                                    color: Theme.textMuted
                                    font.pixelSize: Theme.fontSmall
                                }
                            }
                        }
                        IrisIconButton {
                            id: remove
                            objectName: "removeBookmark-" + row.model.threadId
                            anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                            opacity: row.hovered || hovered || visualFocus ? 1 : 0
                            focusPolicy: Qt.NoFocus
                            iconName: "trash"
                            iconSize: 17
                            tip: qsTr("Remove Bookmark")
                            onClicked: list.removeAt(row.index)
                        }
                    }
                }
            }
            IrisEmptyState {
                objectName: "bookmarksEmpty"
                anchors.fill: parent
                visible: list.count === 0
                iconName: Backend.bookmarkCount > 0 ? "search" : "bookmark"
                title: Backend.bookmarkCount > 0 ? qsTr("No Matching Bookmarks") : qsTr("No Bookmarks")
                message: Backend.bookmarkCount > 0 ? qsTr("Try a different search.") : qsTr("Bookmark threads to keep track of their new replies here.")
            }
        }
    }
}
