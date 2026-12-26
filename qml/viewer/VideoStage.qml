import QtQuick
import QtMultimedia
import io.github.niruxx.Channex

/// One video, streamed through the app's own HTTP client.
Item {
    id: stage

    property var file
    property bool playing: visible
    property bool muted: true
    property real volume: 1
    property string problem
    property bool started: false
    property bool slow: false
    readonly property bool waiting: !started && !problem
    readonly property alias player: player
    readonly property string note: stream.note || (slow && waiting ? qsTr("This is taking a while. The site may be slow.") : "")

    signal volumeWanted(real volume, bool muted)

    function load() {
        problem = ""
        started = false
        slow = false
        if (visible && file && file.kind === "video") {
            stream.start(file.url, file.size)
            patience.restart()
        } else {
            stream.stop()
            patience.stop()
        }
    }

    function toggle() {
        if (player.playbackState === MediaPlayer.PlayingState)
            player.pause()
        else
            player.play()
    }

    function clock(ms) {
        const s = Math.floor(ms / 1000)
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0")
    }

    onFileChanged: load()
    onVisibleChanged: load()

    Timer { id: patience; interval: 15000; onTriggered: stage.slow = true }
    VideoStream {
        id: stream
        player: player
        onReady: player.play()
        onFailed: reason => stage.problem = Backend.playbackError(reason, stage.started)
    }
    MediaPlayer {
        id: player
        videoOutput: output
        audioOutput: AudioOutput { muted: stage.muted; volume: stage.volume }
        loops: MediaPlayer.Infinite
        onPositionChanged: if (position > 0) stage.started = true
        onErrorOccurred: (error, message) => {
            const reason = stream.failure() || message
            stream.stop()
            stage.problem = Backend.playbackError(reason, stage.started)
        }
    }
    IrisMediaThumbnail {
        anchors.fill: parent
        visible: !stage.started && !stage.problem
        opacity: 0.6
        fit: true
        radius: 0
        url: stage.file?.thumb ?? ""
    }
    VideoOutput {
        id: output
        objectName: "videoOutput"
        anchors.fill: parent
        visible: !stage.problem
        TapHandler { onTapped: stage.toggle() }
    }

    Rectangle {
        id: controls
        visible: !stage.problem
        anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: 10 }
        width: Math.min(parent.width - 20, 620)
        height: 44
        radius: Theme.radiusM
        color: Theme.mediaControl
        opacity: hover.hovered || bar.pressed || player.playbackState !== MediaPlayer.PlayingState ? 1 : 0.55
        Behavior on opacity { NumberAnimation { duration: Theme.normal } }
        HoverHandler { id: hover }
        Row {
            anchors { fill: parent; leftMargin: 6; rightMargin: 8 }
            spacing: 6
            IrisIconButton {
                objectName: "videoPlay"
                anchors.verticalCenter: parent.verticalCenter
                iconName: player.playbackState === MediaPlayer.PlayingState ? "pause" : "play"
                tip: player.playbackState === MediaPlayer.PlayingState ? qsTr("Pause") : qsTr("Play")
                shortcutText: "Space"
                ink: Theme.onMedia
                onClicked: stage.toggle()
            }
            IrisSlider {
                id: bar
                objectName: "videoSeek"
                anchors.verticalCenter: parent.verticalCenter
                width: controls.width - 300 > 60 ? controls.width - 268 : controls.width - 180
                to: Math.max(1, player.duration)
                value: player.position
                label: qsTr("Position")
                onMoved: player.position = value
            }
            IrisText {
                objectName: "videoTime"
                anchors.verticalCenter: parent.verticalCenter
                width: 82
                horizontalAlignment: Text.AlignHCenter
                text: stage.clock(player.position) + " / " + stage.clock(player.duration)
                color: Theme.onMedia
                font.pixelSize: Theme.fontSmall
            }
            IrisIconButton {
                objectName: "videoMute"
                anchors.verticalCenter: parent.verticalCenter
                iconName: stage.muted || stage.volume === 0 ? "mute" : "volume"
                tip: stage.muted ? qsTr("Unmute") : qsTr("Mute")
                shortcutText: "M"
                ink: Theme.onMedia
                onClicked: stage.volumeWanted(stage.volume, !stage.muted)
            }
            IrisSlider {
                visible: controls.width > 360
                anchors.verticalCenter: parent.verticalCenter
                width: 76
                to: 1
                value: stage.muted ? 0 : stage.volume
                label: qsTr("Volume")
                onMoved: stage.volumeWanted(value, value === 0)
            }
        }
    }
}
