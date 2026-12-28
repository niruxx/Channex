import QtQuick
import QtQuick.Shapes
import io.github.niruxx.Channex

/// The flowing lines behind the header and at the foot of the sidebar.
Item {
    id: waves

    property bool rising: false
    property real strength: Theme.classic ? 0.35 : 1

    /// From -1 to 1. Whole `turns` only, so that it meets where the phase
    /// starts over.
    function swell(turns, offset) {
        return Theme.animated ? Math.sin(Tide.phase * turns + offset) : 0
    }

    clip: true
    Accessible.ignored: true

    Repeater {
        model: 5
        Shape {
            id: wave
            required property int index
            readonly property real w: waves.width
            readonly property real h: waves.height
            readonly property real base: h * (waves.rising ? 0.42 + index * 0.13 : 0.18 + index * 0.17)

            anchors.fill: parent
            // Up and down, and sideways from the end that isn't faded out.
            // Never wider than the item, which would cut off the thin end.
            transform: Scale {
                origin { x: waves.rising ? 0 : wave.w; y: wave.h }
                xScale: Theme.animated ? 0.91 + 0.09 * waves.swell(1, wave.index * 1.7) : 1
                yScale: 1 + 0.16 * waves.swell(1 + wave.index % 2, wave.index * 1.3)
            }
            preferredRendererType: Shape.CurveRenderer
            opacity: (Theme.dark ? 0.24 : 0.17) * waves.strength
            ShapePath {
                strokeWidth: 1
                strokeColor: Qt.alpha(Theme.accent, 0.55)
                fillGradient: LinearGradient {
                    x1: waves.rising ? wave.w : 0
                    x2: waves.rising ? 0 : wave.w
                    y1: 0
                    y2: waves.rising ? wave.h : 0
                    GradientStop { position: 0; color: Qt.alpha(Theme.accent, 0) }
                    GradientStop { position: 1; color: Qt.alpha(wave.index % 2 ? Theme.accentAlt : Theme.accent, 0.42) }
                }
                startX: -2
                startY: wave.h + 2
                PathLine { x: -2; y: waves.rising ? wave.base - wave.h * 0.3 : wave.h + 2 }
                PathCubic {
                    x: wave.w + 2
                    y: waves.rising ? wave.h * (1.02 + wave.index * 0.03) : wave.base - wave.h * 0.4
                    control1X: wave.w * (0.3 + wave.index * 0.05)
                    control1Y: waves.rising ? wave.base - wave.h * 0.25 : wave.h * (1.1 - wave.index * 0.12)
                    control2X: wave.w * (0.55 + wave.index * 0.06)
                    control2Y: waves.rising ? wave.h * 1.1 : wave.base - wave.h * (0.7 - wave.index * 0.25)
                }
                PathLine { x: wave.w + 2; y: wave.h + 2 }
            }
        }
    }
}
