---
name: gui-apps
description: Run, test and debug programs with a window inside Claude's sandbox, on a private virtual desktop with scripted mouse, keyboard and screenshots. Use whenever a GUI program (Freyja examples, ImGui, Qt, GTK, a Plasma widget) has to be started, looked at, clicked through, resized, or investigated because it crashes, hangs or draws wrong, and to check a GUI change in the real program. Not for web pages or rendered manuals (`tools/doc.sh --shot`), and not for terminal programs.
---

# GUI Applications

**Never start a GUI program with the inherited environment.** `DISPLAY`, `WAYLAND_DISPLAY` and
`XAUTHORITY` in the sandbox name the author's real desktop. `desktop.py`, next to this file, opens a
desktop of its own and hides the real one.

## Which way

| Question | Way |
|---|---|
| Is the logic right? | Unit tests, without a window |
| Does the picture look right? | The program's own `--capture`, if it has one (Freyja's examples): fast, and the same every time |
| Do window, mouse, keys, focus and resizing work? | `desktop.py` |

Look at the real program before calling a GUI change done: tests drive the code the way its writer
imagined it, a mouse does not.

## Run

```bash
D="$HOME/repos/nexus/tools/skills/gui-apps/desktop.py"
$D start --size 1280x800                      # stays open between two Bash calls
$D run build/debug/app --option               # returns when the window is there
$D use 'click 640 400' 'wait 200' "shot $SCRATCHPAD/a.png"
$D stop
```

Read the PNG, decide, go on. `$D use --help` lists the steps: mouse, keys, typed text, wheel, windows.
`$D windows` gives the place of each window's content. Always `stop` at the end; a forgotten desktop
ends after an hour.

- Places are logical pixels of the screen, and the title bar is part of it. With `--scale 2` a
  screenshot has twice as many pixels as that.
- `run` prints the end of the output if the program ends before it has a window. Later output is in the
  log that it names.
- Several desktops at once: `--name`. Test window sizes side by side that way.
- Without a GPU (`NEXUS_SANDBOX_GPU` unset) all is drawn in software, programs run as X11 clients, and
  screenshots lack the window frames.
- A new shader can hang the GPU and the author's desktop with it: run it with `start --software` first.
- Plasma widget: install and start it on the desktop, where it gets settings of its own:
  `$D run sh -c 'kpackagetool6 -t Plasma/Applet -i FOLDER; exec plasmawindowed ID'`.
- Other tools (`xprop`, `glxinfo`, `wayland-info`): `(eval "$($D env)"; glxinfo -B)`.

## Test

With conditions, write a Python script in the scratchpad, or a function test of the project:

```python
import os, sys; sys.path.insert(0, os.path.expandvars("$HOME/repos/nexus/tools/skills/gui-apps"))
from desktop import Desktop

with Desktop.started("resize", size=(1280, 800)) as desktop:
    program = desktop.run(["build/release/app"])
    before = desktop.picture().array()          # numpy, [y, x, channel]
    desktop.use("drag 700 400 900 380", "wait 100")
    assert abs(desktop.picture().array() - before).mean() > 1
    desktop.use("close")
    desktop.wait_until(lambda: program.poll() is not None)
    assert program.returncode == 0
```

- **Aim at what is on the screen.** Find a thing by its color or `windows()`, not at a place that was
  right yesterday. If it moves, stop it first or look again right before the click.
- **Wait for a condition** (`wait_until`, the step `still`), not for a time that is long enough today.
  `still` never comes in a program that is always moving.
- **When a check fails, look at the picture** before blaming the program: mark where the mouse was.
- **Try what tests forget**: resize to very small, minimize and restore, fullscreen, leave the window
  with the button down, hold something still for seconds, close by the title bar, exit code.

## Debug

| Problem | Way |
|---|---|
| Crash | `$D run gdb -batch -ex run -ex bt --args PROGRAM`. The backtrace is in `gdb.log`; if the program lives on, use it until it crashes |
| Hangs, or is slow | `gdb -batch -p PID -ex 'thread apply all bt'`, `eu-stack -p PID`. Works for programs started with `run`, the kernel refuses others. Slow: take several, see what repeats |
| Memory, undefined behavior | A build with sanitizers and `--env ASAN_OPTIONS=protect_shadow_gap=0`. Leaks in `libnvidia-*` are the driver's; `:detect_leaks=0` hides them, with your own |
| OpenGL errors | `start --software` and `--env MESA_DEBUG=context`: Mesa reports them in the log |
| Only on this GPU? | Compare the same steps with `start --software` |
| Wayland client | `--env WAYLAND_DEBUG=1` logs every message |
| The desktop itself | `kwin.log` in the folder that `start` names. Errors of xkbcomp, at-spi and dbus-broker are harmless |

- Debug builds: library assertions find what release hides. Give a slow start time with `run --wait 60`.
- No core dumps: they are off on this desktop, as they would go to the host. Use gdb.
- Missing here: valgrind, strace, perf, RenderDoc, apitrace, xdotool.

After a change to `desktop.py`: `tests/tools/gui-desktop.sh`.
