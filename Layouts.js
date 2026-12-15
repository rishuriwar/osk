.pragma library

// Layout data for the on-screen keyboard.
// Key chords assume a US layout (wtype injects with a US keymap).
//
// C(label, base, opts)  character key: base = xkb key name
//   opts.shiftLabel     shown when sticky Shift is active
//   opts.shifted        true = chord is Shift+base
//   opts.units          width in key-width units (default 1)
//   opts.repeat         true = auto-repeat while held
// S(label, special, opts)  special key: special = xkb key name for wtype -k
// A(label, action, opts)   internal action key: "shift" | "page"
// L(c)                 letter key with automatic uppercase shiftLabel

function C(label, base, opts) {
    var d = { label: label, base: base }
    if (opts) for (var p in opts) d[p] = opts[p]
    return d
}

function S(label, special, opts) {
    var d = { label: label, special: special }
    if (opts) for (var p in opts) d[p] = opts[p]
    return d
}

function A(label, action, opts) {
    var d = { label: label, action: action }
    if (opts) for (var p in opts) d[p] = opts[p]
    return d
}

function L(c) {
    return C(c, c, { shiftLabel: c.toUpperCase() })
}

var main = [
    // number row
    [
        C("1", "1", { shiftLabel: "!" }),
        C("2", "2", { shiftLabel: "@" }),
        C("3", "3", { shiftLabel: "#" }),
        C("4", "4", { shiftLabel: "$" }),
        C("5", "5", { shiftLabel: "%" }),
        C("6", "6", { shiftLabel: "^" }),
        C("7", "7", { shiftLabel: "&" }),
        C("8", "8", { shiftLabel: "*" }),
        C("9", "9", { shiftLabel: "(" }),
        C("0", "0", { shiftLabel: ")" })
    ],
    // qwerty
    [
        L("q"), L("w"), L("e"), L("r"), L("t"),
        L("y"), L("u"), L("i"), L("o"), L("p")
    ],
    // asdf (centered)
    [
        L("a"), L("s"), L("d"), L("f"), L("g"),
        L("h"), L("j"), L("k"), L("l")
    ],
    // shift row
    [
        A("", "shift", { units: 1.5 }),
        L("z"), L("x"), L("c"), L("v"), L("b"), L("n"), L("m"),
        S("󰁮 ", "BackSpace", { units: 1.5, repeat: true })
    ],
    // bottom row
    [
        A("󱔁", "page", { units: 1.5 }),
        C(",", "comma"),
        C(".", "period"),
        C("", "space", { units: 4, repeat: true }),
        C("?", "question"),
        S("", "Return", { units: 1.5 })
    ]
]

var symbols = [
    // shifted digits
    [
        A("!", "exclam"),
        A("@", "at"),
        A("#", "numbersign"),
        A("$", "dollar"),
        A("%", "percent"),
        A("^", "asciicircum"),
        A("&", "ampersand"),
        A("*", "asterisk"),
        A("(", "parenleft"),
        A(")", "parenright")
    ],
    // brackets & misc
    [
        A("-", "minus"),
        A("_", "underscore"),
        A("=", "equal"),
        A("+", "plus"),
        A("[", "bracketleft"),
        A("{", "braceleft"),
        A("]", "bracketright"),
        A("}", "braceright"),
        A("\\", "backslash"),
        A("|", "bar")
    ],
    // punctuation (centered)
    [
        A("`", "grave"),
        A("~", "asciitilde"),
        A(";", "semicolon"),
        A(":", "colon"),
        A("'", "apostrophe"),
        A("\"", "slash"),
        A(",", "comma"),
        A(".", "period"),
        A("/", "slash")
    ],
    // editing keys
    [
        S("Esc", "Escape", { units: 1.5 }),
        S("Tab", "Tab", { units: 1.5 }),
        S("", "Left"),
        S("", "Up"),
        S("", "Down"),
        S("", "Right")
    ],
    // bottom row
    [
        A("", "page", { units: 1.5 }),
        C(",", "comma"),
        C(".", "period"),
        C("", "space", { units: 5, repeat: true }),
        S("", "Return", { units: 1.5 })
    ]
]
