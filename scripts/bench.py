#!/usr/bin/env python3
"""What a frame costs at fixed spots of the world (tests/bench.gd, doc/performance.md).

  scripts/bench.py cpu [spot …]        # script time headless: per physics tick, per frame
  scripts/bench.py profile [spot …]    # the GDScript functions behind it, by their own time
  scripts/bench.py gl [spot …]         # processor time of a frame with drawing (OpenGL calls that draw nothing)
  scripts/bench.py web [spot …]        # the test export in headless Chromium as a phone: how long a frame keeps the page busy
  scripts/bench.py list                # the spots

Options: --path <project> (another checkout, e.g. a git worktree of HEAD), --areas split|all, --quality low|medium|high,
--size WxH, --repeat N (the best of N runs counts: the machine is shared), --top N (profile), --json <file>, --time H,
--season 0-3, --weather 0-5; web: --export <folder> (measure this export instead of making one), --pc.
A spot as "parts:park" (web, cpu) takes the frame apart: without scripts, HUD, shadows, people, plants, world.
Nothing else may run meanwhile (a gallery, tests): the times double.
"""
import argparse
import functools
import http.server
import json
import os
import re
import socket
import struct
import subprocess
import sys
import threading
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
SPOTS = re.findall(r'^\t"(\w+)": \{"at"', (ROOT / "tests/bench.gd").read_text(), re.M)


# --- Godot's remote debugger: only what the profiler needs -----------------------------------------

def decode(b: bytes, i: int = 0):
    """One Variant of Godot's binary serialization; returns the value and the next position."""
    head, = struct.unpack_from("<I", b, i)
    kind, wide = head & 0xFF, bool(head & (1 << 16))
    i += 4
    if kind == 0:
        return None, i
    if kind == 1:
        return bool(struct.unpack_from("<I", b, i)[0]), i + 4
    if kind == 2:
        return (struct.unpack_from("<q", b, i)[0], i + 8) if wide else (struct.unpack_from("<i", b, i)[0], i + 4)
    if kind == 3:
        return (struct.unpack_from("<d", b, i)[0], i + 8) if wide else (struct.unpack_from("<f", b, i)[0], i + 4)
    if kind in (4, 21):
        n, = struct.unpack_from("<I", b, i)
        i += 4
        return b[i:i + n].decode("utf-8", "replace"), i + (n + 3) // 4 * 4
    if kind == 28:
        n = struct.unpack_from("<I", b, i)[0] & 0x7FFFFFFF
        i += 4
        out = []
        for _ in range(n):
            v, i = decode(b, i)
            out.append(v)
        return out, i
    if kind == 34:
        n, = struct.unpack_from("<I", b, i)
        i += 4
        out = []
        for _ in range(n):
            m, = struct.unpack_from("<I", b, i)
            i += 4
            out.append(b[i:i + m].decode("utf-8", "replace").rstrip("\0"))
            i += (m + 3) // 4 * 4
        return out, i
    raise ValueError(f"variant type {kind}")


class Debugger(threading.Thread):
    """Listens like the editor and adds up what the profiler sends every frame (servers:profile_frame)."""

    def __init__(self):
        super().__init__(daemon=True)
        self.sock = socket.create_server(("127.0.0.1", 0))
        self.port = self.sock.getsockname()[1]
        self.names, self.totals = {}, {}     # spot -> function -> [calls, own time, time with callees]
        self.spot = ""

    def run(self):
        c, _ = self.sock.accept()
        buf = b""
        while True:
            data = c.recv(1 << 20)
            if not data:
                return
            buf += data
            while len(buf) >= 4:
                n, = struct.unpack_from("<I", buf)
                if len(buf) < n + 4:
                    break
                try:
                    self.take(decode(buf[4:4 + n])[0])
                except (ValueError, struct.error):
                    pass
                buf = buf[4 + n:]

    def take(self, msg):
        what, _, data = msg
        if what == "bench:spot":
            self.spot = data[0]
        elif what == "servers:function_signature":
            self.names[data[1]] = data[0]
        elif what == "servers:profile_frame":
            i = 7
            for _ in range(data[6]):
                i += 2 + data[i + 1]
            into = self.totals.setdefault(self.spot, {})
            for k in range(i + 1, i + 1 + data[i], 5):
                sig, calls, own, whole, _ = data[k:k + 5]
                row = into.setdefault(self.names.get(sig, str(sig)), [0, 0.0, 0.0])
                row[0] += calls
                row[1] += own
                row[2] += whole


# --- Runs ------------------------------------------------------------------------------------------

