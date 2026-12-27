#!/usr/bin/env python3
"""Part of Nexus Library

A desktop of its own for GUI programs, inside of the sandbox: KWin with a virtual screen, Xwayland and
a D-Bus session, used with a scripted mouse and keyboard and looked at with screenshots. It shares
nothing with the author's desktop: no display, no bus, no settings.

    desktop.py start --size 1280x800            open it; it stays open between two calls
    desktop.py run build/debug/app --option     start a program and wait for its window
    desktop.py use 'click 640 400' 'shot a.png' use it; without steps, one per line from stdin
    desktop.py stop                             end the programs and the desktop

`desktop.py use --help` lists the steps. Several desktops can be open at once, each with a `--name`.
The same from Python, for tests with conditions (`import desktop`): see the class Desktop.

Needs KWin, Xwayland, dbus-run-session and PyGObject.

@author      Gábor Krisztián Girhiny
@created     2026-12-27
@updated     2026-12-27
@status      experimental
@reviewed    none
SPDX-License-Identifier: Unlicense
"""

import argparse
import contextlib
import ctypes
import json
import os
import pathlib
import resource
import shlex
import shutil
import signal
import socket
import struct
import subprocess
import sys
import tempfile
import time
import zlib

BASE = pathlib.Path(tempfile.gettempdir()) / f"gui-desktop-{os.getuid()}"
MESA = "/usr/share/glvnd/egl_vendor.d/50_mesa.json"

STEPS = """\
steps, with places in logical pixels of the screen, from its upper left corner:
  move X Y                  click X Y [right|middle]      double X Y
  drag X Y TO_X TO_Y [MS]   press [right|middle]          release [right|middle]
  scroll NOTCHES            down is positive
  key NAMES                 e.g. escape, ctrl+s, shift+f3, up
  hold NAMES MS             keep keys down for a while
  type TEXT                 the rest of the line, US layout
  wait MS                   still [MS]                    until the picture rests, at most MS (5000)
  shot FILE.png             the whole screen
  resize W H, maximize, fullscreen, minimize, restore, activate, close
                            the active window, or the one whose title contains the text after them
Mouse buttons and keys that are down are released at the end of the call.
"""

BUTTONS = {"left": 0x110, "right": 0x111, "middle": 0x112}
MODIFIERS = {"ctrl": 29, "shift": 42, "alt": 56, "super": 125}
KEYS = MODIFIERS | {
    "escape": 1, "backspace": 14, "tab": 15, "enter": 28, "return": 28, "space": 57, "capslock": 58,
    "home": 102, "up": 103, "pageup": 104, "left": 105, "right": 106, "end": 107, "down": 108,
    "pagedown": 109, "insert": 110, "delete": 111, "f11": 87, "f12": 88,
} | {f"f{number}": 58 + number for number in range(1, 11)}
CHARACTERS = {" ": (57, False), "\n": (28, False), "\t": (15, False)}
for first, plain, shifted in (
    (2, "1234567890-=", "!@#$%^&*()_+"),
    (16, "qwertyuiop[]", "QWERTYUIOP{}"),
    (30, "asdfghjkl;'`", 'ASDFGHJKL:"~'),
    (43, "\\zxcvbnm,./", "|ZXCVBNM<>?"),
):
    for offset, pair in enumerate(zip(plain, shifted)):
        CHARACTERS |= {pair[0]: (first + offset, False), pair[1]: (first + offset, True)}


class DesktopError(Exception):
    """What the caller did wrong, or what did not happen in time."""


