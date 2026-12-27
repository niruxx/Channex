pragma Singleton

import QtQuick
import io.github.niruxx.Channex

/// Every color, size and duration the interface uses. Nothing else in the
/// app names a color or a font size.
QtObject {
    id: theme

    readonly property string id: Backend.settings.theme ?? "dark"
    readonly property bool system: palettes[id] === undefined
    readonly property bool dark: system ? Qt.styleHints.colorScheme === Qt.ColorScheme.Dark : palette_.dark
    /// One of the imageboards' own color schemes, which keep their accent.
    readonly property bool classic: palette_.classic === true
    readonly property var palette_: system ? desktopPalette : palettes[id]

    // Surfaces, from the back forwards.
    readonly property color background: palette_.background
    readonly property color sidebar: palette_.sidebar
    readonly property color surface: palette_.surface
    readonly property color elevated: palette_.elevated
    readonly property color border: palette_.border

    readonly property color accent: classic || !chosenAccent ? palette_.accent : readable(chosenAccent)
    readonly property color accentAlt: classic || chosenAccent ? mix(accent, text, 0.12) : palette_.accentAlt
    readonly property color accentText: luminance(accent) > 0.36 ? "#1b1426" : "#ffffff"
    readonly property color selected: chosenAccent && !classic ? mix(background, accent, dark ? 0.32 : 0.22) : palette_.selected
    readonly property color link: accent
    readonly property color focus: accent

    readonly property color text: palette_.text
    readonly property color textSecondary: palette_.textSecondary
    readonly property color textMuted: palette_.textMuted

    readonly property color hover: Qt.alpha(text, 0.06)
    readonly property color pressed: Qt.alpha(text, 0.11)
    readonly property color quote: dark ? "#a9c77e" : "#5b7517"
    readonly property color danger: dark ? "#f08a9b" : "#b3263e"
    readonly property color success: dark ? "#8fd1a8" : "#23784a"
    readonly property color warning: dark ? "#e7bd74" : "#8a5a00"
    /// Behind dialogs, and behind media.
    readonly property color scrim: Qt.rgba(0.03, 0.02, 0.05, dark ? 0.62 : 0.42)
    readonly property color mediaBackdrop: "#0d0b12"
    readonly property color onMedia: "#f1edf5"
    readonly property color mediaControl: "#b3201b29"

    // Type, in logical pixels, following the desktop's font size.
    readonly property real textScale: Math.max(0.8, Math.min(2, Application.font.pointSize > 0 ? Application.font.pointSize / 10 : 1))
    readonly property int fontTiny: Math.round(11 * textScale)
    readonly property int fontSmall: Math.round(12 * textScale)
    readonly property int fontBody: Math.round(13.5 * textScale)
    readonly property int fontHeading: Math.round(15 * textScale)
    readonly property int fontTitle: Math.round(18 * textScale)
    readonly property int fontDisplay: Math.round(24 * textScale)
    readonly property string monospace: "monospace"

    readonly property int spaceXs: 4
    readonly property int spaceS: 8
    readonly property int spaceM: 12
    readonly property int spaceL: 16
    readonly property int spaceXl: 24

    readonly property int radiusS: 5
    readonly property int radiusM: 8
    readonly property int radiusL: 12

    readonly property int controlHeight: Math.round(34 * Math.max(1, textScale))
    readonly property int rowHeight: Math.round(34 * Math.max(1, textScale))

    readonly property bool animated: !Desktop.reduceMotion
    readonly property int fast: animated ? 90 : 0
    readonly property int normal: animated ? 170 : 0
    readonly property int slow: animated ? 280 : 0

    /// The accent picked in settings, or an empty string for the default.
    readonly property string chosenAccent: {
        const chosen = Backend.settings.accentColor ?? ""
        const named = accents.find(a => a.id === chosen)
        return named ? named.color : chosen
    }

    readonly property var accents: [
        { id: "blue", name: qsTr("Blue"), color: "#3584e4" },
        { id: "teal", name: qsTr("Teal"), color: "#2190a4" },
        { id: "green", name: qsTr("Green"), color: "#3a944a" },
        { id: "yellow", name: qsTr("Yellow"), color: "#c88800" },
        { id: "orange", name: qsTr("Orange"), color: "#ed5b00" },
        { id: "red", name: qsTr("Red"), color: "#e62d42" },
        { id: "pink", name: qsTr("Pink"), color: "#d56199" },
        { id: "purple", name: qsTr("Purple"), color: "#9141ac" },
        { id: "slate", name: qsTr("Slate"), color: "#6f8396" }
    ]

    /// Themes as settings lists them.
    readonly property var modes: [
        { id: "dark", name: qsTr("Iris Dark") },
        { id: "light", name: qsTr("Iris Light") },
        { id: "system", name: qsTr("System") }
    ]
    readonly property var classics: [
        { id: "yotsuba", name: "Yotsuba" },
        { id: "yotsubab", name: "Yotsuba B" },
        { id: "futaba", name: "Futaba" },
        { id: "photon", name: "Photon" },
        { id: "burichan", name: "Burichan" }
    ]

    readonly property var palettes: ({
        dark: {
            dark: true,
            background: "#15121d", sidebar: "#211b2b", surface: "#282233", elevated: "#322a40",
            border: "#41384b", selected: "#514064", accent: "#bf96f4", accentAlt: "#a29af4",
            text: "#f1edf5", textSecondary: "#b5adbf", textMuted: "#8f869c"
        },
        light: {
            dark: false,
            background: "#fbf9fd", sidebar: "#f0ebf6", surface: "#eae4f1", elevated: "#ffffff",
            border: "#d5cbe0", selected: "#dccdf0", accent: "#7a45bd", accentAlt: "#5c51bf",
            text: "#241c30", textSecondary: "#5a5068", textMuted: "#6f647e"
        },
        yotsuba: skin("#ffffee", "#f0e0d6", "#e9d3c7", "#fffff2", "#34345c"),
        yotsubab: skin("#eef2ff", "#d6daf0", "#c7cce6", "#f4f7ff", "#34345c"),
        futaba: skin("#ffeef2", "#f5d9df", "#eec6cf", "#fff5f7", "#a8375f"),
        photon: skin("#ffffff", "#f4f6f8", "#e9edf1", "#ffffff", "#1f6fb5"),
        burichan: skin("#eef2ff", "#d6daf0", "#c3c9e3", "#f5f7fc", "#3355aa")
    })

    function skin(canvas, post, deep, raised, accent) {
        return {
            dark: false, classic: true,
            background: canvas, sidebar: post, surface: post, elevated: raised,
            border: mix(deep, "#000000", 0.1), selected: deep, accent: accent, accentAlt: accent,
            text: "#1a1a1a", textSecondary: "#4a4650", textMuted: "#5f5a66"
        }
    }

    readonly property SystemPalette desktop: SystemPalette {}
    readonly property var desktopPalette: ({
        dark: dark,
        background: desktop.base,
        sidebar: desktop.window,
        surface: mix(desktop.window, desktop.windowText, 0.05),
        elevated: dark ? mix(desktop.window, desktop.windowText, 0.09) : desktop.base,
        border: mix(desktop.window, desktop.windowText, 0.18),
        selected: mix(desktop.base, desktop.accent, dark ? 0.32 : 0.22),
        accent: readable(desktop.accent),
        accentAlt: readable(desktop.accent),
        text: desktop.windowText,
        textSecondary: mix(desktop.windowText, desktop.window, 0.25),
        textMuted: mix(desktop.windowText, desktop.window, 0.38)
    })

    function mix(from, to, amount) {
        const a = Qt.color(from), b = Qt.color(to)
        return Qt.rgba(a.r + (b.r - a.r) * amount, a.g + (b.g - a.g) * amount, a.b + (b.b - a.b) * amount, 1)
    }

    function luminance(c) {
        const linear = v => v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
        return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b)
    }

    /// The color, lightened or darkened until it can be read as text on
    /// the current background.
    function readable(color) {
        const back = luminance(Qt.color(system ? desktop.base : palettes[id].background))
        let c = mix(color, color, 0)
        for (let i = 0; i < 12; i++) {
            const l = luminance(c)
            if ((Math.max(l, back) + 0.05) / (Math.min(l, back) + 0.05) >= 4.5)
                break
            c = mix(c, back < 0.3 ? "#ffffff" : "#000000", 0.1)
        }
        return c
    }

    /// "rrggbbaa", for `image://icon`.
    function hex(c) {
        const part = v => Math.round(v * 255).toString(16).padStart(2, "0")
        return part(c.r) + part(c.g) + part(c.b) + part(c.a)
    }
}
