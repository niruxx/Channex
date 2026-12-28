import QtQuick
import QtQuick.Layouts
import io.github.niruxx.Channex

/// Replying: through the site's API where there is one (LynxChan),
/// otherwise by handing the text over to the site's own page.
IrisDialog {
    id: dialog

    property string site
    property string board
    property string thread
    property bool direct: false
    property string problem
    readonly property string key: App.threadKey(site, board, thread)

    title: qsTr("Reply")
    subtitle: qsTr("Thread #%1 on /%2/").arg(thread).arg(board)
    preferredWidth: 540

    function start(quoted) {
        const feed = App.feed
        if (thread !== feed.thread || board !== feed.board || site !== feed.site) {
            site = feed.site
            board = feed.board
            thread = feed.thread
            answer.clear()
        }
        direct = App.siteInfo(site)?.takesReplies ?? false
        problem = ""
        let draft = App.drafts[key] ?? ""
        if (quoted)
            draft += (draft && !draft.endsWith("\n") ? "\n" : "") + ">>" + quoted + "\n"
        comment.text = draft
        open()
        comment.area.forceActiveFocus()
        comment.area.cursorPosition = comment.text.length
        if (direct && !poster.captcha)
            newCaptcha()
    }

    function newCaptcha() {
        answer.clear()
        poster.loadCaptcha(site, board)
    }

    function send() {
        if (!sendButton.enabled)
            return
        problem = ""
        poster.post({ site, board, thread, message: comment.text, name: name.text, options: options.text, captcha: answer.text })
    }

    function handOver() {
        const text = comment.text.trim()
        if (text)
            Desktop.copy(comment.text)
        App.drafts[key] = ""
        comment.text = ""
        close()
        App.openInBrowser(App.feed.webUrl)
        App.toast(text ? qsTr("Reply copied – paste it on the site, then refresh here") : qsTr("Opened the thread in your browser"))
    }

    ReplyPoster {
        id: poster
        onPosted: post => {
            App.drafts[dialog.key] = ""
            comment.text = ""
            dialog.close()
            App.toast(qsTr("Reply posted"))
            answer.clear()
            captcha = ""
            if (App.feed.thread === dialog.thread && App.feed.board === dialog.board) {
                dialog.expected = post
                App.feed.refresh()
            }
        }
        onFailed: reason => {
            dialog.problem = reason
            // Each captcha works once.
            dialog.newCaptcha()
        }
    }
    property string expected
    Connections {
        target: App.feed
        function onLoaded() {
            if (dialog.expected && App.feed.model.indexOf(dialog.expected) >= 0)
                App.jumpRequested(dialog.expected)
            dialog.expected = ""
        }
    }

    IrisText {
        visible: !dialog.direct
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        color: Theme.textSecondary
        text: qsTr("This site checks replies with its own captcha, which only works on its page. Write your reply here; it's copied when the thread opens in your browser, ready to paste.")
    }
    RowLayout {
        visible: dialog.direct
        Layout.fillWidth: true
        spacing: Theme.spaceS
        IrisTextField { id: name; objectName: "replyName"; Layout.fillWidth: true; placeholderText: qsTr("Name") }
        IrisTextField { id: options; Layout.fillWidth: true; placeholderText: qsTr("Options, such as sage") }
    }
    IrisTextArea {
        id: comment
        objectName: "replyText"
        label: qsTr("Comment")
        placeholderText: qsTr("Comment")
        Layout.fillWidth: true
        // `opened` would miss what's typed while the dialog still eases in.
        onTextChanged: if (dialog.visible) App.drafts[dialog.key] = text
        Keys.onPressed: event => {
            if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && event.modifiers & Qt.ControlModifier) {
                dialog.direct ? dialog.send() : dialog.handOver()
                event.accepted = true
            }
        }
    }
    RowLayout {
        visible: dialog.direct
        Layout.fillWidth: true
        spacing: Theme.spaceS
        Rectangle {
            Layout.preferredWidth: 200
            Layout.preferredHeight: 72
            radius: Theme.radiusM
            color: Theme.surface
            border.color: Theme.border
            Image {
                objectName: "captchaImage"
                anchors { fill: parent; margins: 4 }
                source: poster.captcha
                cache: false
                fillMode: Image.PreserveAspectFit
                Accessible.name: qsTr("Captcha")
            }
            IrisLoadingIndicator { anchors.centerIn: parent; size: 20; running: poster.captchaLoading }
            IrisText {
                anchors.centerIn: parent
                visible: !poster.captcha && !poster.captchaLoading
                text: qsTr("Couldn't load the captcha")
                color: Theme.textMuted
                font.pixelSize: Theme.fontSmall
            }
        }
        IrisIconButton { iconName: "refresh"; tip: qsTr("New Captcha"); onClicked: dialog.newCaptcha() }
        IrisTextField {
            id: answer
            objectName: "captchaAnswer"
            Layout.fillWidth: true
            placeholderText: qsTr("Captcha answer")
            onAccepted: dialog.send()
        }
    }
    IrisText {
        objectName: "replyProblem"
        visible: text !== ""
        Layout.fillWidth: true
        text: dialog.problem
        color: Theme.danger
        wrapMode: Text.Wrap
        Accessible.role: Accessible.AlertMessage
        Accessible.name: text
    }

    actions: [
        IrisButton {
            visible: dialog.site === "4chan"
            flat_: true
            iconName: "external"
            text: qsTr("Sign In with 4chan Pass")
            onClicked: App.openInBrowser("https://sys.4chan.org/auth")
        },
        Item { Layout.fillWidth: true },
        IrisButton { text: qsTr("Cancel"); onClicked: dialog.close() },
        IrisButton {
            objectName: "replyContinue"
            visible: !dialog.direct
            primary: true
            text: qsTr("Continue on Site")
            onClicked: dialog.handOver()
        },
        IrisButton {
            id: sendButton
            objectName: "replySend"
            visible: dialog.direct
            primary: true
            enabled: !poster.posting && comment.text.trim() !== "" && answer.text.trim() !== ""
            text: poster.posting ? qsTr("Posting…") : qsTr("Post")
            onClicked: dialog.send()
        }
    ]
}