class Hand:
    """Mouse and keyboard: a client of KWin's protocol for made-up input, over the Wayland socket."""

    DISPLAY, REGISTRY = 1, 2

    def __init__(self, path):
        self._socket = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self._socket.settimeout(10)
        self._socket.connect(str(path))
        self._last_id = self.REGISTRY
        self._buffer = b""
        self._globals = {}

        self._send(self.DISPLAY, 1, struct.pack("=I", self.REGISTRY))
        self.sync()
        if "org_kde_kwin_fake_input" not in self._globals:
            raise DesktopError("KWin does not offer made-up input")

        name = self._globals["org_kde_kwin_fake_input"]
        interface = self._string("org_kde_kwin_fake_input")
        self._fake = self._new_id()
        self._send(self.REGISTRY, 0, struct.pack("=I", name) + interface + struct.pack("=II", 4, self._fake))
        self._send(self._fake, 0, self._string("desktop.py") + self._string("test"))
        self.sync()

    def close(self):
        self._socket.close()

    def move(self, x, y):
        self._send(self._fake, 9, struct.pack("=ii", round(x * 256), round(y * 256)))

    def button(self, name, down):
        self._send(self._fake, 2, struct.pack("=II", BUTTONS[name], int(down)))

    def scroll(self, notches):
        self._send(self._fake, 3, struct.pack("=Ii", 0, round(notches * 15 * 256)))

    def key(self, code, down):
        self._send(self._fake, 10, struct.pack("=II", code, int(down)))

    def sync(self):
        """Returns when KWin has handled everything sent so far."""
        callback = self._new_id()
        self._send(self.DISPLAY, 0, struct.pack("=I", callback))
        while self._read_event() != callback:
            pass

    def _new_id(self):
        """The protocol wants them without gaps."""
        self._last_id += 1
        return self._last_id

    @staticmethod
    def _string(text):
        data = text.encode() + b"\0"
        return struct.pack("=I", len(data)) + data + b"\0" * (-len(data) % 4)

    def _send(self, target, opcode, data=b""):
        self._socket.sendall(struct.pack("=II", target, (len(data) + 8) << 16 | opcode) + data)

    def _receive(self, size):
        while len(self._buffer) < size:
            data = self._socket.recv(65536)
            if not data:
                raise DesktopError("KWin closed the connection")
            self._buffer += data
        ret, self._buffer = self._buffer[:size], self._buffer[size:]
        return ret

    def _read_event(self):
        """Handles one event and returns the id of the object it is for."""
        target, head = struct.unpack("=II", self._receive(8))
        data = self._receive((head >> 16) - 8)
        if target == self.DISPLAY and head & 0xFFFF == 0:
            raise DesktopError(f"Wayland error: {data[12:].rstrip(bytes(1)).decode(errors='replace')}")
        if target == self.REGISTRY and head & 0xFFFF == 0:
            name, length = struct.unpack("=II", data[:8])
            self._globals[data[8:8 + length - 1].decode()] = name
        return target


