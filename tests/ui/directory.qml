import QtQuick
import io.github.niruxx.Channex

QtObject {
    property var app
    property var dev
    property int step: 0
    property var browser
    property Timer drive: Timer {
        running: true
        repeat: true
        interval: 650
        onTriggered: {
            if (step === 0) App.directoryRequested()
            if (step === 1) {
                dev.grab(dev.env("SHOTS") + "/directory.png")
                dev.find("directorySearch").text = "zzzchan"
            }
            if (step === 2) {
                if (dev.find("directorySites").count !== 1) return dev.finish(1)
                dev.click(dev.find("directoryNative-zzzchan"))
            }
            if (step === 3) {
                if (App.site?.name !== "zzzchan" || App.boards.total < 1) return dev.finish(1)
                if (!app.webAvailable) {
                    dev.log("PASSED  AllChans directory (browser fallback build)")
                    return dev.finish(0)
                }
                const component = Qt.createComponent("qrc:/web/BoardWindow.qml")
                browser = component.createObject(app, {address:"http://127.0.0.1:" + dev.env("PORT") + "/boards.json"})
                if (!browser) { dev.log(component.errorString()); return dev.finish(1) }
            }
            if (step >= 5 && browser.title.includes("127.0.0.1")) {
                dev.log("PASSED  AllChans directory and local web view")
                browser.close()
                return dev.finish(0)
            }
            if (step > 16) return dev.finish(1)
            step++
        }
    }
}
