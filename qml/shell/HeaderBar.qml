import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import io.github.niruxx.Channex

/// The title bar: the app, the current site, the library, the menu and the
/// window's own buttons.
Item {
    id: bar

    required property var window
    readonly property bool tight: width < 620

    implicitHeight: tight ? 50 : 58

    Rectangle {
        anchors.fill: parent
        color: Theme.sidebar
        topLeftRadius: bar.window.cornerRadius
        topRightRadius: bar.window.cornerRadius
    }
    Waves {
        visible: bar.width > 760
        anchors { right: parent.right; top: parent.top; bottom: parent.bottom; topMargin: bar.window.cornerRadius }
        width: Math.min(620, bar.width * 0.42)
    }

    DragHandler {
        target: null
        onActiveChanged: if (active) bar.window.startSystemMove()
    }
    TapHandler {
        onDoubleTapped: bar.window.toggleMaximized()
    }

    RowLayout {
        anchors { fill: parent; leftMargin: 14; rightMargin: 10 }
        spacing: Theme.spaceS

        IrisIconButton {
            visible: !bar.window.roomy
            objectName: "sidebarButton"
            iconName: "menu"
            tip: qsTr("Boards")
            shortcutText: "F9"
            active: bar.window.sidebarOpen
            onClicked: bar.window.toggleSidebar()
        }
        IrisIcon {
            visible: bar.width >= 400
            name: "chat"
            size: bar.tight ? 24 : 30
            color: Theme.accent
            rotation: Theme.animated && logoHover.hovered ? -12 : 0
            Behavior on rotation { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutBack; easing.overshoot: 4 } }
            HoverHandler { id: logoHover }
        }
        Row {
            visible: !bar.tight
            spacing: 6
            Accessible.role: Accessible.Heading
            Accessible.name: "Channex"
            IrisText {
                id: name
                text: "Channex"
                font { pixelSize: Theme.fontTitle + 2; weight: Font.Bold }
            }
            IrisText {
                anchors.baseline: name.baseline
                text: "Iris"
                color: Theme.accent
                font { pixelSize: Theme.fontHeading + 1; italic: true }
            }
        }
        Rectangle {
            visible: !bar.tight
            Layout.leftMargin: Theme.spaceS
            Layout.rightMargin: Theme.spaceS
            implicitWidth: 1
            implicitHeight: 26
            color: Theme.border
        }
        SiteSwitcher {
            Layout.preferredWidth: bar.tight ? 130 : 190
            Layout.minimumWidth: 60
            Layout.fillWidth: bar.tight
            Layout.maximumWidth: 190
            onPicked: if (!bar.window.roomy) bar.window.sidebarOpen = true
        }
        IrisIconButton {
            objectName: "bookmarksButton"
            iconName: App.page === "browse" && App.list === "bookmarks" ? "bookmark-filled" : "bookmark"
            tip: qsTr("Bookmarks")
            shortcutText: "Ctrl+B"
            active: App.page === "browse" && App.list === "bookmarks"
            badge: Backend.unreadCount
            onClicked: App.show("bookmarks")
        }
        IrisIconButton {
            objectName: "downloadsButton"
            iconName: "download"
            tip: qsTr("Downloads")
            shortcutText: "Ctrl+J"
            active: App.page === "downloads"
            badge: Backend.activeDownloads
            onClicked: App.show("downloads")
        }
        Item { Layout.fillWidth: true }

        IrisIconButton {
            id: menuButton
            objectName: "menuButton"
            iconName: "settings"
            tip: qsTr("Main Menu")
            active: menu.visible
            onClicked: menu.visible ? menu.close() : menu.popup(menuButton, menuButton.width - menu.width, menuButton.height + 4)
            IrisMenu {
                id: menu
                IrisMenuItem { objectName: "menuSettings"; text: qsTr("Settings"); iconName: "settings"; shortcutText: "Ctrl+,"; onTriggered: App.show("settings") }
                IrisMenuItem { text: qsTr("Browse AllChans…"); iconName: "globe"; onTriggered: App.directoryRequested() }
                IrisMenuItem { text: qsTr("Add Site…"); iconName: "plus"; onTriggered: App.addSiteRequested() }
                IrisMenuSeparator {}
                IrisMenuItem { text: qsTr("Show Sidebar"); shortcutText: "F9"; checkable: true; checked: bar.window.roomy ? bar.window.sidebarWanted : bar.window.sidebarOpen; onTriggered: bar.window.toggleSidebar() }
                IrisMenuItem { text: qsTr("Show Thread List"); shortcutText: "Shift+F9"; checkable: true; checked: bar.window.listWanted; onTriggered: bar.window.listWanted = !bar.window.listWanted }
                IrisMenuItem { text: qsTr("Full Screen"); iconName: "fullscreen"; shortcutText: "F11"; onTriggered: bar.window.visibility === Window.FullScreen ? bar.window.showNormal() : bar.window.showFullScreen() }
                IrisMenuSeparator {}
                IrisMenuItem { text: qsTr("Keyboard Shortcuts"); iconName: "keyboard"; shortcutText: "Ctrl+?"; onTriggered: App.shortcutsRequested() }
                IrisMenuItem { text: qsTr("About Channex"); iconName: "info"; onTriggered: App.aboutRequested() }
                IrisMenuItem { text: qsTr("Quit"); iconName: "close"; shortcutText: "Ctrl+Q"; onTriggered: bar.window.close() }
            }
        }
        Row {
            visible: bar.window.ownFrame
            spacing: 2
            IrisIconButton {
                visible: !bar.tight
                iconName: "minimize"
                tip: qsTr("Minimize")
                onClicked: bar.window.showMinimized()
            }
            IrisIconButton {
                visible: !bar.tight
                iconName: bar.window.filled ? "restore" : "maximize"
                tip: bar.window.filled ? qsTr("Restore") : qsTr("Maximize")
                onClicked: bar.window.toggleMaximized()
            }
            IrisIconButton {
                iconName: "close"
                tip: qsTr("Close")
                hoverColor: Qt.alpha(Theme.danger, 0.25)
                onClicked: bar.window.close()
            }
        }
    }
}
