import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "Layouts.js" as Layouts

// Minimal floating on-screen keyboard for Hyprland + QuickShell.
// Types into the focused window via `wtype`; never steals focus itself.
ShellRoot {
    id: root

    // ---------------- settings ----------------
    property bool shown: false        // starts hidden; toggle over IPC
    property string themeMode: "auto" // "auto" | "light" | "dark"
    property real k: 0.9              // size scale (0.5 - 2.4), drag bottom-right corner

    property string fontFamily: "Outfit"     // e.g. "JetBrainsMono Nerd Font"; "" = system default
    // ---------------- state ----------------
    property bool shiftOn: false
    property string page: "main"      // "main" | "symbols"
    property bool autoDark: false
    property real posX: 0
    property real posY: 16
    property bool posInit: false

    readonly property bool dark: themeMode === "dark" || (themeMode === "auto" && autoDark)

    // ---------------- metrics (base px, multiplied by k) ----------------
    readonly property real uW: 40 * k                // key width unit
    readonly property real uH: 46 * k                // key height
    readonly property real g: 6 * k                  // gap between keys
    readonly property real p: 10 * k                 // panel padding
    readonly property real hh: 30 * k                // header height
    readonly property real rg: 6 * k                 // gap between rows
    readonly property real contentW: 10 * uW + 9 * g
    readonly property real winW: Math.ceil(contentW + 2 * p)
    readonly property real winH: Math.ceil(2 * p + hh + 8 * k + 5 * uH + 4 * rg)
    readonly property var currentRows: page === "main" ? Layouts.main : Layouts.symbols

    // ---------------- palettes ----------------
    readonly property var theme: dark ? darkPal : lightPal

    QtObject {
        id: lightPal
        readonly property color panel: "#EAEAEC"
        readonly property color key: "#FFFFFF"
        readonly property color keyFn: "#F5F5F7"
        readonly property color keyActive: "#D6D6DB"
        readonly property color keyBorder: "#D3D3D8"
        readonly property color label: "#26262B"
        readonly property color dim: "#6E6E75"
        readonly property color handle: "#B7B7BE"
        readonly property color frame: "#CFCFD5"
    }

    QtObject {
        id: darkPal
        readonly property color panel: "#1B1B1F"
        readonly property color key: "#2B2B31"
        readonly property color keyFn: "#34343B"
        readonly property color keyActive: "#4A4A52"
        readonly property color keyBorder: "#3A3A41"
        readonly property color label: "#ECECF1"
        readonly property color dim: "#9A9AA3"
        readonly property color handle: "#55555D"
        readonly property color frame: "#2C2C33"
    }

    // ---------------- logic ----------------
    function clamp(v, lo, hi) {
        return Math.max(lo, Math.min(hi, v))
    }

    function sendKey(d) {
        if (d.action === "shift") {
            shiftOn = !shiftOn
            return
        }
        if (d.action === "page") {
            page = (page === "main") ? "symbols" : "main"
            shiftOn = false
            return
        }

        var args = ["wtype"]
        if (d.special) {
            args.push("-k", d.special)
        } else {
            var needShift = shiftOn || d.shifted === true
            if (needShift) args.push("-M", "shift")
            args.push("-k", d.base)
            if (needShift) args.push("-m", "shift")
        }
        injector.command = args
        injector.startDetached()

        // one-shot shift: consumed by the next character key
        if (shiftOn && d.base) shiftOn = false
    }

    function probeTheme() {
        if (!themeProbe.running) themeProbe.running = true
    }

    function parseTheme(t) {
        t = (t || "").trim()
        var d = false
        if (t.indexOf("gtk:") === 0)
            d = t.slice(4).toLowerCase().indexOf("dark") >= 0
        else if (t.indexOf("qt:") === 0)
            d = t.slice(3).toLowerCase().indexOf("dark") >= 0
        else if (t.indexOf("gs:") === 0)
            d = t.slice(3).indexOf("prefer-dark") >= 0
        autoDark = d
    }

    function initPos() {
        if (posInit || !panel.screen) return
        posX = Math.round((panel.screen.width - winW) / 2)
        posInit = true
    }

    function afterShow() {
        shiftOn = false
        initPos()
        probeTheme()
    }

    function afterHide() {
        shiftOn = false
    }

    Component.onCompleted: probeTheme()

    // ---------------- IPC ----------------
    // qs -p ~/.config/quickshell/quickshell-osk ipc call osk <fn>
    IpcHandler {
        target: "osk"

        function toggle(): void {
            root.shown = !root.shown
            if (root.shown) root.afterShow()
            else root.afterHide()
        }
        function show(): void {
            root.shown = true
            root.afterShow()
        }
        function hide(): void {
            root.shown = false
            root.afterHide()
        }
        function setTheme(mode: string): void {
            root.themeMode = mode
            if (mode === "auto") root.probeTheme()
        }
        function getTheme(): string {
            return root.themeMode
        }
        function setSize(s: real): void {
            root.k = root.clamp(s, 0.5, 2.4)
        }
    }

    // ---------------- processes ----------------
    // One-shot wtype launches (not tracked, survive reloads)
    Process {
        id: injector
    }

    // Detects light/dark from GTK/Qt/gsettings
    Process {
        id: themeProbe
        command: ['sh', '-c', 'if [ -n "$GTK_THEME" ]; then echo "gtk:$GTK_THEME"; elif [ -n "$QT_QPA_COLOR_SCHEME" ]; then echo "qt:$QT_QPA_COLOR_SCHEME"; elif command -v gsettings >/dev/null 2>&1; then echo "gs:$(gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null)"; else echo none; fi']
        stdout: StdioCollector {
            onStreamFinished: root.parseTheme(text)
        }
    }

    // Warn once at startup if wtype is missing
    Process {
        command: ['sh', '-c', 'command -v wtype >/dev/null 2>&1 || { command -v notify-send >/dev/null 2>&1 && notify-send "On-screen keyboard" "wtype is not installed - keys will not type. Install: pacman -S wtype"; }']
        running: true
    }

    // ---------------- window ----------------
    PanelWindow {
        id: panel
        visible: root.shown
        color: "transparent"

        anchors {
            left: true
            bottom: true
        }

        exclusiveZone: 0
        focusable: false // never steal keyboard focus from the app you type into

        width: root.winW
        height: root.winH
        margins.left: Math.round(root.posX)
        margins.bottom: Math.round(root.posY)

        WlrLayershell.layer: WlrLayer.Overlay // always on top, even over fullscreen
        WlrLayershell.namespace: "quickshell-osk"

        Component.onCompleted: root.initPos()

        Rectangle {
            id: frame
            anchors.fill: parent
            radius: Math.round(2 * root.k)
            color: root.theme.panel
            border.width: 1
            border.color: root.theme.frame

            // ----- header: drag handle, theme toggle, hide -----
            Item {
                id: header
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    margins: root.p
                }
                height: root.hh

                MouseArea {
                    id: dragArea
                    anchors.fill: parent
                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    property real lx: 0
                    property real ly: 0
                    onPressed: (m) => {
                        lx = m.x
                        ly = m.y
                    }
                    onPositionChanged: (m) => {
                        if (!pressed) return
                        var dx = m.x - lx
                        var dy = m.y - ly
                        lx = m.x
                        ly = m.y
                        root.posX = root.clamp(root.posX + dx, 0,
                            Math.max(0, panel.screen.width - root.winW))
                        root.posY = root.clamp(root.posY - dy, 0,
                            Math.max(0, panel.screen.height - root.winH))
                    }
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: Math.round(56 * root.k)
                    height: Math.max(3, Math.round(4 * root.k))
                    radius: height / 2
                    color: root.theme.handle
                }

                Text {
                    id: gear
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰔎"
                    color: root.theme.dim
                    font.pixelSize: Math.round(15 * root.k)
                    font.family: root.fontFamily || Qt.font({}).family

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -8 * root.k
                        onClicked: {
                            // auto -> force opposite of current look -> back to auto
                            if (root.themeMode === "auto")
                                root.themeMode = root.dark ? "light" : "dark"
                            else
                                root.themeMode = "auto"
                        }
                    }
                }

                Text {
                    id: closeBtn
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰌏"
                    color: root.theme.dim
                    font.family: root.fontFamily || Qt.font({}).family
                    font.pixelSize: Math.round(16 * root.k)

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -8 * root.k
                        onClicked: {
                            root.shown = false
                            root.afterHide()
                        }
                    }
                }
            }

            // ----- key rows -----
            Column {
                anchors {
                    top: header.bottom
                    topMargin: Math.round(8 * root.k)
                    horizontalCenter: parent.horizontalCenter
                }
                spacing: root.rg

                Repeater {
                    model: root.currentRows

                    delegate: Item {
                        required property var modelData
                        width: root.contentW
                        height: root.uH

                        Row {
                            id: row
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
                                    shiftOn: root.shiftOn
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

            // ----- resize grip (bottom-right) -----
            MouseArea {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                width: Math.max(18, 20 * root.k)
                height: Math.max(18, 20 * root.k)
                cursorShape: Qt.SizeFDiagCursor
                property real lx: 0
                property real ly: 0
                onPressed: (m) => {
                    lx = m.x
                    ly = m.y
                }
                onPositionChanged: (m) => {
                    if (!pressed) return
                    var dx = m.x - lx
                    var dy = ly - m.y
                    lx = m.x
                    ly = m.y
                    root.k = root.clamp(root.k + (dx + dy) / 220, 0.5, 2.4)
                    if (panel.screen) {
                        root.posX = Math.min(root.posX,
                            Math.max(0, panel.screen.width - root.winW))
                        root.posY = Math.min(root.posY,
                            Math.max(0, panel.screen.height - root.winH))
                    }
                }
            }
        }
    }
}
