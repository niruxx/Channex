import QtQuick
import QtQuick.Window
import io.github.niruxx.Channex

/// One image or GIF, to zoom and pan. `zoom` 1 fits the view.
Item {
    id: stage

    required property MediaLoader loader
    property string thumbUrl
    /// The size the site gave, until the real one is known.
    property size expected
    readonly property bool zoomed: zoom > 1.001
    property real zoom: 1
    property real panX: 0
    property real panY: 0

    readonly property Item shown: loader.animated ? movie : picture
    readonly property bool ready: loader.source !== "" && (loader.animated ? movie.ready : picture.status === Image.Ready)
    readonly property bool broken: loader.source !== "" && (loader.animated ? movie.failed : picture.status === Image.Error)
    // One image pixel per screen pixel, in logical pixels.
    readonly property real naturalWidth: (ready ? shown.implicitWidth : expected.width || 1) / Screen.devicePixelRatio
    readonly property real naturalHeight: (ready ? shown.implicitHeight : expected.height || 1) / Screen.devicePixelRatio
    readonly property real fit: Math.min(1, width / naturalWidth, height / naturalHeight)
    readonly property real maximum: Math.max(8 / fit, 1)

    signal swiped(int by)

    clip: true

    /// The next change of zoom is to be smooth. Dragging and pinching follow
    /// the hand instead.
    function glide() {
        if (Theme.animated && ready)
            gliding.restart()
    }
    Timer { id: gliding; interval: Theme.normal + 40 }

    function reset() {
        gliding.stop()
        zoom = 1
        panX = 0
        panY = 0
    }

    /// Changes the zoom, keeping the point under (x, y) where it is.
    function zoomTo(value, x = width / 2, y = height / 2) {
        const next = Math.max(1, Math.min(maximum, value))
        const cx = x - width / 2, cy = y - height / 2
        const scale = next / zoom
        const px = cx - (cx - panX) * scale, py = cy - (cy - panY) * scale
        zoom = next
        pan(px, py)
    }

    function pan(x, y) {
        const roomX = Math.max(0, (naturalWidth * fit * zoom - width) / 2)
        const roomY = Math.max(0, (naturalHeight * fit * zoom - height) / 2)
        panX = Math.max(-roomX, Math.min(roomX, x))
        panY = Math.max(-roomY, Math.min(roomY, y))
    }

    function glideTo(value) {
        glide()
        zoomTo(value)
    }

    /// Between fitting and actual size (or twice, if it fits as it is).
    function toggleZoom(x, y) {
        glide()
        if (zoomed)
            zoomTo(1, x, y)
        else
            zoomTo(fit < 0.999 ? 1 / fit : 2, x, y)
    }

    onWidthChanged: pan(panX, panY)
    onHeightChanged: pan(panX, panY)

    Item {
        id: canvas
        // Placed by the sizes it will have, not those it passes through.
        readonly property real targetWidth: stage.naturalWidth * stage.fit * stage.zoom
        readonly property real targetHeight: stage.naturalHeight * stage.fit * stage.zoom
        width: targetWidth
        height: targetHeight
        x: (stage.width - targetWidth) / 2 + stage.panX
        y: (stage.height - targetHeight) / 2 + stage.panY
        Behavior on x { enabled: gliding.running; NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
        Behavior on y { enabled: gliding.running; NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
        Behavior on width { enabled: gliding.running; NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
        Behavior on height { enabled: gliding.running; NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }

        IrisMediaThumbnail {
            anchors.fill: parent
            visible: !stage.ready && url !== ""
            opacity: 0.6
            url: stage.thumbUrl
            fit: true
            radius: 0
        }
        Image {
            id: picture
            anchors.fill: parent
            visible: !stage.loader.animated
            source: stage.loader.animated ? "" : stage.loader.source
            cache: false
            smooth: true
            mipmap: true
        }
        AnimatedMedia {
            id: movie
            anchors.fill: parent
            visible: stage.loader.animated
            source: stage.loader.animated ? stage.loader.source : ""
            playing: stage.visible
        }
    }

    WheelHandler {
        acceptedModifiers: Qt.ControlModifier
        onWheel: event => { stage.glide(); stage.zoomTo(stage.zoom * (event.angleDelta.y > 0 ? 1.25 : 0.8), event.x, event.y) }
    }
    WheelHandler {
        enabled: stage.zoomed
        acceptedModifiers: Qt.NoModifier
        onWheel: event => stage.pan(stage.panX + event.angleDelta.x / 2, stage.panY + event.angleDelta.y / 2)
    }
    PinchHandler {
        id: pinch
        target: null
        property real from: 1
        onActiveChanged: if (active) from = stage.zoom
        onActiveScaleChanged: if (active) stage.zoomTo(from * activeScale, centroid.position.x, centroid.position.y)
    }
    DragHandler {
        id: drag
        target: null
        property point from
        enabled: stage.zoomed
        onActiveChanged: {
            if (active) {
                gliding.stop()
                from = Qt.point(stage.panX, stage.panY)
            }
        }
        onActiveTranslationChanged: if (active) stage.pan(from.x + activeTranslation.x, from.y + activeTranslation.y)
        cursorShape: active ? Qt.ClosedHandCursor : undefined
    }
    DragHandler {
        target: null
        enabled: !stage.zoomed
        acceptedDevices: PointerDevice.TouchScreen
        yAxis.enabled: false
        property real distance: 0
        onActiveTranslationChanged: if (active) distance = activeTranslation.x
        onActiveChanged: {
            if (active) {
                distance = 0
            } else if (Math.abs(distance) > 60) {
                stage.swiped(distance < 0 ? 1 : -1)
            }
        }
    }
    TapHandler {
        gesturePolicy: TapHandler.DragThreshold
        onTapped: point => { if (stage.ready) stage.toggleZoom(point.position.x, point.position.y) }
    }
}
