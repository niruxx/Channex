import QtQuick
import QtQuick.Templates as T
import io.github.niruxx.Channex

/// Themes as small previews of themselves.
Flow {
    id: picker

    property var themes: Theme.modes

    spacing: 10

    Repeater {
        model: picker.themes
        T.AbstractButton {
            id: option
            required property var modelData
            readonly property var look: Theme.palettes[modelData.id] ?? Theme.desktopPalette
            readonly property bool current: modelData.id === "system" ? Theme.system : Theme.id === modelData.id
            objectName: "theme-" + modelData.id
            implicitWidth: 112
            implicitHeight: 92
            hoverEnabled: true
            scale: !Theme.animated ? 1 : down ? 0.95 : hovered ? 1.04 : 1
            Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutBack } }
            Accessible.role: Accessible.RadioButton
            Accessible.name: modelData.name
            Accessible.checked: current
            onClicked: Backend.setSetting("theme", modelData.id)
            contentItem: Item {
                Rectangle {
                    width: parent.width
                    height: 66
                    radius: Theme.radiusM
                    color: option.look.background
                    border { width: option.current ? 2 : 1; color: option.current ? Theme.accent : option.hovered ? Theme.textMuted : Theme.border }
                    Behavior on border.color { ColorAnimation { duration: Theme.normal } }
                    Rectangle { x: 2; y: 2; width: 30; height: parent.height - 4; color: option.look.sidebar; topLeftRadius: Theme.radiusM - 2; bottomLeftRadius: Theme.radiusM - 2 }
                    Rectangle { x: 7; y: 12; width: 20; height: 6; radius: 3; color: option.look.selected }
                    Rectangle { x: 7; y: 24; width: 15; height: 4; radius: 2; color: option.look.textMuted }
                    Rectangle { x: 7; y: 34; width: 18; height: 4; radius: 2; color: option.look.textMuted }
                    Rectangle { x: 42; y: 12; width: 46; height: 5; radius: 2; color: option.look.text }
                    Rectangle { x: 42; y: 24; width: 58; height: 4; radius: 2; color: option.look.textSecondary }
                    Rectangle { x: 42; y: 34; width: 50; height: 4; radius: 2; color: option.look.textSecondary }
                    Rectangle { x: 42; y: 46; width: 26; height: 8; radius: 4; color: option.look.accent }
                    FocusRing { control: option }
                }
                IrisText {
                    y: 72
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: option.modelData.name
                    font { pixelSize: Theme.fontSmall; weight: option.current ? Font.DemiBold : Font.Normal }
                }
            }
        }
    }
}
