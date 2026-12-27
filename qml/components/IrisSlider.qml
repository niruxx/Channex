import QtQuick
import QtQuick.Templates as T
import io.github.niruxx.Channex

/// A slider drawn for use over media.
T.Slider {
    id: slider

    property string label

    implicitWidth: 120
    implicitHeight: 28
    hoverEnabled: true
    Accessible.name: label
    background: Rectangle {
        y: (slider.height - height) / 2
        width: slider.width
        height: 4
        radius: 2
        color: Qt.alpha(Theme.onMedia, 0.28)
        Rectangle { width: slider.visualPosition * parent.width; height: parent.height; radius: 2; color: Theme.dark ? Theme.accent : Theme.onMedia }
    }
    handle: Rectangle {
        x: slider.visualPosition * (slider.width - width)
        y: (slider.height - height) / 2
        width: slider.hovered || slider.pressed || slider.visualFocus ? 14 : 10
        height: width
        radius: width / 2
        scale: slider.pressed && Theme.animated ? 1.2 : 1
        Behavior on width { NumberAnimation { duration: Theme.fast } }
        Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutBack } }
        color: Theme.onMedia
        FocusRing { control: slider; radius: width / 2 }
    }
}
