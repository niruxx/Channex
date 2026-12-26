import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import io.github.niruxx.Channex

/// Choosing which of a thread's files to save.
IrisDialog {
    id: dialog

    property var files: []
    property var skipped: ({})
    readonly property var chosen: files.filter((_, i) => !skipped[i])

    title: qsTr("Download Files")
    preferredWidth: 640

    function start(list) {
        files = list
        skipped = {}
        folder.text = qsTr("Saving to %1").arg(App.feed.folder())
        open()
    }

    RowLayout {
        Layout.fillWidth: true
        IrisButton { flat_: true; text: qsTr("Select All"); onClicked: dialog.skipped = {} }
        IrisButton {
            objectName: "selectNone"
            flat_: true
            text: qsTr("Select None")
            onClicked: dialog.skipped = dialog.files.reduce((all, _, i) => { all[i] = true; return all }, {})
        }
        Item { Layout.fillWidth: true }
        IrisText { text: qsTr("%1 of %2").arg(dialog.chosen.length).arg(dialog.files.length); color: Theme.textMuted }
    }
    GridView {
        id: grid
        readonly property int columns: Math.max(2, Math.floor(width / 122))
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, Math.max(130, (dialog.parent?.height ?? 600) - 330))
        clip: true
        cellWidth: Math.floor(width / columns)
        cellHeight: 112
        model: dialog.files
        reuseItems: true
        boundsBehavior: Flickable.StopAtBounds
        activeFocusOnTab: true
        T.ScrollBar.vertical: IrisScrollBar {}
        Keys.onSpacePressed: if (currentIndex >= 0) toggle(currentIndex)

        function toggle(i) {
            dialog.skipped = Object.assign({}, dialog.skipped, { [i]: !dialog.skipped[i] })
        }

        delegate: T.AbstractButton {
            id: tile
            required property int index
            required property var modelData
            readonly property bool on: !dialog.skipped[index]
            objectName: "tile-" + index
            width: GridView.view.cellWidth
            height: GridView.view.cellHeight
            hoverEnabled: true
            focusPolicy: Qt.NoFocus
            checkable: false
            Accessible.role: Accessible.CheckBox
            Accessible.checked: on
            Accessible.name: modelData.name
            onClicked: { grid.currentIndex = index; grid.toggle(index) }
            contentItem: Item {
                IrisMediaThumbnail {
                    anchors { fill: parent; margins: 4 }
                    url: tile.modelData.thumb
                    video: tile.modelData.kind === "video"
                    hidden: ((App.siteInfo(App.feed.site)?.nsfw ?? false) || tile.modelData.spoiler) && (Backend.settings.blurNsfw ?? true)
                    opacity: tile.on ? 1 : 0.4
                }
                Rectangle {
                    anchors { fill: parent; margins: 3 }
                    radius: Theme.radiusS + 1
                    color: "transparent"
                    border { width: tile.on ? 2 : tile.hovered ? 1 : 0; color: Theme.accent }
                }
                Rectangle {
                    anchors { right: parent.right; top: parent.top; margins: 9 }
                    width: 20
                    height: 20
                    radius: 10
                    color: tile.on ? Theme.accent : Theme.mediaControl
                    border { width: tile.on ? 0 : 1; color: Theme.onMedia }
                    IrisIcon { visible: tile.on; anchors.centerIn: parent; name: "check"; size: 13; color: Theme.accentText }
                }
                FocusRing { visible: grid.activeFocus && tile.GridView.isCurrentItem; anchors.margins: 1 }
            }
            IrisTooltip { text: tile.modelData.name + "\n" + tile.modelData.details; visible: tile.hovered; delay: 700 }
        }
    }
    IrisText {
        id: folder
        Layout.fillWidth: true
        wrapMode: Text.WrapAnywhere
        color: Theme.textMuted
        font.pixelSize: Theme.fontSmall
    }

    actions: [
        Item { Layout.fillWidth: true },
        IrisButton { text: qsTr("Cancel"); onClicked: dialog.close() },
        IrisButton {
            objectName: "downloadStart"
            primary: true
            enabled: dialog.chosen.length > 0
            text: dialog.chosen.length === 0 ? qsTr("Download")
                  : dialog.chosen.length === 1 ? qsTr("Download 1 File") : qsTr("Download %1 Files").arg(dialog.chosen.length)
            onClicked: {
                App.saveFiles(dialog.chosen)
                dialog.close()
            }
        }
    ]
}
