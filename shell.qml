import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "Layouts.js" as Layouts

// Bottom-docked floating keyboard for Hyprland + QuickShell.
// Characters are injected literally with ydotool, so the OSK never constructs
// Shift+key chords for punctuation or uppercase letters.
ShellRoot {
    id: root

    property bool shown: false
    property string themeMode: "dark"
    property real k: 1.0
    property string fontFamily: "Outfit"
    property bool capsOn: false
    property string page: "main"
    property bool autoDark: true
    property real posX: 0
    property real posY: 14
    property bool posInit: false
    property real brightness: 0.82
    property real volume: 0.62
    property bool playing: false
    property bool keyboardCollapsed: false

    readonly property bool dark: themeMode === "dark" || (themeMode === "auto" && autoDark)
    readonly property real screenW: panel.screen ? panel.screen.width : 1280
    readonly property real screenH: panel.screen ? panel.screen.height : 900
    readonly property real uW: Math.max(24, Math.min(132,
        Math.min(screenW * 0.082, (screenH - 60) / 8.1))) * k
    readonly property real uH: 1.18 * uW
    readonly property real g: 0.055 * uW
    readonly property real p: 0.09 * uW
    readonly property real hh: 0.64 * uW
    readonly property real rg: 0.075 * uW
    readonly property real contentW: 10 * uW + 9 * g
    readonly property real winW: Math.ceil(contentW + 2 * p)
    readonly property real winH: Math.ceil(2 * p + hh + 0.10 * uW + (keyboardCollapsed ? 0 : 5 * uH + 4 * rg))
    readonly property var currentRows: page === "main" ? Layouts.main : Layouts.symbols
    readonly property var theme: dark ? darkPal : lightPal

    QtObject {
        id: darkPal
        readonly property color panel: "#20202a"
        readonly property color key: "#2b2b37"
        readonly property color keyFn: "#30303d"
        readonly property color keyActive: "#49405f"
        readonly property color keyBorder: "#373744"
        readonly property color label: "#e6e2f3"
        readonly property color dim: "#b5a4ed"
        readonly property color accent: "#b49af4"
        readonly property color track: "#393744"
        readonly property color frame: "#34333f"
    }

    QtObject {
        id: lightPal
        readonly property color panel: "#f0eef5"
        readonly property color key: "#ffffff"
        readonly property color keyFn: "#e7e3ee"
        readonly property color keyActive: "#d9d0ee"
        readonly property color keyBorder: "#d8d3e2"
        readonly property color label: "#302b3c"
        readonly property color dim: "#76669a"
        readonly property color accent: "#9273dc"
        readonly property color track: "#d5d0df"
        readonly property color frame: "#d8d3e2"
    }

    function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

    function sendKey(d) {
        if (d.action === "caps") {
            capsOn = !capsOn
            return
        }
        if (d.action === "page") {
            page = page === "main" ? "symbols" : "main"
            return
        }

        if (d.key) {
            var codes = {
                "BackSpace": 14, "Return": 28, "Escape": 1, "Tab": 15,
                "Left": 105, "Up": 103, "Down": 108, "Right": 106
            }
            var code = codes[d.key]
            if (code !== undefined) {
                injector.command = ["ydotool", "key", String(code)]
                injector.startDetached()
            }
            return
        }

        if (d.text !== undefined) {
            var literal = d.text
            if (capsOn && literal.length === 1 && literal >= "a" && literal <= "z")
                literal = literal.toUpperCase()
            injector.command = ["ydotool", "type", "--key-delay", "0", literal]
            injector.startDetached()
        }
    }

    function sendMedia(code) {
        mediaInjector.command = ["ydotool", "key", String(code)]
        mediaInjector.startDetached()
    }

    function updateBrightness(value) {
        brightness = clamp(value, 0, 1)
        brightnessTimer.restart()
    }

    function updateVolume(value) {
        volume = clamp(value, 0, 1)
        volumeTimer.restart()
    }

    function parseBrightness(value) {
        var match = (value || "").match(/([0-9]+)%/)
        if (match) brightness = clamp(Number(match[1]) / 100, 0, 1)
    }

    function parseVolume(value) {
        var match = (value || "").match(/Volume:\s*([0-9.]+)/)
        if (match) volume = clamp(Number(match[1]), 0, 1)
    }

    function initPos() {
        if (posInit || !panel.screen) return
        posX = Math.round((panel.screen.width - winW) / 2)
        posInit = true
    }

    function afterShow() { initPos(); probeTheme() }
    function probeTheme() { if (!themeProbe.running) themeProbe.running = true }
    function parseTheme(t) {
        t = (t || "").trim().toLowerCase()
        autoDark = t.indexOf("dark") >= 0 || t.indexOf("prefer-dark") >= 0
    }

    Component.onCompleted: {
        probeTheme()
        brightnessProbe.running = true
        volumeProbe.running = true
    }

    IpcHandler {
        target: "osk"
        function toggle(): void {
            root.shown = !root.shown
            if (root.shown) root.afterShow()
        }
        function show(): void { root.shown = true; root.afterShow() }
        function hide(): void { root.shown = false }
        function setTheme(mode: string): void { root.themeMode = mode; if (mode === "auto") root.probeTheme() }
        function getTheme(): string { return root.themeMode }
        function setSize(s: real): void { root.k = root.clamp(s, 0.5, 1.5) }
    }

    Process { id: injector }
    Process { id: mediaInjector }
    Process { id: brightnessSetter }
    Process { id: volumeSetter }

    Timer {
        id: brightnessTimer
        interval: 110
        repeat: false
        onTriggered: {
            brightnessSetter.command = ["brightnessctl", "set", String(Math.round(root.brightness * 100)) + "%"]
            brightnessSetter.startDetached()
        }
    }
    Timer {
        id: volumeTimer
        interval: 110
        repeat: false
        onTriggered: {
            volumeSetter.command = ["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", String(Math.round(root.volume * 100) / 100)]
            volumeSetter.startDetached()
        }
    }

    Process {
        id: brightnessProbe
        command: ['sh', '-c', 'brightnessctl -m 2>/dev/null | head -n1 | cut -d, -f5 || true']
        stdout: StdioCollector { onStreamFinished: root.parseBrightness(text) }
    }
    Process {
        id: volumeProbe
        command: ['wpctl', 'get-volume', '@DEFAULT_AUDIO_SINK@']
        stdout: StdioCollector { onStreamFinished: root.parseVolume(text) }
    }

    Process {
        id: themeProbe
        command: ['sh', '-c', 'if [ -n "$GTK_THEME" ]; then echo "$GTK_THEME"; elif [ -n "$QT_QPA_COLOR_SCHEME" ]; then echo "$QT_QPA_COLOR_SCHEME"; elif command -v gsettings >/dev/null 2>&1; then gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null; else echo none; fi']
        stdout: StdioCollector { onStreamFinished: root.parseTheme(text) }
    }

    Process {
        command: ['sh', '-c', 'command -v ydotool >/dev/null 2>&1 || { command -v notify-send >/dev/null 2>&1 && notify-send "On-screen keyboard" "ydotool is missing. Install ydotool and enable its uinput access."; }']
        running: true
    }

    PanelWindow {
        id: panel
        visible: root.shown
        color: "transparent"
        anchors { left: true; bottom: true }
        exclusiveZone: 0
        focusable: false
        width: root.winW
        height: root.winH
        margins.left: Math.round(root.posX)
        margins.bottom: Math.round(root.posY)
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-osk"
        Component.onCompleted: root.initPos()

        Rectangle {
            id: frame
            anchors.fill: parent
            radius: Math.round(24 * root.k)
            color: root.theme.panel
            opacity: 1
            border.width: 1
            border.color: root.theme.frame

            Item {
                id: header
                anchors { top: parent.top; left: parent.left; right: parent.right; margins: root.p }
                height: root.hh

                // Keep a free area for dragging without blocking toolbar controls.
                MouseArea {
                    anchors.fill: parent
                    z: 0
                    property real pointerStartX: 0
                    property real pointerStartY: 0
                    property real windowStartX: 0
                    property real windowStartY: 0
                    onPressed: (m) => {
                        var pointer = header.mapToGlobal(m.x, m.y)
                        pointerStartX = pointer.x
                        pointerStartY = pointer.y
                        windowStartX = root.posX
                        windowStartY = root.posY
                    }
                    onPositionChanged: (m) => {
                        if (!pressed || !panel.screen) return
                        var pointer = header.mapToGlobal(m.x, m.y)
                        root.posX = root.clamp(windowStartX + pointer.x - pointerStartX,
                            0, Math.max(0, panel.screen.width - root.winW))
                        root.posY = root.clamp(windowStartY - (pointer.y - pointerStartY),
                            0, Math.max(0, panel.screen.height - root.winH))
                    }
                }

                // Theme button
                Text {
                    id: themeIcon
                    z: 2
                    anchors.left: parent.left
                    anchors.leftMargin: root.uW * 0.10
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.dark ? "☼" : "☾"
                    color: root.theme.accent
                    font.pixelSize: root.uW * 0.30
                    MouseArea {
                        anchors.fill: parent; anchors.margins: -8 * root.k
                        onClicked: root.themeMode = root.dark ? "light" : "dark"
                    }
                }

                Rectangle { x: root.uW * 0.94; y: root.hh * 0.22; width: 1; height: root.hh * 0.56; color: root.theme.frame }

                // System display brightness
                Text {
                    x: root.uW * 1.15; anchors.verticalCenter: parent.verticalCenter
                    text: "☼"; color: root.theme.dim; font.pixelSize: root.uW * 0.25
                }
                Rectangle {
                    id: brightnessTrack
                    x: root.uW * 1.72; width: root.uW * 1.48; height: Math.max(5, root.uW * 0.09)
                    anchors.verticalCenter: parent.verticalCenter; radius: height / 2; color: root.theme.track
                    Rectangle { width: parent.width * root.brightness; height: parent.height; radius: height / 2; color: root.theme.accent }
                    Rectangle { x: parent.width * root.brightness - width / 2; y: (parent.height - height) / 2; width: root.uW * 0.22; height: width; radius: width / 2; color: root.theme.accent }
                    MouseArea {
                        anchors.fill: parent; anchors.margins: -10 * root.k
                        onPressed: (m) => root.updateBrightness((m.x - 10 * root.k) / brightnessTrack.width)
                        onPositionChanged: (m) => { if (pressed) root.updateBrightness((m.x - 10 * root.k) / brightnessTrack.width) }
                    }
                }

                Rectangle { x: root.uW * 3.48; y: root.hh * 0.22; width: 1; height: root.hh * 0.56; color: root.theme.frame }

                Text {
                    x: root.uW * 3.70; anchors.verticalCenter: parent.verticalCenter
                    text: "♫"; color: root.theme.dim; font.pixelSize: root.uW * 0.26
                }
                Rectangle {
                    id: volumeTrack
                    x: root.uW * 4.25; width: root.uW * 1.48; height: Math.max(5, root.uW * 0.09)
                    anchors.verticalCenter: parent.verticalCenter; radius: height / 2; color: root.theme.track
                    Rectangle { width: parent.width * root.volume; height: parent.height; radius: height / 2; color: root.theme.accent }
                    Rectangle { x: parent.width * root.volume - width / 2; y: (parent.height - height) / 2; width: root.uW * 0.22; height: width; radius: width / 2; color: root.theme.accent }
                    MouseArea {
                        anchors.fill: parent; anchors.margins: -10 * root.k
                        onPressed: (m) => root.updateVolume((m.x - 10 * root.k) / volumeTrack.width)
                        onPositionChanged: (m) => { if (pressed) root.updateVolume((m.x - 10 * root.k) / volumeTrack.width) }
                    }
                }

                Rectangle { x: root.uW * 6.02; y: root.hh * 0.22; width: 1; height: root.hh * 0.56; color: root.theme.frame }

                Row {
                    z: 2
                    anchors.centerIn: parent
                    spacing: root.uW * 0.28
                    anchors.horizontalCenterOffset: root.uW * 1.75
                    Text { text: "|◀"; color: root.theme.dim; font.pixelSize: root.uW * 0.23; anchors.verticalCenter: parent.verticalCenter
                        MouseArea { anchors.fill: parent; anchors.margins: -8; onClicked: root.sendMedia(165) } }
                    Text { text: root.playing ? "Ⅱ" : "▶"; color: root.theme.accent; font.pixelSize: root.uW * 0.28; anchors.verticalCenter: parent.verticalCenter
                        MouseArea { anchors.fill: parent; anchors.margins: -8; onClicked: { root.playing = !root.playing; root.sendMedia(164) } } }
                    Text { text: "▶|"; color: root.theme.dim; font.pixelSize: root.uW * 0.23; anchors.verticalCenter: parent.verticalCenter
                        MouseArea { anchors.fill: parent; anchors.margins: -8; onClicked: root.sendMedia(163) } }
                }

                Rectangle { x: root.uW * 8.02; y: root.hh * 0.22; width: 1; height: root.hh * 0.56; color: root.theme.frame }

                Text {
                    id: keyboardIcon
                    z: 2
                    anchors.right: parent.right
                    anchors.rightMargin: root.uW * 0.48
                    anchors.verticalCenter: parent.verticalCenter
                    text: "▦"
                    color: root.theme.accent
                    font.pixelSize: root.uW * 0.30
                    MouseArea { anchors.fill: parent; anchors.margins: -8 * root.k; onClicked: root.page = root.page === "main" ? "symbols" : "main" }
                }
                Text {
                    anchors.right: parent.right; anchors.rightMargin: root.uW * 0.12
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.keyboardCollapsed ? "⌃" : "⌄"
                    color: root.theme.dim
                    font.pixelSize: root.uW * 0.24
                    MouseArea {
                        anchors.fill: parent; anchors.margins: -10 * root.k
                        onClicked: root.keyboardCollapsed = !root.keyboardCollapsed
                    }
                }
            }

            Column {
                visible: !root.keyboardCollapsed
                anchors { top: header.bottom; topMargin: root.uW * 0.10; horizontalCenter: parent.horizontalCenter }
                spacing: root.rg
                Repeater {
                    model: root.currentRows
                    delegate: Item {
                        required property var modelData
                        width: root.contentW
                        height: root.uH
                        Row {
                            anchors.centerIn: parent
                            spacing: root.g
                            Repeater {
                                model: modelData
                                delegate: Key {
                                    required property var modelData
                                    def: modelData
                                    theme: root.theme
                                    k: root.k
                                    fontFamily: root.fontFamily
                                    capsOn: root.capsOn
                                    page: root.page
                                    width: (modelData.units || 1) * root.uW
                                    height: root.uH
                                    onTriggered: (keyDef) => root.sendKey(keyDef)
                                }
                            }
                        }
                    }
                }
            }

            MouseArea {
                anchors.right: parent.right; anchors.bottom: parent.bottom
                width: Math.max(20, 24 * root.k); height: Math.max(20, 24 * root.k)
                cursorShape: Qt.SizeFDiagCursor
                property real lx: 0; property real ly: 0
                onPressed: (m) => { lx = m.x; ly = m.y }
                onPositionChanged: (m) => {
                    if (!pressed) return
                    var dx = m.x - lx, dy = ly - m.y
                    lx = m.x; ly = m.y
                    root.k = root.clamp(root.k + (dx + dy) / 420, 0.5, 1.5)
                    root.posX = Math.min(root.posX, Math.max(0, panel.screen.width - root.winW))
                    root.posY = Math.min(root.posY, Math.max(0, panel.screen.height - root.winH))
                }
            }
        }
    }
}
