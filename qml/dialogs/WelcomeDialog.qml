import QtQuick
import QtQuick.Layouts
import io.github.niruxx.Channex

/// The first-run tour.
IrisDialog {
    id: dialog

    property int page: 0
    readonly property var pages: [
        { icon: "", title: qsTr("Welcome to Channex"), text: qsTr("Browse imageboards in a native app. Pick a site and a board in the sidebar; threads open beside the list.") },
        { icon: "palette", title: qsTr("Make It Yours"), text: qsTr("Choose a theme and an accent color. There are classic imageboard themes in Settings too.") },
        { icon: "hidden", title: qsTr("Sensitive Content"), text: qsTr("Choose how sensitive content is handled. You can change this any time in Settings.") },
        { icon: "check", title: qsTr("You're All Set"), text: qsTr("Bookmark threads to track new replies. A few handy shortcuts:") }
    ]

    title: qsTr("Welcome")
    preferredWidth: 480
    onClosed: Backend.setSetting("hasCompletedOnboarding", true)

    function start() {
        page = 0
        open()
    }

    onPageChanged: turn.play()
    ColumnLayout {
        id: sheet
        opacity: turn.level
        transform: Translate { x: (1 - turn.level) * 28 }
        Entrance { id: turn; target: sheet; automatic: false }
        Layout.fillWidth: true
        Layout.minimumHeight: 270
        spacing: Theme.spaceM
        Image {
            visible: dialog.page === 0
            Layout.alignment: Qt.AlignHCenter
            source: "qrc:/icons/app.svg"
            sourceSize: Qt.size(192, 192)
            Layout.preferredWidth: 96
            Layout.preferredHeight: 96
        }
        IrisIcon { visible: dialog.page > 0; Layout.alignment: Qt.AlignHCenter; name: dialog.pages[dialog.page].icon; size: 44; color: Theme.accent }
        IrisText {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: dialog.pages[dialog.page].title
            font { pixelSize: Theme.fontDisplay; weight: Font.Bold }
        }
        IrisText {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: dialog.pages[dialog.page].text
            color: Theme.textSecondary
        }
        ThemePicker { visible: dialog.page === 1; Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: Math.min(356, dialog.width - 40) }
        AccentPicker { visible: dialog.page === 1; Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: Math.min(388, dialog.width - 40) }
        SwitchRow { visible: dialog.page === 2; setting: "blurNsfw"; label: qsTr("Blur NSFW Images and Spoilers"); note: qsTr("Click a thumbnail to reveal it") }
        SwitchRow { visible: dialog.page === 2; setting: "hideNsfwSites"; label: qsTr("Hide NSFW Sites"); note: qsTr("Keep them out of the site switcher") }
        IrisText {
            visible: dialog.page === 3
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: qsTr("Ctrl+F search · F5 refresh · Ctrl+D bookmark · F9 sidebar")
        }
    }
    Row {
        Layout.alignment: Qt.AlignHCenter
        spacing: 7
        Repeater {
            model: dialog.pages.length
            Rectangle {
                required property int index
                width: index === dialog.page ? 20 : 7
                height: 7
                radius: 3.5
                color: index === dialog.page ? Theme.accent : Theme.border
                Behavior on width { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: Theme.slow } }
            }
        }
    }

    actions: [
        IrisButton { objectName: "welcomeSkip"; visible: dialog.page < dialog.pages.length - 1; flat_: true; text: qsTr("Skip"); onClicked: dialog.close() },
        Item { Layout.fillWidth: true },
        IrisButton { visible: dialog.page > 0; text: qsTr("Back"); onClicked: dialog.page-- },
        IrisButton {
            objectName: "welcomeNext"
            primary: true
            text: dialog.page < dialog.pages.length - 1 ? qsTr("Next") : qsTr("Start Browsing")
            onClicked: dialog.page < dialog.pages.length - 1 ? dialog.page++ : dialog.close()
        }
    ]
}
