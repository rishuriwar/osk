import QtQuick

// A single keyboard key.
// `def` fields:
//   label      - text shown on the key
//   shiftLabel - text shown instead when sticky Shift is active (letters/digits)
//   base       - xkb key name sent to wtype (e.g. "a", "2", "comma")
//   shifted    - true if the key's chord is Shift+base (e.g. "@" = shift+2)
//   special    - xkb key name sent as-is (e.g. "Return", "BackSpace", "Left")
//   action     - internal: "shift" | "page"
//   units      - width in key-width units (default 1)
//   repeat     - true to auto-repeat while held (backspace, space)
Rectangle {
    id: key

    property var theme: null
    property var def: ({})
    property bool shiftOn: false
    property string page: "main"
    property real k: 1
    property string fontFamily: ""
    signal triggered(var keyDef)

    readonly property bool fnKey: def.special !== undefined || def.action !== undefined
    readonly property bool lit: def.action === "shift" && shiftOn
    readonly property bool held: mouse.pressed

    radius: Math.round(6 * k)
    color: (lit || held) ? theme.keyActive : (fnKey ? theme.keyFn : theme.key)
    border.width: 1
    border.color: theme.keyBorder

    function labelText() {
        if (def.action === "page") return page === "main" ? "󱔁" : "󱀍"
        if (shiftOn && def.shiftLabel) return def.shiftLabel
        return def.label
    }

    Text {
        anchors.centerIn: parent
        text: key.labelText()
        color: key.theme.label
        font.family: key.fontFamily || Qt.font({}).family
        font.pixelSize: Math.max(20, Math.round(17 * key.k))
    }

    MouseArea {
        id: mouse
        anchors.fill: parent

        onPressed: {
            key.triggered(key.def)
            if (key.def.repeat) {
                hold.interval = 430
                hold.start()
            }
        }
        onReleased: hold.stop()
        onCanceled: hold.stop()
    }

    Timer {
        id: hold
        repeat: true
        onTriggered: {
            key.triggered(key.def)
            interval = 65
        }
    }
}
