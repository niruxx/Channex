import QtQuick
import io.github.niruxx.Channex

/// Light that spreads over a control when it's pressed.
Rectangle {
    id: glow

    required property Item control
    property color ink: Theme.accent
    // The property: not every control has a signal for it.
    readonly property bool pressed: control.pressed
    onPressedChanged: if (pressed && Theme.animated) run.restart()

    anchors.fill: parent
    radius: parent.radius
    color: ink
    opacity: 0

    ParallelAnimation {
        id: run
        NumberAnimation { target: glow; property: "scale"; from: 0.5; to: 1; duration: Theme.slow; easing.type: Easing.OutCubic }
        NumberAnimation { target: glow; property: "opacity"; from: 0.32; to: 0; duration: Theme.slow * 1.4; easing.type: Easing.OutQuad }
    }
}
