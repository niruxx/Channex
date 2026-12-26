import QtQuick
import QtQuick.Window
import QtQuick.Templates as T
import io.github.niruxx.Channex

/// A drop-down of `[{id, name}]`. `current` is the chosen id; `chosen` is
/// emitted when the user picks one.
T.ComboBox {
    id: combo

    property var current
    property string label
    /// Just text and an arrow, for toolbars.
    property bool plain: false
    signal chosen(var id)

    textRole: "name"
    valueRole: "id"
    currentIndex: Math.max(-1, (model ?? []).findIndex(o => o.id === current))
    onActivated: index => {
        chosen(model[index].id)
        // Selecting broke the binding; the new value comes back through it.
        currentIndex = Qt.binding(() => (model ?? []).findIndex(o => o.id === current))
    }

    implicitHeight: Theme.controlHeight
    implicitWidth: plain ? title.implicitWidth + 40 : 210
    leftPadding: plain ? 8 : 12
    rightPadding: 28
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.name: label
    Accessible.role: Accessible.ComboBox

    contentItem: IrisText {
        id: title
        verticalAlignment: Text.AlignVCenter
        text: combo.displayText
        color: combo.plain ? Theme.textSecondary : Theme.text
    }
    indicator: IrisIcon {
        x: combo.width - width - 9
        anchors.verticalCenter: parent.verticalCenter
        name: "chevron-down"
        size: 14
    }
    background: Rectangle {
        radius: Theme.radiusM
        color: combo.plain
               ? (combo.hovered || combo.down ? Theme.hover : "transparent")
               : Theme.mix(Theme.surface, Theme.text, combo.hovered ? 0.07 : 0)
        border { width: combo.plain ? 0 : 1; color: Theme.border }
        FocusRing { control: combo }
    }
    delegate: T.ItemDelegate {
        id: option

        required property int index
        required property var modelData

        width: ListView.view?.width ?? 0
        implicitHeight: Theme.controlHeight - 2
        highlighted: combo.highlightedIndex === index
        hoverEnabled: true
        Accessible.name: modelData.name
        contentItem: Item {
            IrisText {
                x: 10
                width: parent.width - 40
                anchors.verticalCenter: parent.verticalCenter
                text: option.modelData.name
            }
            IrisIcon {
                visible: combo.currentIndex === option.index
                anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter }
                name: "check"
                color: Theme.accent
                size: 16
            }
        }
        background: Rectangle {
            radius: Theme.radiusS
            color: option.highlighted ? Theme.selected : "transparent"
        }
    }
    popup: T.Popup {
        y: combo.height + 4
        width: Math.max(combo.width, 210)
        height: Math.min(contentItem.implicitHeight + 10, (combo.Window.height || 600) - 24)
        padding: 5
        margins: 8
        contentItem: ListView {
            clip: true
            implicitHeight: contentHeight
            model: combo.popup.visible ? combo.delegateModel : null
            currentIndex: combo.highlightedIndex
            boundsBehavior: Flickable.StopAtBounds
            T.ScrollBar.vertical: IrisScrollBar {}
        }
        background: Rectangle {
            color: Theme.elevated
            radius: Theme.radiusM
            border.color: Theme.border
        }
    }
}