class Bus:
    """KWin's D-Bus interfaces: screenshots, and scripts that list and change windows."""

    ANSWER = '<node><interface name="nexus.Answer"><method name="give"><arg type="s" direction="in"/></method></interface></node>'

    def __init__(self, address):
        import gi
        gi.require_version("Gio", "2.0")
        from gi.repository import Gio, GLib
        self._gio, self._glib = Gio, GLib
        flags = Gio.DBusConnectionFlags
        self._bus = Gio.DBusConnection.new_for_address_sync(
            address, flags.AUTHENTICATION_CLIENT | flags.MESSAGE_BUS_CONNECTION, None, None)
        self._loop = GLib.MainLoop()
        self._answer = None
        interface = Gio.DBusNodeInfo.new_for_xml(self.ANSWER).interfaces[0]
        self._bus.register_object("/answer", interface, self._on_answer, None, None)

    def close(self):
        with contextlib.suppress(RuntimeError):
            self._bus.close_sync(None)

    def script(self, text):
        """Runs JavaScript in KWin and returns what it passes to give()."""
        with tempfile.NamedTemporaryFile("w", suffix=".js") as file:
            file.write(f'const give = value => callDBus("{self._bus.get_unique_name()}", "/answer", '
                       f'"nexus.Answer", "give", JSON.stringify(value));\n{text}\n')
            file.flush()
            scripting = ("/Scripting", "org.kde.kwin.Scripting")
            number = self._call(*scripting, "loadScript", self._glib.Variant("(s)", (file.name,)))[0]
            self._answer = None
            self._call(f"/Scripting/Script{number}", "org.kde.kwin.Script", "run")
            timer = self._glib.timeout_add(3000, self._loop.quit)
            if self._answer is None:
                self._loop.run()
            self._call(*scripting, "unloadScript", self._glib.Variant("(s)", (file.name,)))

        if self._answer is None:
            raise DesktopError("KWin's script gave no answer")
        self._glib.source_remove(timer)
        return json.loads(self._answer)

    def screenshot(self):
        """Width, height and the RGB bytes of the screen, in device pixels."""
        with tempfile.TemporaryFile() as file:
            descriptors = self._gio.UnixFDList.new()
            index = descriptors.append(file.fileno())
            reply, _ = self._bus.call_with_unix_fd_list_sync(
                "org.kde.KWin", "/org/kde/KWin/ScreenShot2", "org.kde.KWin.ScreenShot2", "CaptureWorkspace",
                self._glib.Variant("(a{sv}h)", ({"native-resolution": self._glib.Variant("b", True)}, index)),
                None, self._gio.DBusCallFlags.NONE, 10000, descriptors, None)
            about = reply.unpack()[0]
            width, height, stride = about["width"], about["height"], about["stride"]
            data = self._wait_for(file, stride * height)

        rows = b"".join(data[row * stride:row * stride + width * 4] for row in range(height))
        blue_first = about["format"] in (4, 5, 6)
        pixels = bytearray(width * height * 3)
        for channel in range(3):
            pixels[channel::3] = rows[2 - channel if blue_first else channel::4]
        return width, height, bytes(pixels)

    @staticmethod
    def _wait_for(file, size):
        """The content of the file, once KWin has written all of it from a thread of its own."""
        deadline = time.monotonic() + 10
        while os.fstat(file.fileno()).st_size < size:
            if time.monotonic() > deadline:
                raise DesktopError("KWin did not finish the screenshot")
            time.sleep(0.005)
        file.seek(0)
        return file.read()

    def _on_answer(self, _connection, _sender, _path, _interface, _method, args, invocation):
        self._answer = args.unpack()[0]
        invocation.return_value(None)
        self._loop.quit()

    def _call(self, path, interface, method, args=None):
        return self._bus.call_sync("org.kde.KWin", path, interface, method, args, None,
                                   self._gio.DBusCallFlags.NONE, 5000, None).unpack()


class Picture:
    """What is on the screen. `pixels` are RGB bytes, `array()` the same for numpy: [y, x, channel]."""

    def __init__(self, width, height, pixels):
        self.width, self.height, self.pixels = width, height, pixels

    def array(self):
        import numpy
        return numpy.frombuffer(self.pixels, numpy.uint8).reshape(self.height, self.width, 3).astype(int)

    def save(self, path):
        def chunk(kind, data):
            return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

        row = self.width * 3
        lines = b"".join(b"\0" + self.pixels[at:at + row] for at in range(0, len(self.pixels), row))
        header = struct.pack(">IIBBBBB", self.width, self.height, 8, 2, 0, 0, 0)
        pathlib.Path(path).write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header)
                                       + chunk(b"IDAT", zlib.compress(lines, 1)) + chunk(b"IEND", b""))


class XAttributes(ctypes.Structure):
    """XWindowAttributes of Xlib."""
    _fields_ = [
        *((name, ctypes.c_int) for name in ("x", "y", "width", "height", "border_width", "depth")),
        ("visual", ctypes.c_void_p), ("root", ctypes.c_ulong),
        *((name, ctypes.c_int) for name in ("kind", "bit_gravity", "win_gravity", "backing_store")),
        ("backing_planes", ctypes.c_ulong), ("backing_pixel", ctypes.c_ulong), ("save_under", ctypes.c_int),
        ("colormap", ctypes.c_ulong), ("map_installed", ctypes.c_int), ("map_state", ctypes.c_int),
        ("rest", ctypes.c_long * 8),
    ]


class XImage(ctypes.Structure):
    """The start of XImage of Xlib."""
    _fields_ = [
        *((name, ctypes.c_int) for name in ("width", "height", "xoffset", "format")), ("data", ctypes.c_void_p),
        *((name, ctypes.c_int) for name in ("byte_order", "unit", "bit_order", "pad", "depth", "stride", "bits_per_pixel")),
    ]


