import QtQuick
import QtQuick.Window
import io.github.niruxx.Channex

/// A thumbnail, fetched and prepared off the UI thread at the size it's
/// shown. Only ever loads the site's thumbnail, not the full file.
Item {
    id: thumb

    property string url
    /// Shown blurred until revealed.
    property bool hidden: false
    property bool video: false
    property bool fit: false
    property int radius: Theme.radiusS
    property string fallbackIcon: "image"
    readonly property bool ready: picture.status === Image.Ready
    readonly property bool hat: Birthday.today && ready

    implicitWidth: 100
    implicitHeight: 75

    Rectangle {
        anchors.fill: parent
        radius: thumb.radius
        color: Theme.surface
        visible: !thumb.ready || thumb.fit
        // Breathes while the picture is on its way.
        Rectangle {
            id: pulse
            anchors.fill: parent
            radius: parent.radius
            color: Theme.text
            opacity: 0
            visible: picture.status === Image.Loading
            SequentialAnimation {
                running: pulse.visible && Theme.animated
                loops: Animation.Infinite
                onStopped: pulse.opacity = 0
                NumberAnimation { target: pulse; property: "opacity"; to: 0.1; duration: 550; easing.type: Easing.InOutSine }
                NumberAnimation { target: pulse; property: "opacity"; to: 0; duration: 550; easing.type: Easing.InOutSine }
            }
        }
    }
    IrisIcon {
        anchors.centerIn: parent
        visible: picture.status === Image.Error || thumb.url === ""
        name: thumb.video ? "film" : thumb.fallbackIcon
        size: Math.min(28, parent.height * 0.5)
        color: Theme.textMuted
    }
    Image {
        id: picture

        readonly property int w: Math.round(thumb.width * Screen.devicePixelRatio)
        readonly property int h: Math.round(thumb.height * Screen.devicePixelRatio)

        anchors.fill: parent
        asynchronous: true
        fillMode: thumb.fit ? Image.PreserveAspectFit : Image.PreserveAspectCrop
        source: thumb.url && w > 0 && h > 0
                ? "image://remote/" + w + "x" + h + "," + Math.round(thumb.radius * Screen.devicePixelRatio)
                  + "," + (thumb.fit ? "fit" : "crop") + (thumb.hidden ? ",blur" : "") + "/"
                  + Desktop.encoded(thumb.url)
                : ""
        opacity: status === Image.Ready ? 1 : 0
        scale: status === Image.Ready || !Theme.animated ? 1 : 0.94
        Behavior on opacity { NumberAnimation { duration: Theme.slow } }
        Behavior on scale { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }
    }
    Rectangle {
        visible: thumb.video && !thumb.hidden
        anchors.centerIn: parent
        width: Math.min(34, thumb.height * 0.5)
        height: width
        radius: width / 2
        color: Theme.mediaControl
        IrisIcon {
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: 1
            name: "play"
            size: parent.width * 0.5
            color: Theme.onMedia
        }
    }
    Rectangle {
        visible: thumb.hidden && thumb.height > 40
        anchors.centerIn: parent
        width: 32
        height: 32
        radius: 16
        color: Theme.mediaControl
        IrisIcon { anchors.centerIn: parent; name: "hidden"; size: 17; color: Theme.onMedia }
    }
    Image {
        visible: thumb.hat
        source: visible ? "qrc:/icons/party-hat.svg" : ""
        width: Math.max(24, Math.min(64, thumb.width * 0.4))
        height: width
        sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
        x: -width * 0.28
        y: -height * 0.5
        rotation: -14
        Accessible.name: qsTr("Happy birthday, 4chan!")
    }
}
