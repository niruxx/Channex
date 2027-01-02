import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtWebEngine
import io.github.niruxx.Channex

Window {
    id: browser
    required property string address
    objectName: "boardWindow"
    width: Math.min(1150, Screen.desktopAvailableWidth)
    height: Math.min(810, Screen.desktopAvailableHeight)
    minimumWidth: 360
    minimumHeight: 260
    visible: true
    title: web.title + " – Channex"
    color: Theme.background
    onClosing: Qt.callLater(() => browser.destroy())

    ColumnLayout {
        anchors.fill: parent
        spacing: 0
        RowLayout {
            Layout.fillWidth: true
            Layout.margins: Theme.spaceS
            IrisIconButton { iconName: "back"; enabled: web.canGoBack; tip: qsTr("Back"); onClicked: web.goBack() }
            IrisIconButton { iconName: "chevron-right"; enabled: web.canGoForward; tip: qsTr("Forward"); onClicked: web.goForward() }
            IrisIconButton { iconName: "refresh"; tip: qsTr("Reload"); onClicked: web.reload() }
            IrisText { Layout.fillWidth: true; text: web.url.toString(); color: Theme.textSecondary }
            IrisIconButton { iconName: "external"; tip: qsTr("Open in browser"); onClicked: App.openInBrowser(web.url.toString()) }
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 2
            color: Theme.border
            Rectangle { height: 2; width: parent.width * web.loadProgress / 100; visible: web.loading; color: Theme.accent }
        }
        WebEngineView {
            id: web
            Layout.fillHeight: true
            Layout.fillWidth: true
            profile: WebEngineProfile { offTheRecord: true }
            settings.javascriptCanOpenWindows: false
            settings.localContentCanAccessFileUrls: false
            settings.localContentCanAccessRemoteUrls: false
            onNavigationRequested: request => {
                if (!/^https?:\/\//i.test(request.url.toString())) request.reject()
            }
            url: browser.address
        }
    }
}