def x11_picture(display_name, width, height):
    """The content of all X11 windows, menus too, where they are on the screen."""
    x11 = ctypes.CDLL("libX11.so.6")
    x11.XOpenDisplay.restype = ctypes.c_void_p
    x11.XGetImage.restype = ctypes.POINTER(XImage)
    x11.XDefaultRootWindow.restype = ctypes.c_ulong
    ignore = ctypes.CFUNCTYPE(ctypes.c_int, ctypes.c_void_p, ctypes.c_void_p)(lambda *_: 0)
    x11.XSetErrorHandler(ignore)
    display = ctypes.c_void_p(x11.XOpenDisplay(display_name.encode()))
    if not display:
        raise DesktopError(f"cannot open display {display_name}")

    root = ctypes.c_ulong(x11.XDefaultRootWindow(display))
    windows, count, unused = ctypes.POINTER(ctypes.c_ulong)(), ctypes.c_uint(), ctypes.c_ulong()
    x11.XQueryTree(display, root, ctypes.byref(unused), ctypes.byref(unused), ctypes.byref(windows), ctypes.byref(count))

    viewable, z_pixmap, all_planes = 2, 2, ctypes.c_ulong(-1)
    pixels = bytearray(width * height * 3)
    for window in map(ctypes.c_ulong, windows[:count.value]):
        about = XAttributes()
        if not x11.XGetWindowAttributes(display, window, ctypes.byref(about)) or about.map_state != viewable:
            continue
        left, top = max(about.x, 0), max(about.y, 0)
        wide, high = min(about.x + about.width, width) - left, min(about.y + about.height, height) - top
        if about.kind == 2 or wide <= 0 or high <= 0:
            continue
        image = x11.XGetImage(display, window, left - about.x, top - about.y, wide, high, all_planes, z_pixmap)
        if not image:
            continue

        stride = image.contents.stride
        data = ctypes.string_at(image.contents.data, stride * high)
        x11.XDestroyImage(image)
        for row in range(high):
            line = data[row * stride:row * stride + wide * 4]
            at = ((top + row) * width + left) * 3
            for channel in range(3):
                pixels[at + channel:at + wide * 3:3] = line[2 - channel::4]

    x11.XCloseDisplay(display)
    return Picture(width, height, bytes(pixels))


