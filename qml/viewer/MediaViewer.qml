import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import io.github.niruxx.Channex

/// Files full-window, one at a time, with the rest in a strip below.
FocusScope {
    id: viewer

    required property var window
    property var files: []
    property int index: 0
    property bool shown: false
    readonly property var file: files[index] ?? null
    readonly property bool isImage: file !== null && (file.kind === "image" || file.kind === "gif")
    readonly property bool full: window.visibility === Window.FullScreen
    readonly property MediaLoader loader: loaders.count > 0 ? loaders.objectAt(index % 3) : null
    property bool muted: Backend.settings.muteWebmsByDefault ?? true
    property real volume: 1
    property var back: null

    objectName: "viewer"
    visible: opacity > 0
    opacity: shown ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Theme.fast } }
    Accessible.role: Accessible.Dialog
    Accessible.name: qsTr("Media viewer")

    function open(list, at) {
        if (!shown)
            back = window.activeFocusItem
        files = list
        index = Math.max(0, Math.min(at, list.length - 1))
        muted = Backend.settings.muteWebmsByDefault ?? true
        shown = true
        forceActiveFocus()
    }

    function close() {
        if (full && beforeFull !== Window.FullScreen)
            leaveFull()
        shown = false
        files = []
        back?.forceActiveFocus()
    }

    property int beforeFull: Window.Windowed
    function toggleFull() {
        if (full) {
            leaveFull()
        } else {
            beforeFull = window.visibility
            window.showFullScreen()
        }
    }
    function leaveFull() {
        if (beforeFull === Window.Maximized)
            window.showMaximized()
        else
            window.showNormal()
    }

    function step(by) {
        const next = index + by
        if (next >= 0 && next < files.length)
            index = next
    }

    /// Which way the last step went: the next file comes from that side.
    property int before: 0
    property int heading: 1
    onIndexChanged: {
        heading = index < before ? -1 : 1
        before = index
        image.reset()
        turn.play()
    }
    Entrance { id: turn; target: viewer; automatic: false; duration: Theme.normal * 1.3 }

    Connections { target: App; function onViewerRequested(files, index) { viewer.open(files, index) } }

    // The file shown and its neighbours, so stepping is instant.
    Instantiator {
        id: loaders
        model: 3
        MediaLoader {
            required property int index
            readonly property int at: {
                for (let i = viewer.index - 1; i <= viewer.index + 1; i++) {
                    if (i >= 0 && i % 3 === index)
                        return i
                }
                return -1
            }
            readonly property var file: viewer.shown ? viewer.files[at] ?? null : null
            url: file && (file.kind === "image" || file.kind === "gif") ? file.url : ""
        }
    }

    Keys.onPressed: event => {
        const actions = {
            [Qt.Key_Escape]: () => full ? leaveFull() : close(),
            [Qt.Key_Left]: () => step(-1),
            [Qt.Key_Right]: () => step(1),
            [Qt.Key_Home]: () => index = 0,
            [Qt.Key_End]: () => index = files.length - 1,
            [Qt.Key_Plus]: () => image.glideTo(image.zoom * 1.25),
            [Qt.Key_Equal]: () => image.glideTo(image.zoom * 1.25),
            [Qt.Key_Minus]: () => image.glideTo(image.zoom * 0.8),
            [Qt.Key_0]: () => image.glideTo(1),
            [Qt.Key_Space]: () => { if (video.visible) video.toggle() },
            [Qt.Key_M]: () => muted = !muted,
            [Qt.Key_S]: () => App.saveFiles([file]),
            [Qt.Key_F]: () => toggleFull()
        }
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier) || !actions[event.key])
            return
        actions[event.key]()
        event.accepted = true
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.mediaBackdrop
        radius: viewer.window.cornerRadius
        MouseArea { anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.AllButtons; onWheel: {} }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0
        scale: viewer.shown || !Theme.animated ? 1 : 0.95
        Behavior on scale { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }

        Item {
            Layout.fillWidth: true
            implicitHeight: 52
            DragHandler { target: null; onActiveChanged: if (active) viewer.window.startSystemMove() }
            TapHandler { onDoubleTapped: viewer.window.toggleMaximized() }
            RowLayout {
                anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                spacing: 4
                IrisIconButton { objectName: "viewerClose"; iconName: "back"; tip: qsTr("Back"); shortcutText: "Esc"; ink: Theme.onMedia; onClicked: viewer.close() }
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    spacing: 0
                    IrisText { objectName: "viewerName"; Layout.fillWidth: true; text: viewer.file?.name ?? ""; color: Theme.onMedia; font.weight: Font.DemiBold; elide: Text.ElideMiddle }
                    IrisText {
                        objectName: "viewerInfo"
                        Layout.fillWidth: true
                        text: viewer.file ? qsTr("%1 of %2").arg(viewer.index + 1).arg(viewer.files.length) + " · " + viewer.file.details : ""
                        color: Qt.alpha(Theme.onMedia, 0.7)
                        font.pixelSize: Theme.fontSmall
                    }
                }
                IrisIconButton { visible: viewer.isImage && viewer.width > 480; enabled: image.zoomed; iconName: "zoom-out"; tip: qsTr("Zoom Out"); shortcutText: "−"; ink: Theme.onMedia; onClicked: image.glideTo(image.zoom * 0.8) }
                IrisIconButton { objectName: "zoomIn"; visible: viewer.isImage && viewer.width > 480; iconName: "zoom-in"; tip: qsTr("Zoom In"); shortcutText: "+"; ink: Theme.onMedia; onClicked: image.glideTo(image.zoom * 1.25) }
                IrisIconButton { iconName: "external"; tip: qsTr("Open in Browser"); ink: Theme.onMedia; onClicked: App.openInBrowser(viewer.file.url) }
                IrisIconButton { objectName: "viewerSave"; iconName: "download"; tip: qsTr("Save to Downloads Folder"); shortcutText: "S"; ink: Theme.onMedia; onClicked: App.saveFiles([viewer.file]) }
                IrisIconButton { iconName: viewer.full ? "fullscreen-exit" : "fullscreen"; tip: viewer.full ? qsTr("Leave Full Screen") : qsTr("Full Screen"); shortcutText: "F"; ink: Theme.onMedia; onClicked: viewer.toggleFull() }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            ImageStage {
                id: image
                objectName: "imageStage"
                anchors.fill: parent
                visible: viewer.isImage
                opacity: turn.level
                transform: Translate { x: (1 - turn.level) * 60 * viewer.heading }
                loader: viewer.loader
                thumbUrl: viewer.isImage ? viewer.file.thumb : ""
                expected: viewer.file ? Qt.size(viewer.file.width, viewer.file.height) : Qt.size(0, 0)
                onSwiped: by => viewer.step(by)
            }
            VideoStage {
                id: video
                objectName: "videoStage"
                anchors.fill: parent
                visible: viewer.shown && viewer.file?.kind === "video"
                file: viewer.file
                opacity: turn.level
                transform: Translate { x: (1 - turn.level) * 60 * viewer.heading }
                muted: viewer.muted
                volume: viewer.volume
                onVolumeWanted: (volume, muted) => {
                    if (volume > 0)
                        viewer.volume = volume
                    viewer.muted = muted
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: 14
                visible: viewer.isImage ? viewer.loader?.loading ?? false : video.visible && video.waiting
                IrisLoadingIndicator { anchors.horizontalCenter: parent.horizontalCenter; size: 36; running: parent.visible }
                IrisText {
                    visible: text !== ""
                    width: Math.min(implicitWidth, viewer.width - 60)
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: video.visible ? video.note : ""
                    color: Theme.onMedia
                }
            }
            Column {
                id: trouble
                objectName: "viewerTrouble"
                readonly property string text: viewer.isImage ? (viewer.loader?.error ?? "") || (image.broken ? qsTr("The image is damaged, or in a format this system can't show.") : "")
                                              : video.visible ? video.problem
                                              : viewer.file ? qsTr("%1 files can't be shown here. Open it in your browser or save it.").arg(viewer.file.ext) : ""
                visible: text !== ""
                anchors.centerIn: parent
                width: Math.min(parent.width - 60, 400)
                spacing: 14
                IrisIcon { anchors.horizontalCenter: parent.horizontalCenter; name: "warning"; size: 38; color: Theme.onMedia }
                IrisText { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: trouble.text; color: Theme.onMedia }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 8
                    IrisButton { visible: viewer.isImage || video.visible; text: qsTr("Try Again"); onClicked: viewer.isImage ? viewer.loader.retry() : video.load() }
                    IrisButton { text: qsTr("Open in Browser"); onClicked: App.openInBrowser(viewer.file.url) }
                }
            }

            component Arrow: IrisIconButton {
                anchors { verticalCenter: parent.verticalCenter; margins: 14 }
                implicitWidth: 42
                implicitHeight: 42
                ink: Theme.onMedia
                focusPolicy: Qt.NoFocus
                Rectangle { z: -1; anchors.fill: parent; radius: 21; color: Theme.mediaControl }
            }
            Arrow { objectName: "viewerPrevious"; anchors.left: parent.left; visible: viewer.index > 0; iconName: "chevron-left"; tip: qsTr("Previous"); shortcutText: "←"; onClicked: viewer.step(-1) }
            Arrow { objectName: "viewerNext"; anchors.right: parent.right; visible: viewer.index < viewer.files.length - 1; iconName: "chevron-right"; tip: qsTr("Next"); shortcutText: "→"; onClicked: viewer.step(1) }
        }

        ListView {
            id: strip
            objectName: "filmstrip"
            visible: viewer.files.length > 1 && viewer.height > 380
            Layout.fillWidth: true
            Layout.margins: 8
            Layout.preferredHeight: 62
            orientation: ListView.Horizontal
            spacing: 6
            clip: true
            model: viewer.files
            currentIndex: viewer.index
            highlightMoveDuration: Theme.normal
            highlightRangeMode: ListView.ApplyRange
            preferredHighlightBegin: width / 2 - 40
            preferredHighlightEnd: width / 2 + 40
            boundsBehavior: Flickable.StopAtBounds
            header: Item { width: Math.max(0, (strip.width - strip.count * 84) / 2) }
            WheelHandler { onWheel: event => { strip.contentX = Math.max(strip.originX, Math.min(strip.originX + strip.contentWidth - strip.width, strip.contentX - event.angleDelta.y)) } }
            delegate: Item {
                id: frame
                required property int index
                required property var modelData
                objectName: "strip-" + index
                width: 78
                height: ListView.view.height
                Accessible.role: Accessible.Button
                Accessible.name: modelData.name
                Accessible.onPressAction: viewer.index = index
                IrisMediaThumbnail {
                    anchors { fill: parent; margins: 2 }
                    url: frame.modelData.thumb
                    video: frame.modelData.kind === "video"
                    opacity: frame.index === viewer.index || over.hovered ? 1 : 0.55
                    scale: !Theme.animated ? 1 : frame.index === viewer.index ? 1 : over.hovered ? 0.98 : 0.92
                    Behavior on opacity { NumberAnimation { duration: Theme.normal } }
                    Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
                }
                Rectangle { anchors.fill: parent; radius: Theme.radiusS + 1; color: "transparent"; border { width: frame.index === viewer.index ? 2 : 0; color: Theme.dark ? Theme.accent : Theme.onMedia } }
                HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: viewer.index = frame.index }
            }
        }
    }
}
