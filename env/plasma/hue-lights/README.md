# Hue Lights

Widget for Plasma 6 that toggles the Hue lights `strip`, `go` and `desk` with `tools/hue.py`.

- **Panel:** a light-bulb icon, the buttons are in its popup
- **Desktop:** the buttons themselves
- **State:** a lit button is a light that is on; read when the popup opens (on the desktop: when the
  widget starts) and after each toggle, so a change made elsewhere is not seen until then
- **Errors:** the last line of the script's error output, for 8 seconds, without the bridge's address
  and user

```bash
kpackagetool6 -t Plasma/Applet -i env/plasma/hue-lights     # install; -u to upgrade
```

Then add "Hue Lights" from *Add Widgets*. After an upgrade, restart Plasma to load the new version:
`systemctl --user restart plasma-plasmashell`.

## Environment

`hue.py` needs `HUE_USER` and `HUE_ADDRESS`. Only interactive shells have them, from `~/.tenv`, and
Plasma does not. So the widget reads that file with `sh` before each call, and the values are neither in
the widget nor in this repository. `~/.tenv` has to stay plain `export NAME=value` lines.

The command is the property `script` in `main.qml`; change it there to use another script or file. The
ids of the lights are next to it, and have to match `LIGHT_MAP` in `hue.py`.

| File                           | What                                   |
|--------------------------------|----------------------------------------|
| `contents/ui/main.qml`         | The widget, runs the script            |
| `contents/ui/LightButtons.qml` | The buttons and the error              |