def game(a, spots, extra=(), headless=True, env=None, engine=()):
    cmd = [str(ROOT / "scripts/godot.sh"), "--path", a.path, "--fixed-fps", "60", "--audio-driver", "Dummy", *engine]
    if headless:
        cmd.append("--headless")
    cmd += ["--", f"--bench={','.join(spots) or 'all'}", "--save=bench", "--seed=1", f"--time={a.time}", f"--season={a.season}",
            f"--weather={a.weather}", f"--areas={a.areas}", f"--quality={a.quality}", "--control=jens", *extra]
    p = subprocess.run(cmd, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace", timeout=3600)
    seen = set()
    for l in p.stdout.splitlines():
        if re.search(r"SCRIPT ERROR|SHADER ERROR|^ERROR", l) and l not in seen:
            seen.add(l)
            print("  " + l)
    rows = {}
    for l in p.stdout.splitlines():
        m = re.match(r"BENCH (\w+_\w+) (.*=.*)", l)
        if m:
            rows[m[1]] = {k: float(v) for k, v in (kv.split("=") for kv in m[2].split())}
    if not rows:
        print(p.stdout[-3000:])
        sys.exit("no measurements")
    return rows


def best(a, spots, **more):
    out = {}
    for _ in range(a.repeat):
        for k, r in game(a, spots, **more).items():
            if k not in out or r["frame_ms"] < out[k]["frame_ms"]:
                out[k] = r
    return out


def table(rows, cols):
    print(f"{'':18}" + "".join(f"{c:>18}" for c in cols))
    for k, r in rows.items():
        print(f"{k:18}" + "".join(f"{r[c]:18.3f}" if r[c] % 1 else f"{int(r[c]):18d}" for c in cols))
    print(f"{'mean':18}" + "".join(f"{sum(r[c] for r in rows.values()) / len(rows):18.3f}" for c in cols))


def display() -> dict:
    """The gallery's virtual display with Mesa's software OpenGL ES, told to draw nothing: calls cost what they cost."""
    import gallery
    gallery.setup()
    gallery.RUN.mkdir(parents=True, exist_ok=True)
    if not gallery.alive("xvfb"):
        p = subprocess.Popen(["Xvfb", gallery.DISPLAY, "-screen", "0", "2560x1440x24", "-nolisten", "tcp"], env=gallery.env(),
                             stdout=(gallery.RUN / "xvfb.log").open("w"), stderr=subprocess.STDOUT, start_new_session=True)
        (gallery.RUN / "xvfb.pid").write_text(str(p.pid))
        time.sleep(1.5)
    return gallery.env() | {"GALLIUM_NOOP": "1"}


class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass


def browser(a, spots):
    """The page in headless Chromium, its draw calls doing nothing (tests/web/bench.cjs)."""
    folder = a.export
    if not folder:
        subprocess.run([str(ROOT / "scripts/export.sh"), "webtests"], check=True, stdout=subprocess.DEVNULL, env=os.environ | {"RELEASE": "1"})
        folder = str(ROOT / "build/web-tests")
    tools = Path(os.environ.get("GODOT_TOOLS", Path.home() / ".local/opt/godot-park")) / "web-test"
    if not (tools / "node_modules/playwright").is_dir():
        sys.exit("no browser yet: scripts/web_test.sh title installs it")
    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Quiet, directory=folder))
    threading.Thread(target=server.serve_forever, daemon=True).start()
    q = f"bench={','.join(spots) or 'all'}&save=bench&seed=1&time={a.time}&season={a.season}&weather={a.weather}&areas={a.areas}&quality={a.quality}&control=jens"
    p = subprocess.run(["node", str(ROOT / "tests/web/bench.cjs"), str(tools / "node_modules"), f"http://127.0.0.1:{server.server_port}/index.html?{q}",
                        "pc" if a.pc else "phone"], stdout=subprocess.PIPE, text=True, timeout=3600,
                       env=os.environ | {"PLAYWRIGHT_BROWSERS_PATH": str(tools / "browsers"), "LD_LIBRARY_PATH": str(tools / "libroot/usr/lib/x86_64-linux-gnu")})
    rows = {}
    for l in p.stdout.splitlines():
        m = re.match(r"BENCH (\w+_\w+) (.*=.*)", l)
        if m:
            rows[m[1]] = {k: float(v) for k, v in (kv.split("=") for kv in m[2].split())}
        elif not l.startswith("BENCH"):
            print("  " + l)      # loading times, errors
    if not rows:
        sys.exit("no measurements")
    return rows


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("command", choices=["cpu", "profile", "gl", "web", "list"])
    ap.add_argument("spots", nargs="*")
    ap.add_argument("--path", default=str(ROOT))
    ap.add_argument("--areas", default="split")
    ap.add_argument("--quality", default="medium")
    ap.add_argument("--size", default="1733x800")
    ap.add_argument("--repeat", type=int, default=1)
    ap.add_argument("--top", type=int, default=45)
    ap.add_argument("--time", default="14")
    ap.add_argument("--season", default="1")
    ap.add_argument("--weather", default="0")
    ap.add_argument("--json")
    ap.add_argument("--export")
    ap.add_argument("--pc", action="store_true")
    a = ap.parse_args()
    if a.command == "list":
        print("\n".join(SPOTS))
        return
    if a.command == "cpu":
        rows = best(a, a.spots)
        table(rows, ["tick_ms", "frame_script_ms", "frame_ms", "worst_tick_ms", "actors"])
    elif a.command == "web":
        rows = browser(a, a.spots)
        table(rows, ["busy_ms", "longest_ms", "tick_ms", "frame_script_ms", "gl_draws", "triangles"])
    elif a.command == "gl":
        rows = best(a, a.spots, headless=False, env=display(), engine=["--rendering-method", "gl_compatibility", "--resolution", a.size])
        table(rows, ["tick_ms", "frame_script_ms", "frame_ms", "draws", "objects", "triangles"])
    else:
        d = Debugger()
        d.start()
        rows = game(a, a.spots, engine=["--remote-debug", f"tcp://127.0.0.1:{d.port}"])
        for spot, total in d.totals.items():
            frames = rows.get(spot, {}).get("frames", 240)
            print(f"\n== {spot}: own time per frame (ms), calls per frame, with callees; all {sum(r[1] for r in total.values()) * 1000 / frames:.3f} ms")
            for name, (calls, own, whole) in sorted(total.items(), key=lambda r: -r[1][1])[:a.top]:
                print(f"{own * 1000 / frames:9.4f} {calls / frames:9.1f} {whole * 1000 / frames:9.4f}  {name.replace('res://src/', '')}")
    if a.json:
        Path(a.json).write_text(json.dumps(rows, indent=1))


if __name__ == "__main__":
    main()
