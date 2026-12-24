#!/usr/bin/env python3
"""Fast native screenshots: the game stays open on a virtual display (Xvfb with Mesa's software
OpenGL ES, installed without root) and takes pictures on request (tests/gallery.gd). A look at
another season, hour, camera or a changed shader costs seconds; changed GDScript needs a restart.

  scripts/gallery.py start                 # start the display and the game (~25 s)
  scripts/gallery.py take pond meadow@winter@t16   # single pictures -> build/gallery/<name>.png
  scripts/gallery.py seasons pond          # the four seasons of a view on one sheet
  scripts/gallery.py sheet name view@… …   # any views on one sheet (--cols 3 --scale 0.4)
  scripts/gallery.py run exp.gd pond       # func run(game) of a script, then pictures (experiments)
  scripts/gallery.py profile pond          # what each part of the world costs in a view
  scripts/gallery.py film burg_rings       # a minigame played by tests/game_players.gd, as a sheet of pictures
      (--every 0.6 --count 12 --from 0.5 --cols 3, winter|t21|w3|jens@… after an @, --idle: nobody plays)
  scripts/gallery.py stop
  scripts/gallery.py views                 # list the views

Modifiers after a view: spring|summer|autumn|winter, t<hour>, w<weather 0-5>, p<season progress
0-1>, q<low|medium|high>, s<W>x<H>, ui, z<zoom>, turn<degrees>, f<frames>.
Every `take` reloads the shaders from disk. The browser (scripts/web_test.sh) stays the reference
for WebGL 2; both run OpenGL ES 3 shaders.
"""
import argparse
import json
import os
import re
import shutil
import signal
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TOOLS = Path(os.environ.get("GODOT_TOOLS", Path.home() / ".local/opt/godot-park"))
XGL = TOOLS / "xgl"
OUT = ROOT / "build/gallery"
RUN = OUT / ".run"
REQUEST = RUN / "request.json"
DISPLAY = ":77"
PACKAGES = """xvfb x11-xkb-utils libgl1-mesa-dri mesa-libgallium libglx-mesa0 libegl-mesa0 libegl1
libgles2 libglvnd0 libglx0 libgl1 libopengl0 libgbm1 libllvm20 libxfont2 libfontenc1 libpixman-1-0
libxkbfile1 libxmu6 libxt6t64 libsm6 libice6 libxcvt0 libunwind8 libdrm2 libxshmfence1 libxcb-glx0
libxcb-dri2-0 libxcb-dri3-0 libxcb-present0 libxcb-randr0 libxcb-shm0 libxcb-sync1 libxcb-xfixes0
libxxf86vm1 libx11-xcb1 libxcursor1 libxinerama1 libxext6 libxi6 libxrandr2 libxrender1 libxfixes3
libx11-6 libxcb1 libxau6 libxdmcp6 libdrm-amdgpu1 libdrm-radeon1 libdrm-intel1 libpciaccess0
libsensors5 libelf1t64 libfontconfig1 libfreetype6 libexpat1 libpng16-16t64 libwayland-client0
libwayland-server0 libwayland-egl1 libwayland-cursor0 libaudit1 libcap-ng0 libselinux1 libbsd0
libmd0 libedit2 libxml2 libz3-4 libxkbcommon0 libasound2t64 libxss1 libvulkan1""".split()

SEASONS = {"spring": 0, "summer": 1, "autumn": 2, "winter": 3}

# A view is a camera [x, y, z, tx, ty, tz] with heights above the ground, or an actor standing at
# `at` facing `yaw` degrees, seen as in play.
VIEWS = json.loads((ROOT / "tests/gallery_views.json").read_text()) if (ROOT / "tests/gallery_views.json").exists() else {}


def setup() -> None:
    if (XGL / "root/usr/bin/Xvfb").exists():
        return
    print("==> Install Xvfb and Mesa (no root)")
    debs = XGL / "debs"
    debs.mkdir(parents=True, exist_ok=True)
    subprocess.run(["apt-get", "download", *PACKAGES], cwd=debs, check=False, stdout=subprocess.DEVNULL)
    for deb in debs.glob("*.deb"):
        subprocess.run(["dpkg-deb", "-x", deb, XGL / "root"], check=True)
    shutil.rmtree(debs)
    # Xvfb starts /usr/bin/xkbcomp; with an empty directory name it finds ours through PATH.
    xvfb = XGL / "root/usr/bin/Xvfb"
    data = bytearray(xvfb.read_bytes())
    hits = [m.start() for m in re.finditer(rb"\x00/usr/bin\x00", bytes(data))]
    if len(hits) == 1:
        data[hits[0] + 1] = 0
        xvfb.write_bytes(data)


