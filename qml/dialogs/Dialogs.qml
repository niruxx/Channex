import QtQuick
import io.github.niruxx.Channex

/// Makes each dialog when it's first asked for.
Item {
    id: dialogs

    Connections {
        target: App
        function onReplyRequested(quoted) { reply.show(d => d.start(quoted)) }
        function onDownloadRequested(files) { download.show(d => d.start(files)) }
        function onDirectoryRequested() { directory.show(d => d.start()) }
        function onAddSiteRequested() { addSite.show(d => d.start()) }
        function onAddTagRequested() { addTag.show(d => d.start()) }
        function onAboutRequested() { about.show(d => d.open()) }
        function onShortcutsRequested() { shortcuts.show(d => d.open()) }
        function onWelcomeRequested() { welcome.show(d => d.start()) }
    }

    component Lazy: Loader {
        active: false
        function show(then) {
            active = true
            then(item)
        }
    }

    Lazy { id: reply; sourceComponent: ReplyDialog {} }
    Lazy { id: download; sourceComponent: DownloadDialog {} }
    Lazy { id: directory; sourceComponent: DirectoryDialog {} }
    Lazy { id: addSite; sourceComponent: AddSiteDialog {} }
    Lazy { id: addTag; sourceComponent: AddTagDialog {} }
    Lazy { id: about; sourceComponent: AboutDialog {} }
    Lazy { id: shortcuts; sourceComponent: ShortcutsDialog {} }
    Lazy { id: welcome; sourceComponent: WelcomeDialog {} }
}
