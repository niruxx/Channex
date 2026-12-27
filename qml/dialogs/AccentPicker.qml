import QtQuick
import QtQuick.Dialogs
import QtQuick.Templates as T
import io.github.niruxx.Channex

/// The accent colors, the theme's own first and any color last.
Flow {
    id: picker

    readonly property string chosen: Backend.settings.accentColor ?? ""
    readonly property bool custom: chosen !== "" && !Theme.accents.some(a => a.color === chosen || a.id === chosen)

    spacing: 8
    enabled: !Theme.classic
    opacity: enabled ? 1 : 0.4

    component Swatch: T.AbstractButton {
        id: swatch
        property color fill
        property bool selected: false
        property string tip
        property string iconName
        implicitWidth: 28
        implicitHeight: 28
        hoverEnabled: true
        scale: !Theme.animated ? 1 : down ? 0.88 : hovered ? 1.15 : 1
        Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutBack } }
        Accessible.role: Accessible.RadioButton
        Accessible.name: tip
        Accessible.checked: selected
        contentItem: Item {
            IrisIcon {
                anchors.centerIn: parent
                name: swatch.selected ? "check" : swatch.iconName
                size: 15
                color: Theme.luminance(swatch.fill) > 0.36 ? "#1b1426" : "#ffffff"
            }
        }
        background: Rectangle {
            radius: width / 2
            color: swatch.fill
            border { width: swatch.selected ? 2 : 1; color: swatch.selected ? Theme.text : Theme.border }
            FocusRing { control: swatch; radius: width / 2 }
        }
        IrisTooltip { text: swatch.tip; visible: swatch.hovered }
    }

    Swatch {
        objectName: "accent-default"
        fill: Theme.palette_.accent
        selected: picker.chosen === ""
        tip: Theme.system ? qsTr("System accent") : qsTr("Theme default")
        onClicked: Backend.setSetting("accentColor", null)
    }
    Repeater {
        model: Theme.accents
        Swatch {
            required property var modelData
            objectName: "accent-" + modelData.id
            fill: modelData.color
            selected: picker.chosen === modelData.color || picker.chosen === modelData.id
            tip: modelData.name
            onClicked: Backend.setSetting("accentColor", modelData.color)
        }
    }
    Swatch {
        objectName: "accent-custom"
        fill: picker.custom ? picker.chosen : Theme.surface
        iconName: "palette"
        selected: picker.custom
        tip: qsTr("Custom…")
        onClicked: {
            dialog.selectedColor = picker.chosen || Theme.accent
            dialog.open()
        }
    }
    ColorDialog {
        id: dialog
        title: qsTr("Accent Color")
        onAccepted: Backend.setSetting("accentColor", "#" + Theme.hex(selectedColor).slice(0, 6))
    }
}
