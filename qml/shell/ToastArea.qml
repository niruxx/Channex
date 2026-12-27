import QtQuick
import io.github.niruxx.Channex

/// Short notes that pass by, one at a time.
Rectangle {
    id: toast

    property var queue: []
    property var current: null

    objectName: "toast"
    readonly property string text: current?.text ?? ""

    width: Math.min(row.implicitWidth + 28, (parent?.width ?? 400) - 24)
    height: Math.max(42, label.implicitHeight + 20)
    radius: Theme.radiusM
    color: Theme.elevated
    border.color: Theme.border
    visible: opacity > 0
    opacity: current ? 1 : 0
    transform: Translate { y: toast.current ? 0 : 24; Behavior on y { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutBack } } }
    Behavior on opacity { NumberAnimation { duration: Theme.normal } }
    Pop { target: toast; value: toast.current; from: 0.94 }

    Accessible.role: Accessible.AlertMessage
    Accessible.name: text

    function next() {
        current = queue.length ? queue[0] : null
        queue = queue.slice(1)
        if (current)
            timer.restart()
    }

    Connections {
        target: App
        function onToastRequested(text, actionText, action) {
            // Repeating yourself isn't news.
            if (toast.current?.text === text) {
                timer.restart()
                return
            }
            toast.queue = toast.queue.concat([{ text, actionText, action }]).slice(-3)
            if (!toast.current || !toast.current.action)
                toast.next()
        }
    }
    Timer {
        id: timer
        interval: toast.current?.action ? 6000 : 3500
        onTriggered: hover.hovered ? restart() : toast.next()
    }
    HoverHandler { id: hover }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 10
        IrisText {
            id: label
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, toast.parent.width - 60 - (button.visible ? button.width : 0))
            text: toast.text
            wrapMode: Text.Wrap
        }
        IrisButton {
            id: button
            objectName: "toastAction"
            visible: (toast.current?.actionText ?? "") !== ""
            anchors.verticalCenter: parent.verticalCenter
            flat_: true
            implicitHeight: 30
            text: toast.current?.actionText ?? ""
            onClicked: {
                const action = toast.current.action
                toast.next()
                action()
            }
        }
        IrisIconButton {
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: 28
            implicitHeight: 28
            iconName: "close"
            iconSize: 13
            tip: qsTr("Dismiss")
            onClicked: toast.next()
        }
    }
}
