# OLED Clock

Neon analog clock widget for Plasma 6 that is easy on OLED panels.

- **Ring:** lines or dots; a comet behind the minute, or filling up through the hour
- **Date:** in the center, with a weekday marker that pulses slowly in brightness, color or both
- **Hands:** each with its own length, thickness and color; the two colors never meet
- **Colors:** drift slowly through a hue range (neon by default), so the subpixels share the wear
- **Pixel shift:** the clock wanders up to 20 pixels in each direction, about 10-20 in 15 minutes
- **Dark:** black dial (pixels off), dim unlit marks, dimmer at night

All of it can be changed in the widget's settings.

```bash
kpackagetool6 -t Plasma/Applet -i env/plasma/oled-clock     # install; -u to upgrade
```

Then add "OLED Clock" from the desktop's *Add Widgets*. After an upgrade, restart Plasma to load the
new version: `systemctl --user restart plasma-plasmashell`.

| File                    | What                                                     |
|-------------------------|----------------------------------------------------------|
| `contents/ui/oled.js`   | Color, pulse and shift, calculated from the time only    |
| `contents/ui/dial.js`   | Draws the dial                                           |
| `contents/ui/ClockFace.qml` | The clock, without any Plasma dependency             |
| `contents/ui/main.qml`  | The widget                                               |
