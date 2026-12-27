import QtQuick
import QtQuick.Templates as T
import io.github.niruxx.Channex

/// A thread in a catalog, as a row or (in a grid) a card.
T.AbstractButton {
    id: item

    required property var thread
    property string view: "list"
    property bool current: false
    property bool concealed: false
    readonly property bool card: view !== "list"
    readonly property bool compact: view === "compact"
    signal bookmarkToggled()

    hoverEnabled: true
    focusPolicy: Qt.NoFocus
    Accessible.role: Accessible.ListItem
    Accessible.name: thread.title + ", " + thread.stats
    Accessible.selected: current

    scale: !Theme.animated ? 1 : down ? 0.98 : card && hovered ? 1.02 : 1
    Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }

    background: Rectangle {
        radius: Theme.radiusM
        color: item.current ? Qt.alpha(Theme.selected, 0.62)
               : item.down ? Theme.pressed : item.hovered ? Theme.hover
               : item.card ? Theme.mix(Theme.background, Theme.surface, 0.55) : "transparent"
        border { width: 1; color: Qt.alpha(Theme.accent, item.current ? 1 : item.card && item.hovered ? 0.5 : 0) }
        Behavior on color { ColorAnimation { duration: Theme.fast } }
        Behavior on border.color { ColorAnimation { duration: Theme.normal } }
        PressGlow { control: item }
    }

    contentItem: Item {
        IrisMediaThumbnail {
            id: thumb
            visible: item.thread.thumb !== ""
            x: 8
            y: 8
            width: item.card ? parent.width - 16 : 105
            height: item.card ? (item.compact ? width * 0.86 : width * 0.8) : parent.height - 16
            url: item.thread.thumb
            video: item.thread.video
            hidden: item.concealed
            scale: Theme.animated && item.hovered && !item.card ? 1.03 : 1
            Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
        }
        Column {
            id: details
            readonly property int inset: item.card ? 10 : thumb.visible ? 124 : 12
            x: inset
            y: item.card ? (thumb.visible ? thumb.y + thumb.height + 7 : 10) : Math.max(8, (parent.height - height) / 2)
            width: parent.width - inset - 10
            spacing: item.compact ? 1 : 3
            Row {
                visible: !item.compact && (item.thread.sticky || item.thread.closed)
                spacing: 8
                Badge { visible: item.thread.sticky; icon: "pin"; text: qsTr("Sticky") }
                Badge { visible: item.thread.closed; icon: "lock"; text: qsTr("Closed") }
            }
            IrisText {
                id: title
                width: parent.width - (star.visible && !item.card ? 24 : 0)
                text: item.thread.title
                wrapMode: Text.Wrap
                elide: Text.ElideRight
                maximumLineCount: item.compact ? 1 : item.card ? 2 : item.thread.sticky || item.thread.closed ? 2 : 3
                font.weight: Font.Medium
            }
            IrisText {
                visible: text !== "" && !item.compact && title.lineCount === 1
                width: parent.width
                text: item.thread.excerpt
                wrapMode: Text.Wrap
                elide: Text.ElideRight
                maximumLineCount: item.card ? 2 : 1
                color: Theme.textSecondary
                font.pixelSize: Theme.fontSmall
            }
            IrisText {
                visible: !item.card
                width: parent.width
                text: "#" + item.thread.key
                color: Theme.accentAlt
                font.pixelSize: Theme.fontSmall
            }
            IrisText {
                width: parent.width
                text: item.thread.stats
                color: Theme.textMuted
                font.pixelSize: Theme.fontSmall
            }
        }
        // The small cards have no line to spare for this.
        Rectangle {
            visible: item.compact && (item.thread.sticky || item.thread.closed)
            anchors { left: thumb.left; top: thumb.top; margins: 4 }
            width: marks.width + 10
            height: 20
            radius: Theme.radiusS
            color: Theme.elevated
            opacity: 0.92
            Row {
                id: marks
                anchors.centerIn: parent
                spacing: 4
                IrisIcon { visible: item.thread.sticky; name: "pin"; size: 12; color: Theme.warning }
                IrisIcon { visible: item.thread.closed; name: "lock"; size: 12; color: Theme.warning }
            }
        }
        IrisIconButton {
            id: star
            objectName: "bookmark-" + item.thread.key
            visible: item.thread.bookmarked || item.hovered || hovered
            anchors { right: parent.right; top: parent.top; margins: item.card ? 12 : 5 }
            implicitWidth: 28
            implicitHeight: 28
            focusPolicy: Qt.NoFocus
            iconName: item.thread.bookmarked ? "bookmark-filled" : "bookmark"
            iconSize: 16
            scale: 0.5 + starIn.level * 0.5
            Entrance { id: starIn; target: star; duration: Theme.normal }
            active: item.thread.bookmarked
            tip: item.thread.bookmarked ? qsTr("Remove Bookmark") : qsTr("Bookmark Thread")
            onClicked: item.bookmarkToggled()
            Rectangle {
                z: -1
                visible: item.card
                anchors.fill: parent
                radius: Theme.radiusS
                color: Theme.elevated
                opacity: 0.92
            }
        }
    }

    component Badge: Row {
        property string icon
        property string text
        spacing: 3
        IrisIcon { anchors.verticalCenter: parent.verticalCenter; name: parent.icon; size: 12; color: Theme.warning }
        IrisText { text: parent.text; color: Theme.warning; font.pixelSize: Theme.fontTiny }
    }
}