def env() -> dict:
    r = XGL / "root"
    lib = r / "usr/lib/x86_64-linux-gnu"
    e = dict(os.environ)
    e.update(LD_LIBRARY_PATH=f"{lib}:{e.get('LD_LIBRARY_PATH', '')}", PATH=f"{r}/usr/bin:{e['PATH']}", DISPLAY=DISPLAY,
             LIBGL_DRIVERS_PATH=str(lib / "dri"), __EGL_VENDOR_LIBRARY_DIRS=str(r / "usr/share/glvnd/egl_vendor.d"),
             GALLIUM_DRIVER="llvmpipe", LIBGL_ALWAYS_SOFTWARE="1", GODOT_MEM=e.get("GODOT_MEM", "3G"))
    return e


def alive(name: str) -> bool:
    try:
        pid = int((RUN / f"{name}.pid").read_text())
        os.kill(pid, 0)
        return True
    except (OSError, ValueError):
        return False


def start(extra: list) -> None:
    setup()
    # New classes (class_name) are only known after an import.
    cache = ROOT / ".godot/global_script_class_cache.cfg"
    known = cache.read_text() if cache.exists() else ""
    names = {m for d in ("src", "tests") for f in (ROOT / d).rglob("*.gd") for m in re.findall(r"^class_name (\w+)", f.read_text(), re.M)}
    if any(f'"{n}"' not in known for n in names):
        print("==> Import (a new class)")
        subprocess.run([str(ROOT / "scripts/godot.sh"), "--headless", "--path", str(ROOT), "--import"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    RUN.mkdir(parents=True, exist_ok=True)
    if not alive("xvfb"):
        p = subprocess.Popen(["Xvfb", DISPLAY, "-screen", "0", "1920x1080x24", "-nolisten", "tcp"], env=env(),
                             stdout=(RUN / "xvfb.log").open("w"), stderr=subprocess.STDOUT, start_new_session=True)
        (RUN / "xvfb.pid").write_text(str(p.pid))
        time.sleep(1.5)
    stop_game()
    for f in (REQUEST, Path(str(REQUEST) + ".done")):
        f.unlink(missing_ok=True)
    log = RUN / "game.log"
    cmd = [str(ROOT / "scripts/godot.sh"), "--path", str(ROOT), "--audio-driver", "Dummy", "--rendering-method", "gl_compatibility",
           "--fixed-fps", "30", "--", f"--gallery={REQUEST}", "--save=gallery", "--seed=1", "--time=11", "--season=1", "--weather=0", "--areas=all", *extra]
    t0 = time.time()
    p = subprocess.Popen(cmd, env=env(), stdout=log.open("w"), stderr=subprocess.STDOUT, start_new_session=True)
    (RUN / "game.pid").write_text(str(p.pid))
    while time.time() - t0 < 240:
        text = log.read_text(errors="replace")
        if "GALLERY READY" in text:
            print(f"ready in {time.time() - t0:.0f} s")
            show_errors(0)
            return
        if p.poll() is not None:
            print(text[-3000:])
            sys.exit("the game ended")
        if "Failed to load script" in text and time.time() - t0 > 15:
            break
        time.sleep(0.3)
    show_errors(0)
    stop_game()
    sys.exit("the game did not start")


def stop_game() -> None:
    if alive("game"):
        pid = int((RUN / "game.pid").read_text())
        os.killpg(pid, signal.SIGTERM)
        for _ in range(40):
            if not alive("game"):
                break
            time.sleep(0.1)


def stop() -> None:
    stop_game()
    if alive("xvfb"):
        os.kill(int((RUN / "xvfb.pid").read_text()), signal.SIGTERM)


def show_errors(offset: int) -> int:
    """Prints the log's new errors (each once, at most 25) and the gallery's own lines."""
    text = (RUN / "game.log").read_text(errors="replace")
    lines = text[offset:].splitlines()
    seen = set()
    for i, l in enumerate(lines):
        if re.match(r"GALLERY (?!READY)", l):
            print(l)
        elif re.search(r"SHADER ERROR|SCRIPT ERROR|^ERROR", l) and "Failed to compile depended" not in l:
            block = "\n".join(lines[i:i + (3 if "SHADER" in l else 2)])
            if block not in seen and len(seen) < 25:
                seen.add(block)
                print(block)
    return len(text)


def parse(spec: str) -> dict:
    parts = spec.split("@")
    base = VIEWS.get(parts[0])
    if base is None:
        sys.exit(f"unknown view {parts[0]} (scripts/gallery.py views)")
    shot = dict(base)
    shot.pop("doc", None)
    shot.setdefault("season", 1)
    shot.setdefault("ground", True)
    shot["name"] = "_".join(p.replace(".", "") for p in parts)
    for m in parts[1:]:
        if m in SEASONS:
            shot["season"] = SEASONS[m]
        elif m == "ui":
            shot["ui"] = True
        elif m.startswith("turn"):
            shot["turn"] = float(m[4:])
        elif re.fullmatch(r"s\d+x\d+", m):
            shot["size"] = [int(v) for v in m[1:].split("x")]
        elif m[0] in "twpqzf":
            key = {"t": "time", "w": "weather", "p": "progress", "q": "quality", "z": "zoom", "f": "frames"}[m[0]]
            shot[key] = m[1:] if key == "quality" else (int(m[1:]) if key in ("weather", "frames") else float(m[1:]))
        else:
            sys.exit(f"unknown modifier {m} in {spec}")
    return shot


def request(shots: list, sheet: dict | None = None, reload: bool = True, timeout: float = 900, **more) -> None:
    if not alive("game"):
        start([])
    log = RUN / "game.log"
    offset = len(log.read_text(errors="replace"))
    rid = str(time.time())
    req = {"id": rid, "out": str(OUT), "reload": reload, "shots": shots, **more}
    if sheet:
        req["sheet"] = sheet
    tmp = Path(str(REQUEST) + ".tmp")
    tmp.write_text(json.dumps(req))
    tmp.rename(REQUEST)
    done = Path(str(REQUEST) + ".done")
    t0 = time.time()
    while time.time() - t0 < timeout:
        if done.exists() and done.read_text() == rid:
            show_errors(offset)
            print(f"{len(shots)} pictures in {time.time() - t0:.0f} s -> {OUT}")
            return
        if not alive("game"):
            print(log.read_text(errors="replace")[-3000:])
            sys.exit("the game ended")
        if re.search(r"SCRIPT ERROR(?!: Parse).*\n\s+at: (run|take|_take) \(res://tests/", log.read_text(errors="replace")[offset:]):
            show_errors(offset)
            stop_game()
            sys.exit("a script error in the gallery ended the request")
        time.sleep(0.1)
    show_errors(offset)
    sys.exit("timeout")


def film(spec: str, a: argparse.Namespace) -> dict:
    parts = spec.split("@")
    out = {"game": parts[0], "from": getattr(a, "from"), "every": a.every, "count": a.count, "cols": a.cols, "play": not a.idle, "full": a.full,
           "name": "_".join(p.replace(".", "") for p in parts)}
    for m in parts[1:]:
        if m in SEASONS:
            out["season"] = SEASONS[m]
        elif re.fullmatch(r"s\d+x\d+", m):
            out["size"] = [int(v) for v in m[1:].split("x")]
        elif re.fullmatch(r"t[\d.]+", m):
            out["time"] = float(m[1:])
        elif re.fullmatch(r"w\d", m):
            out["weather"] = int(m[1:])
        elif m in ("qlow", "qmedium", "qhigh"):
            out["quality"] = m[1:]
        elif m == "pc":
            out["touch"] = False
            out["size"] = [1280, 720]
        else:
            out["who"] = m
    return out


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("command", choices=["start", "stop", "take", "seasons", "sheet", "views", "profile", "run", "film"])
    ap.add_argument("args", nargs="*")
    ap.add_argument("--cols", type=int, default=0)
    ap.add_argument("--scale", type=float, default=0.5)
    ap.add_argument("--no-reload", action="store_true")
    ap.add_argument("--from", type=float, default=0.5)
    ap.add_argument("--every", type=float, default=0.6)
    ap.add_argument("--count", type=int, default=12)
    ap.add_argument("--idle", action="store_true")
    ap.add_argument("--full", action="store_true")     # film: every picture on its own, too
    a = ap.parse_args()
    a.cols = a.cols or (3 if a.command == "film" else 2)
    if a.command == "start":
        start(a.args)
    elif a.command == "stop":
        stop()
    elif a.command == "views":
        for k, v in VIEWS.items():
            print(f"{k:22} {v.get('doc', '')}")
    elif a.command == "take":
        request([parse(s) for s in a.args], reload=not a.no_reload)
    elif a.command == "run":
        request([parse(s) for s in a.args[1:]], reload=not a.no_reload, run=str(Path(a.args[0]).resolve()))
    elif a.command == "film":
        request([], films=[film(s, a) for s in a.args], reload=not a.no_reload, timeout=1800)
    elif a.command == "profile":
        for v in a.args:
            request([parse(v)], profile=True)
    elif a.command == "seasons":
        for v in a.args:
            shots = [parse(v + "@" + s) | {"save": False} for s in SEASONS]
            request(shots, {"name": v.replace("@", "_").replace(".", "") + "_seasons", "cols": a.cols, "scale": a.scale}, not a.no_reload)
    elif a.command == "sheet":
        request([parse(s) | {"save": False} for s in a.args[1:]], {"name": a.args[0], "cols": a.cols, "scale": a.scale}, not a.no_reload)


if __name__ == "__main__":
    main()
