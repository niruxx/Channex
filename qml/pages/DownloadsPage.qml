import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import io.github.niruxx.Channex

Rectangle {
    id: page

    color: Theme.background

    ColumnLayout {
        anchors.fill: parent
        spacing: 0
        RowLayout {
            Layout.fillWidth: true
            Layout.margins: Theme.spaceM
            spacing: Theme.spaceS
            IrisIconButton {
                objectName: "pageBack"
                iconName: "back"
                tip: qsTr("Back")
                shortcutText: "Alt+Left"
                outlined: true
                onClicked: App.canGoBack ? App.goBack() : App.page = "browse"
            }
            IrisText {
                Layout.fillWidth: true
                text: qsTr("Downloads")
                font { pixelSize: Theme.fontTitle; weight: Font.DemiBold }
                Accessible.role: Accessible.Heading
                Accessible.name: text
            }
            IrisButton {
                objectName: "openDownloads"
                flat_: true
                iconName: "folder"
                text: page.width > 560 ? qsTr("Open Folder") : ""
                tip: Backend.downloadDir
                Accessible.name: qsTr("Open Folder")
                onClicked: App.openFolder(Backend.downloadDir)
            }
            IrisButton {
                objectName: "clearHistory"
                visible: App.downloads.anyFinished
                text: qsTr("Clear History")
                tip: qsTr("Remove finished downloads from this list. Files are kept.")
                onClicked: App.downloads.clearFinished()
            }
        }
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.border }

        ListView {
            id: jobs
            objectName: "jobList"
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: App.downloads.model
            boundsBehavior: Flickable.StopAtBounds
            topMargin: 6
            bottomMargin: 20
            onVisibleChanged: if (visible) arrival.play()
            Arrival { id: arrival; view: jobs }
            displaced: Transition { NumberAnimation { property: "y"; duration: Theme.slow; easing.type: Easing.OutCubic } }
            T.ScrollBar.vertical: IrisScrollBar {}
            Accessible.role: Accessible.List
            Accessible.name: qsTr("Downloads")

            delegate: Item {
                id: job
                required property var model
                property bool expanded: false
                readonly property bool active: model.state === "active"
                readonly property color tone: ({ active: Theme.accent, failed: Theme.danger, cancelled: Theme.textMuted, done: Theme.success })[model.state]

                objectName: "job-" + model.key
                width: ListView.view.width
                height: card.implicitHeight + 24
                opacity: arrival.levelOf(job)
                clip: opening.running
                Behavior on height { enabled: opening.running; NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
                // Only for opening and closing the file list.
                Timer { id: opening; interval: Theme.normal + 60 }
                Accessible.role: Accessible.ListItem
                Accessible.name: model.label + ", " + model.summary

                ColumnLayout {
                    id: card
                    y: 12
                    x: Math.max(Theme.spaceL, (parent.width - width) / 2)
                    width: Math.min(820, parent.width - Theme.spaceL * 2)
                    spacing: 8
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theme.spaceM
                        IrisIcon {
                            name: ({ active: "download", failed: "warning", cancelled: "close", done: "check" })[job.model.state]
                            color: job.tone
                            size: 22
                        }
                        ColumnLayout {
                            spacing: 2
                            IrisText { Layout.fillWidth: true; text: job.model.label; font.weight: Font.DemiBold }
                            IrisText { objectName: "jobSummary"; Layout.fillWidth: true; text: job.model.summary; color: Theme.textSecondary; font.pixelSize: Theme.fontSmall }
                            IrisText { Layout.fillWidth: true; text: job.model.folder; elide: Text.ElideMiddle; color: Theme.textMuted; font.pixelSize: Theme.fontSmall }
                        }
                        IrisButton {
                            objectName: "jobRetry"
                            visible: job.model.state === "failed" || job.model.state === "cancelled"
                            text: qsTr("Retry")
                            iconName: "refresh"
                            tip: qsTr("Download the files that are missing")
                            onClicked: App.downloads.retry(job.model.key)
                        }
                        IrisButton {
                            objectName: "jobCancel"
                            visible: job.active
                            text: qsTr("Cancel")
                            onClicked: App.downloads.cancel(job.model.key)
                        }
                        IrisIconButton { iconName: "folder"; tip: qsTr("Open Folder"); onClicked: App.openFolder(job.model.folder) }
                        IrisIconButton {
                            objectName: "jobRemove"
                            visible: !job.active
                            iconName: "close"
                            iconSize: 16
                            tip: qsTr("Remove from List (files are kept)")
                            onClicked: App.downloads.remove(job.model.key)
                        }
                    }
                    Rectangle {
                        visible: job.active
                        Layout.fillWidth: true
                        implicitHeight: 5
                        radius: 2.5
                        color: Theme.surface
                        Accessible.role: Accessible.ProgressBar
                        Accessible.name: qsTr("%1%").arg(Math.round(job.model.progress * 100))
                        Rectangle {
                            width: parent.width * job.model.progress
                            height: parent.height
                            radius: parent.radius
                            color: Theme.accent
                            Behavior on width { NumberAnimation { duration: Theme.normal } }
                            SequentialAnimation on opacity {
                                running: job.active && jobs.visible && Theme.animated
                                loops: Animation.Infinite
                                NumberAnimation { to: 0.6; duration: 700; easing.type: Easing.InOutSine }
                                NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
                            }
                        }
                    }
                    IrisButton {
                        objectName: "jobFiles"
                        flat_: true
                        Layout.leftMargin: 20
                        implicitHeight: 28
                        iconName: job.expanded ? "chevron-up" : "chevron-down"
                        text: job.model.total === 1 ? qsTr("1 File") : qsTr("%1 Files").arg(job.model.total)
                        onClicked: {
                            if (Theme.animated)
                                opening.restart()
                            job.expanded = !job.expanded
                        }
                    }
                    ListView {
                        visible: job.expanded
                        Layout.fillWidth: true
                        Layout.leftMargin: 34
                        implicitHeight: Math.min(contentHeight, 320)
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        T.ScrollBar.vertical: IrisScrollBar {}
                        model: job.expanded ? job.model.files : null
                        delegate: RowLayout {
                            id: file
                            required property var modelData
                            width: ListView.view.width - 12
                            height: 27
                            spacing: 8
                            IrisIcon {
                                name: ({ pending: "download", done: "check", failed: "warning", cancelled: "close" })[file.modelData.state]
                                color: ({ pending: Theme.textMuted, done: Theme.success, failed: Theme.danger, cancelled: Theme.textMuted })[file.modelData.state]
                                size: 14
                            }
                            IrisText { Layout.fillWidth: true; text: file.modelData.name; elide: Text.ElideMiddle; font.pixelSize: Theme.fontSmall }
                            IrisText { Layout.maximumWidth: parent.width * 0.5; text: file.modelData.text; color: Theme.textMuted; font.pixelSize: Theme.fontSmall }
                        }
                        footer: IrisText {
                            visible: job.model.more > 0
                            height: visible ? 26 : 0
                            text: qsTr("…and %1 more").arg(job.model.more)
                            color: Theme.textMuted
                            font.pixelSize: Theme.fontSmall
                        }
                    }
                }
                Rectangle { anchors.bottom: parent.bottom; x: card.x; width: card.width; height: 1; color: Qt.alpha(Theme.border, 0.6) }
            }
            IrisEmptyState {
                objectName: "downloadsEmpty"
                anchors.fill: parent
                visible: jobs.count === 0
                iconName: "download"
                title: qsTr("No Downloads")
                message: qsTr("Use Download Files in a thread to save its images and videos. Clearing this list never deletes files.")
            }
        }
    }
}
