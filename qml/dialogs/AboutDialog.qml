import QtQuick
import QtQuick.Layouts
import io.github.niruxx.Channex

IrisDialog {
    id: dialog

    title: qsTr("About Channex")
    preferredWidth: 420

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 6
        Image { Layout.alignment: Qt.AlignHCenter; source: "qrc:/icons/app.svg"; sourceSize: Qt.size(192, 192); Layout.preferredWidth: 96; Layout.preferredHeight: 96 }
        IrisText { Layout.alignment: Qt.AlignHCenter; text: "Channex"; font { pixelSize: Theme.fontDisplay; weight: Font.Bold } }
        IrisText { Layout.alignment: Qt.AlignHCenter; text: qsTr("Version %1").arg(Qt.application.version); color: Theme.textSecondary }
        IrisText { Layout.alignment: Qt.AlignHCenter; text: qsTr("A native imageboard browser.") }
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            IrisButton { flat_: true; iconName: "globe"; text: qsTr("Website"); onClicked: App.openInBrowser("https://github.com/niruxx/Channex") }
            IrisButton { flat_: true; iconName: "flag"; text: qsTr("Report an Issue"); onClicked: App.openInBrowser("https://github.com/niruxx/Channex/issues") }
        }
        IrisText { Layout.topMargin: 8; text: qsTr("AI Usage"); font.weight: Font.DemiBold }
        IrisText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: Theme.textSecondary
            text: qsTr("Parts of this project (code, documentation, and/or assets) were written or assisted by AI tools.")
        }
    }
}