class Desktop:
    """An open desktop. As a context manager, one that is started on entry and stopped at the end:

        with Desktop.started("test", size=(1280, 800)) as desktop:
            program = desktop.run(["build/debug/app"])
            before = desktop.picture().array()
            desktop.use("click 640 400", "still")
            assert abs(desktop.picture().array() - before).mean() > 1
    """

    def __init__(self, name="main"):
        self.folder = BASE / name
        if not _is_open(self.folder):
            raise DesktopError(f"no desktop '{name}' is open (desktop.py start)")
        self.about = json.loads((self.folder / "desktop.json").read_text())
        self.env = self.about["env"]
        self._hand = self._bus = None

    @classmethod
    def started(cls, name="main", size=(1920, 1080), scale=1.0, software=False, limit=60):
        """Opens a desktop that ends by itself after `limit` minutes."""
        folder = BASE / name
        if _is_open(folder):
            raise DesktopError(f"desktop '{name}' is open already (desktop.py stop)")

        has_gpu = any(pathlib.Path("/dev/dri").glob("renderD*"))
        shutil.rmtree(folder, ignore_errors=True)
        for part in ("home", "config", "cache", "data", "run", "logs"):
            (folder / part).mkdir(parents=True, mode=0o700)
        (folder / "config/kdeglobals").write_text("[KDE]\nAnimationDurationFactor=0\n")
        with contextlib.suppress(FileExistsError):
            os.mkdir("/tmp/.X11-unix")
            os.chmod("/tmp/.X11-unix", 0o1777)

        keeper = shlex.join([sys.executable, os.path.realpath(__file__), "keep", str(folder)])
        command = [
            "timeout", "--kill-after=3", f"{limit}m", "dbus-run-session", "--",
            "kwin_wayland", "--virtual", "--xwayland", "--socket", f"gui-{name}",
            "--width", str(size[0]), "--height", str(size[1]), "--scale", str(scale),
            "--no-lockscreen", "--no-global-shortcuts", "--exit-with-session", keeper,
        ]
        with open(folder / "logs/kwin.log", "w") as log:
            process = subprocess.Popen(command, env=cls._clean_environment(folder, software or not has_gpu), stdin=subprocess.DEVNULL,
                                       stdout=log, stderr=log, start_new_session=True, preexec_fn=_no_core_dumps)

        deadline = time.monotonic() + 20
        while not (folder / "env.json").exists():
            if process.poll() is not None or time.monotonic() > deadline:
                process.terminate()
                raise DesktopError(f"KWin did not start, see {folder}/logs/kwin.log")
            time.sleep(0.05)

        env = json.loads((folder / "env.json").read_text())
        if not has_gpu:
            env |= {"QT_QPA_PLATFORM": "xcb", "GDK_BACKEND": "x11", "SDL_VIDEODRIVER": "x11"}
        about = {"pid": process.pid, "size": size, "has_gpu": has_gpu, "env": env}
        (folder / "desktop.json").write_text(json.dumps(about))
        return cls(name)

    @staticmethod
    def _clean_environment(folder, software):
        """Nothing that names the author's desktop, and settings that nobody else uses."""
        kept = ("PATH", "USER", "LOGNAME", "SHELL", "LD_LIBRARY_PATH")
        env = {name: os.environ[name] for name in kept if name in os.environ}
        env |= {
            "LANG": "C.UTF-8", "HOME": f"{folder}/home", "XDG_RUNTIME_DIR": f"{folder}/run",
            "XDG_CONFIG_HOME": f"{folder}/config", "XDG_CACHE_HOME": f"{folder}/cache", "XDG_DATA_HOME": f"{folder}/data",
            "XDG_SESSION_TYPE": "wayland", "XDG_CURRENT_DESKTOP": "KDE", "NO_AT_BRIDGE": "1",
            "KWIN_WAYLAND_NO_PERMISSION_CHECKS": "1", "KWIN_SCREENSHOT_NO_PERMISSION_CHECKS": "1",
        }
        if software:
            env |= {"LIBGL_ALWAYS_SOFTWARE": "1", "__EGL_VENDOR_LIBRARY_FILENAMES": MESA, "__GLX_VENDOR_LIBRARY_NAME": "mesa"}
        return env

    def __enter__(self):
        return self

    def __exit__(self, *_):
        self.stop()

    def stop(self):
        """Ends the programs, then the desktop."""
        for pid in self._programs():
            with contextlib.suppress(ProcessLookupError):
                os.killpg(pid, signal.SIGTERM)

        group = self.about["pid"]
        for number in (signal.SIGTERM, signal.SIGKILL):
            with contextlib.suppress(ProcessLookupError):
                os.killpg(group, number)
            deadline = time.monotonic() + 5
            while _is_group_running(group) and time.monotonic() < deadline:
                time.sleep(0.02)
        (self.folder / "desktop.json").unlink(missing_ok=True)

    def run(self, command, env=None, wait=15.0):
        """Starts a program, waits for its first window, and returns the Popen; its output goes to `log`.
        With `wait` 0 it does not wait. The program can be attached to with gdb."""
        known = {window["id"] for window in self.windows()}
        log = self.folder / "logs" / f"{pathlib.Path(command[0]).name}.log"
        with open(log, "w") as file:
            program = subprocess.Popen(command, env=self.env | (env or {}), stdin=subprocess.DEVNULL, stdout=file,
                                       stderr=file, start_new_session=True, preexec_fn=_debuggable)
        program.log = log
        with open(self.folder / "programs", "a") as file:
            file.write(f"{program.pid}\n")

        deadline = time.monotonic() + wait
        while wait and not any(window["id"] not in known for window in self.windows()):
            if program.poll() is not None:
                raise DesktopError(f"the program ended with {program.returncode} before it had a window, see {log}\n{_tail(log)}")
            if time.monotonic() > deadline:
                raise DesktopError(f"no window after {wait:g} s; the program (pid {program.pid}) still runs, see {log}\n{_tail(log)}")
            time.sleep(0.05)
        return program

    def windows(self):
        """Title, pid and the place of the content (without the frame) of every window, the topmost last."""
        return self._kwin().script("""
            give(workspace.stackingOrder.filter(w => w.normalWindow || w.dialog || w.popupWindow).map(w => ({
                id: String(w.internalId), title: w.caption, pid: w.pid, active: w.active, minimized: w.minimized,
                x: w.clientGeometry.x, y: w.clientGeometry.y, width: w.clientGeometry.width, height: w.clientGeometry.height,
            })));""")

    def picture(self):
        """The whole screen. Without a GPU KWin crashes on a screenshot; then it is put together from the
        content of the X11 windows, without their frames."""
        if self.about["has_gpu"]:
            return Picture(*self._kwin().screenshot())
        return x11_picture(self.env['DISPLAY'], *self.about['size'])

    def wait_until(self, condition, seconds=5.0):
        """Asks again and again; returns the first true answer, or fails."""
        deadline = time.monotonic() + seconds
        while not (answer := condition()):
            if time.monotonic() > deadline:
                raise DesktopError(f"did not happen within {seconds:g} s")
            time.sleep(0.03)
        return answer

    def use(self, *steps):
        """Takes steps as described in STEPS."""
        for step in steps:
            word, _, rest = step.strip().partition(" ")
            if not word or word.startswith("#"):
                continue
            action = getattr(self, f"_do_{word}", None)
            try:
                if action:
                    action(*([rest] if word in ("type", "shot") else shlex.split(rest)))
                elif word in self.WINDOW_ACTIONS:
                    self._change_window(self.WINDOW_ACTIONS[word], rest)
                else:
                    raise DesktopError("unknown (desktop.py use --help)")
            except (TypeError, ValueError, KeyError) as error:
                raise DesktopError(f"step '{step}': {error}") from None
            except DesktopError as error:
                raise DesktopError(f"step '{step}': {error}") from None

    def let_go(self):
        """Closes the connections; KWin releases what is still held."""
        if self._hand:
            self._hand.close()
        if self._bus:
            self._bus.close()
        self._hand = self._bus = None

    WINDOW_ACTIONS = {
        "maximize": "w.setMaximize(true, true)",
        "fullscreen": "w.fullScreen = true",
        "minimize": "w.minimized = true",
        "restore": "w.minimized = false; w.fullScreen = false; w.setMaximize(false, false); workspace.activeWindow = w",
        "activate": "w.minimized = false; workspace.activeWindow = w",
        "close": "w.closeWindow()",
    }

    def _hands(self):
        if not self._hand:
            self._hand = Hand(pathlib.Path(self.env["XDG_RUNTIME_DIR"]) / self.env["WAYLAND_DISPLAY"])
        return self._hand

    def _kwin(self):
        if not self._bus:
            self._bus = Bus(self.env["DBUS_SESSION_BUS_ADDRESS"])
        return self._bus

    def _programs(self):
        """The programs that were started here and still run."""
        file = self.folder / "programs"
        pids = map(int, file.read_text().split()) if file.exists() else []
        return [pid for pid in pids if _is_running(pid) and _is_inside(pid, self.folder)]

    def _pass(self, milliseconds):
        """Lets KWin handle the input, and the program a few frames."""
        self._hands().sync()
        time.sleep(milliseconds / 1000)

    def _change_window(self, action, title):
        found = self._kwin().script(f"""
            const title = {json.dumps(title)};
            const all = workspace.stackingOrder.filter(w => w.normalWindow || w.dialog);
            const w = title ? all.filter(w => w.caption.includes(title)).pop() : workspace.activeWindow || all.pop();
            if (w) {{ {action}; }}
            give(Boolean(w));""")
        if not found:
            raise DesktopError("no such window")
        time.sleep(0.15)

    def _do_resize(self, width, height, *title):
        size = f"width: {int(width)} + w.frameGeometry.width - w.clientGeometry.width, " \
               f"height: {int(height)} + w.frameGeometry.height - w.clientGeometry.height"
        self._change_window(f"w.setMaximize(false, false); w.frameGeometry = {{x: w.x, y: w.y, {size}}}", " ".join(title))

    def _do_move(self, x, y):
        self._hands().move(float(x), float(y))
        self._pass(40)

    def _do_press(self, button="left"):
        self._hands().button(button, True)
        self._pass(40)

    def _do_release(self, button="left"):
        self._hands().button(button, False)
        self._pass(40)

    def _do_click(self, x, y, button="left"):
        self._do_move(x, y)
        self._do_press(button)
        self._do_release(button)

    def _do_double(self, x, y):
        self._do_click(x, y)
        self._do_press()
        self._do_release()

    def _do_drag(self, x, y, to_x, to_y, milliseconds=300):
        x, y, to_x, to_y = map(float, (x, y, to_x, to_y))
        count = max(int(milliseconds) // 8, 1)
        self._do_move(x, y)
        self._do_press()
        for step in range(1, count + 1):
            self._hands().move(x + (to_x - x) * step / count, y + (to_y - y) * step / count)
            self._pass(8)
        self._pass(40)
        self._do_release()

    def _do_scroll(self, notches):
        notches = float(notches)
        for _ in range(max(round(abs(notches)), 1)):
            self._hands().scroll(notches / max(round(abs(notches)), 1))
            self._pass(30)

    def _do_hold(self, names, milliseconds):
        codes = [self._code_of(name) for name in names.lower().split("+")]
        for code in codes:
            self._hands().key(code, True)
        self._pass(float(milliseconds))
        for code in reversed(codes):
            self._hands().key(code, False)
        self._pass(30)

    def _do_key(self, names):
        self._do_hold(names, 40)

    def _do_type(self, text):
        for character in text:
            if character not in CHARACTERS:
                raise DesktopError(f"no key for '{character}'")
            code, shifted = CHARACTERS[character]
            if shifted:
                self._hands().key(MODIFIERS["shift"], True)
            self._hands().key(code, True)
            self._hands().key(code, False)
            if shifted:
                self._hands().key(MODIFIERS["shift"], False)
            self._pass(12)
        self._pass(40)

    def _do_wait(self, milliseconds):
        time.sleep(float(milliseconds) / 1000)

    def _do_still(self, milliseconds=5000):
        """Until three pictures in a row are the same."""
        last, same = None, 0

        def rests():
            nonlocal last, same
            now = self.picture().pixels
            same = same + 1 if now == last else 0
            last = now
            time.sleep(0.07)
            return same >= 2

        self.wait_until(rests, float(milliseconds) / 1000)

    def _do_shot(self, path):
        self.picture().save(path)

    @staticmethod
    def _code_of(name):
        if name in KEYS:
            return KEYS[name]
        if name in CHARACTERS:
            return CHARACTERS[name][0]
        raise DesktopError(f"no key '{name}'")


def _no_core_dumps():
    """A crash would otherwise go to the host's handler, which is slow and tells the author's desktop."""
    resource.setrlimit(resource.RLIMIT_CORE, (0, 0))


def _debuggable():
    """Lets any process of the user attach a debugger, which the kernel allows only for children."""
    _no_core_dumps()
    pr_set_ptracer, any_process = 0x59616D61, ctypes.c_ulong(-1)
    ctypes.CDLL(None).prctl(pr_set_ptracer, any_process, 0, 0, 0)


def _is_running(pid):
    try:
        return pathlib.Path(f"/proc/{pid}/stat").read_text().rsplit(")", 1)[1].split()[0] != "Z"
    except OSError:
        return False


def _is_group_running(group):
    """Whether a process of the group is left, other than one that has ended and waits to be collected."""
    for file in pathlib.Path("/proc").glob("[0-9]*/stat"):
        with contextlib.suppress(OSError):
            state, _, its_group = file.read_text().rsplit(")", 1)[1].split()[:3]
            if int(its_group) == group and state != "Z":
                return True
    return False


def _is_open(folder):
    try:
        return _is_running(json.loads((folder / "desktop.json").read_text())["pid"])
    except (OSError, ValueError):
        return False


def _is_inside(pid, folder):
    """Whether it was started on this desktop, as a pid may have been given to another process since."""
    try:
        return f"XDG_RUNTIME_DIR={folder}/run".encode() in pathlib.Path(f"/proc/{pid}/environ").read_bytes().split(b"\0")
    except OSError:
        return False


def _tail(log, lines=15):
    return "\n".join(log.read_text(errors="replace").splitlines()[-lines:])


def _keep(folder):
    """Runs as KWin's session: hands out its environment and keeps it open."""
    target = pathlib.Path(folder) / "env.json"
    draft = target.with_suffix(".new")
    draft.write_text(json.dumps(dict(os.environ)))
    draft.rename(target)
    signal.pause()


def _size(text):
    width, _, height = text.partition("x")
    return int(width), int(height)


def _parse(args):
    parser = argparse.ArgumentParser(description=__doc__.split("@author")[0], formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="command", required=True, metavar="COMMAND")

    def add(name, text, **options):
        command = commands.add_parser(name, help=text, description=text, formatter_class=argparse.RawDescriptionHelpFormatter, **options)
        command.add_argument("--name", default="main", help="of the desktop (main)")
        return command

    start = add("start", "open a desktop")
    start.add_argument("--size", type=_size, default=(1920, 1080), metavar="WxH", help="of the screen (1920x1080)")
    start.add_argument("--scale", type=float, default=1.0, help="of the screen (1)")
    start.add_argument("--software", action="store_true", help="draw with Mesa's software renderer; the default without a GPU")
    start.add_argument("--limit", type=int, default=60, metavar="MINUTES", help="after which it ends by itself (60)")

    run = add("run", "start a program and wait for its window")
    run.add_argument("--env", action="append", default=[], metavar="NAME=VALUE", help="for the program; repeatable")
    run.add_argument("--wait", type=float, default=15.0, metavar="SECONDS", help="for the window; 0: not at all (15)")
    run.add_argument("program", nargs=argparse.REMAINDER, metavar="PROGRAM [ARGS...]")

    use = add("use", "use mouse, keyboard and windows, take screenshots", epilog=STEPS)
    use.add_argument("steps", nargs="*", metavar="STEP", help="one argument each; from stdin if there are none")

    add("windows", "list the windows: pid, place and size of the content, title")
    add("env", "print the environment as export lines, to start other tools on the desktop")
    add("stop", "end the programs and the desktop")
    return parser.parse_args(args)


def _print_windows(desktop):
    for window in desktop.windows():
        state = " active" * window["active"] + " minimized" * window["minimized"]
        place = f"{window['width']:g}x{window['height']:g} at {window['x']:g},{window['y']:g}"
        print(f"{window['pid']}  {place}  {window['title']}{'  (' + state.strip() + ')' if state else ''}")


def main(args):
    args = _parse(args)

    if args.command == "start":
        desktop = Desktop.started(args.name, args.size, args.scale, args.software, args.limit)
        print(f"open: DISPLAY={desktop.env.get('DISPLAY')} WAYLAND_DISPLAY={desktop.env['WAYLAND_DISPLAY']}, logs in {desktop.folder}/logs")
        return

    desktop = Desktop(args.name)
    if args.command == "run":
        command = args.program[1:] if args.program[:1] == ["--"] else args.program
        if not command:
            raise DesktopError("no program given")
        program = desktop.run(command, dict(pair.split("=", 1) for pair in args.env), args.wait)
        print(f"pid {program.pid}, output in {program.log}")
        _print_windows(desktop)
    elif args.command == "use":
        try:
            desktop.use(*(args.steps or sys.stdin))
        finally:
            desktop.let_go()
    elif args.command == "windows":
        _print_windows(desktop)
    elif args.command == "env":
        for name, value in desktop.env.items():
            print(f"export {name}={shlex.quote(value)}")
    elif args.command == "stop":
        desktop.stop()


if __name__ == "__main__":
    if sys.argv[1:2] == ["keep"]:
        _keep(sys.argv[2])
    try:
        main(sys.argv[1:])
    except (DesktopError, OSError, RuntimeError) as error:
        print(f"error: {error}", file=sys.stderr)
        sys.exit(1)
