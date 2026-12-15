# quickshell-osk

A minimal, small, floating on-screen keyboard for **Hyprland (Wayland)** built with
[QuickShell](https://quickshell.org). Styled after the light QWERTY reference: number row,
rounded white keys, `&123` symbols page, one-shot Shift.

- **Always on top** — sits on the layer-shell `Overlay` layer, even over fullscreen windows
- **Never steals focus** — the app you're typing into keeps keyboard focus
- **Types into any app** — key presses are injected with [`wtype`](https://github.com/rvan-wa/wtype)
  (wlr virtual keyboard), so they go to whatever window is focused
- **Resizable** — drag the bottom-right corner (0.5×–2.4×)
- **Movable** — drag the header bar
- **Toggleable** — one IPC command you can bind anywhere
- **Theme-aware** — light/dark follows your system (GTK `color-scheme` / `GTK_THEME` /
  `QT_QPA_COLOR_SCHEME` / gsettings), overridable, gear button cycles it
- **Hold-repeat** — hold ⌫ or space to repeat
- US layout

## Requirements

```bash
sudo pacman -S quickshell wtype
```

- CachyOS + Hyprland (any wlroots-based compositor works; **KDE/GNOME will not** — they lack
  the wlr virtual-keyboard protocol that `wtype` needs)
- A US keyboard layout (the chords and labels assume US)

## Install

Copy this folder to your config directory:

```bash
mkdir -p ~/.config/quickshell
cp -r quickshell-osk ~/.config/quickshell/quickshell-osk
```

## Run

```bash
qs -p ~/.config/quickshell/quickshell-osk
```

It starts hidden. Show / toggle it over IPC:

```bash
qs -p ~/.config/quickshell/quickshell-osk ipc call osk show
qs -p ~/.config/quickshell/quickshell-osk ipc call osk toggle
```

## Hyprland keybind + autostart

```ini
# ~/.config/hypr/hyprland.conf
exec-once = qs -p ~/.config/quickshell/quickshell-osk

bind = SUPER, K, exec, qs -p ~/.config/quickshell/quickshell-osk ipc call osk toggle
```

> Always pass `-p` in the IPC call: it scopes the call to this shell instance, so it keeps
> working even if you run other QuickShell shells.

## Using it

| Action | How |
| --- | --- |
| Show / hide | `qs -p … ipc call osk toggle`, or the ✕ in the header |
| Move | drag the header bar (the pill handle) |
| Resize | drag the bottom-right corner |
| Shift (one-shot) | tap ⇧, then the key — it clears itself; tap ⇧ again to cancel |
| Symbols page | tap `&123` (tap `ABC` to come back) |
| Repeat | hold ⌫ or space |
| Theme | tap ⚙: auto → forced light/dark → auto |

## IPC reference

```bash
qs -p ~/.config/quickshell/quickshell-osk ipc call osk <function>
```

| Function | Effect |
| --- | --- |
| `toggle` | show if hidden, hide if shown |
| `show` / `hide` | explicit visibility |
| `setTheme auto\|light\|dark` | force theme mode (`auto` re-probes your system) |
| `getTheme` | returns current mode |
| `setSize 1.4` | set scale (0.5–2.4) |

List everything: `qs -p ~/.config/quickshell/quickshell-osk ipc show`

## Files

| File | Purpose |
| --- | --- |
| `shell.qml` | window, theming, IPC, key injection, drag/resize |
| `Key.qml` | one key (label, pressed state, hold-repeat) |
| `Layouts.js` | both layouts — edit to change keys/labels/rows |

QuickShell hot-reloads on save: edit a file, then re-show with IPC if it was visible.

### Customizing

- **Colors / radius / key size** — palettes and metrics at the top of `shell.qml`
  (`lightPal`, `darkPal`, `uW`/`uH`/`g`/`p`)
- **Add a key** — add it to a row in `Layouts.js`, e.g.
  `S("⇥", "Tab")` or `C("@", "2", { shifted: true })`
- **Ctrl / Alt** — not in the reference layout, but easy to add: give the key
  `action: "shift"`-style state and extend `sendKey()` in `shell.qml` to append
  `-M ctrl` / `-M alt` to the `wtype` args while that state is active

## Troubleshooting

- **Nothing appears** — run the `qs -p …` command in a terminal and read the QML errors.
- **Keys don't type** — check `command -v wtype` (install with `pacman -S wtype`).
  Test with `wtype hello` in a terminal. The shell also sends a desktop notification at
  startup if `wtype` is missing.
- **Wrong characters come out** — the chords assume a US layout; change `Layouts.js` if
  yours differs.
- **Not above some window** — the keyboard uses the `Overlay` layer; verify with
  `hyprctl layers` that `quickshell-osk` is listed.
- **Keyboard focus behaves oddly** — `focusable: false` in `shell.qml` is what keeps the
  keyboard from stealing focus; leave it off only if you know you want that.
