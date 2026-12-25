#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.10"
# dependencies = ["numpy", "pillow", "scipy"]
# ///
"""Draws the game's textures (assets/textures) from code; nothing in them is downloaded.

  uv run tools/textures/make_textures.py [name ...]      # all, or some of: noise detail water litter plants flowers stones

Most of them hold data, not colours: the shaders tint them with the season's palette.
  noise    256²  tiling  R soft clouds of noise, G billows (clouds in the sky), B cells, A white noise
  detail   512²  tiling  brightness around 0.5: R grass, G pebbles, B forest soil, A plaster and stone
  water    256²  tiling  RG wave normals, B foam lace, A wave height
  litter   512²  tiling  fallen leaves: R brightness, G hue, B order (a leaf shows while order < amount), A cover
  plants  1024²  4 x 4 cells of twigs with leaves: R brightness, G hue, B blossom or wood, A cover (CELLS)
  flowers  512 x 128  4 x 1 ... colours of meadow flowers from the side (FLOWERS)
  stones   512²  tiling  16 x 16 stones in running bond (paving, walls): R tone, G hue and height of each stone, how far
           it is to its edges: B along the row, A across (0 at the joint, 1 in the middle)
"""
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

OUT = Path(__file__).resolve().parents[2] / "assets/textures"
CELLS = ["oak", "maple", "chestnut", "birch",
         "ovate", "blossom", "willow", "twig",
         "fir", "pine", "hedge", "fern",
         "far", "far_blossom", "flowering", "reed"]
FLOWERS = ["crocus", "daffodil", "tulip", "daisy", "poppy", "cornflower", "clover", "aster"]


# --- Noise ------------------------------------------------------------------------------------

def perlin(n: int, period: int, rng) -> np.ndarray:
    """Tiling gradient noise, about -0.7..0.7."""
    ang = rng.random((period, period)) * 2 * np.pi
    gx, gy = np.cos(ang), np.sin(ang)
    t = np.arange(n) * period / n
    x, y = np.meshgrid(t, t)
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - x0, y - y0
    u, v = fx * fx * fx * (fx * (fx * 6 - 15) + 10), fy * fy * fy * (fy * (fy * 6 - 15) + 10)

    def g(ix, iy, dx, dy):
        ix, iy = ix % period, iy % period
        return gx[iy, ix] * dx + gy[iy, ix] * dy

    a = g(x0, y0, fx, fy) * (1 - u) + g(x0 + 1, y0, fx - 1, fy) * u
    b = g(x0, y0 + 1, fx, fy - 1) * (1 - u) + g(x0 + 1, y0 + 1, fx - 1, fy - 1) * u
    return a * (1 - v) + b * v


def fbm(n: int, period: int, octaves: int, rng, gain=0.5, billow=False) -> np.ndarray:
    out, amp = np.zeros((n, n)), 1.0
    for _ in range(octaves):
        if period > n // 2:
            break
        p = perlin(n, period, rng)
        out += amp * (np.abs(p) * 2 - 0.4 if billow else p)
        amp *= gain
        period *= 2
    return out


def worley(n: int, cells: int, rng) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Tiling cell noise: distance to the nearest and second nearest point (in cells), cell id 0..1."""
    pts = rng.random((cells, cells, 2))
    ids = rng.random((cells, cells))
    t = np.arange(n) * cells / n
    x, y = np.meshgrid(t, t)
    cx, cy = np.floor(x).astype(int), np.floor(y).astype(int)
    f1, f2, best = np.full((n, n), 9.0), np.full((n, n), 9.0), np.zeros((n, n))
    for dy in range(-2, 3):
        for dx in range(-2, 3):
            ix, iy = cx + dx, cy + dy
            p = pts[iy % cells, ix % cells]
            d = np.hypot(ix + p[..., 0] - x, iy + p[..., 1] - y)
            nearer = d < f1
            f2 = np.where(nearer, f1, np.minimum(f2, d))
            best = np.where(nearer, ids[iy % cells, ix % cells], best)
            f1 = np.minimum(f1, d)
    return f1, f2, best


def norm(a: np.ndarray, lo=1.0, hi=99.0) -> np.ndarray:
    p0, p1 = np.percentile(a, [lo, hi])
    return np.clip((a - p0) / (p1 - p0), 0, 1)


def centre(a: np.ndarray, spread=0.18) -> np.ndarray:
    """Mean 0.5 with the given standard deviation: multiplies a colour without changing its average."""
    return np.clip(0.5 + (a - a.mean()) / a.std() * spread, 0, 1)


def save(name: str, *channels: np.ndarray) -> None:
    img = np.stack([np.clip(c, 0, 1) * 255 + 0.5 for c in channels], -1).astype(np.uint8)
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray(img).save(OUT / f"{name}.png", optimize=True)
    print(f"{name}.png {img.shape[1]}x{img.shape[0]} {(OUT / f'{name}.png').stat().st_size // 1024} KB")
    import_settings(name)


# What Godot has to do with the pictures: smaller copies for the distance (without them everything
# far away flickers and costs a phone twice the time), but no compression and no touching of the
# colours where the alpha is low, since the channels hold different data.
IMPORT = {"mipmaps/generate": "true", "process/fix_alpha_border": "false", "detect_3d/compress_to": "0"}


def import_settings(name: str) -> None:
    f = OUT / f"{name}.png.import"
    if not f.exists():
        print(f"  no {f.name} yet: run 'scripts/godot.sh --headless --path . --import', then this again")
        return
    lines = f.read_text().splitlines()
    f.write_text("\n".join(next((f"{k}={v}" for k, v in IMPORT.items() if ln.startswith(k + "=")), ln) for ln in lines) + "\n")


def make_noise() -> None:
    n, rng = 256, np.random.default_rng(1)
    soft = norm(fbm(n, 4, 6, rng, 0.5), 0.5, 99.5)
    f1, _, _ = worley(n, 6, rng)
    billow = norm(-fbm(n, 4, 5, rng, 0.52, billow=True) * 0.8 - f1 * 0.55, 1, 99.5)
    cells, _, _ = worley(n, 14, rng)
    save("noise", soft, billow, np.clip(cells, 0, 1), rng.random((n, n)))


# --- Ground details ---------------------------------------------------------------------------

def wrap_draw(n: int, margin: int, draw) -> np.ndarray:
    """Runs draw(ImageDraw, offset) for the nine copies, so shapes run over the edges."""
    img = Image.new("L", (n, n), 0)
    d = ImageDraw.Draw(img)
    for oy in (-n, 0, n):
        for ox in (-n, 0, n):
            draw(d, ox, oy)
    return np.asarray(img, dtype=float) / 255


def lit(height: np.ndarray, strength: float) -> np.ndarray:
    """Relief lit from the upper left."""
    gx = np.roll(height, -1, 1) - np.roll(height, 1, 1)
    gy = np.roll(height, -1, 0) - np.roll(height, 1, 0)
    return -(gx + gy) * strength


def make_detail() -> None:
    n, rng = 512, np.random.default_rng(2)
    # Grass seen from above: blades in tufts, later ones brighter (they lie on top).
    ss = 2
    img = Image.new("L", (n * ss, n * ss), 70)
    d = ImageDraw.Draw(img)
    count = 15000
    for i in range(count):
        k = i / count
        x, y = rng.random(2) * n * ss
        a = rng.random() * 2 * math.pi
        ln, w = rng.uniform(14, 34) * ss * 0.5, rng.uniform(1.6, 3.0) * ss * 0.5
        shade = int(np.clip(60 + 130 * k + rng.normal(0, 26), 20, 250))
        dx, dy = math.cos(a), math.sin(a)
        bend = rng.uniform(-0.35, 0.35)
        mx, my = x + dx * ln * 0.55 - dy * bend * ln * 0.4, y + dy * ln * 0.55 + dx * bend * ln * 0.4
        tx, ty = x + dx * ln, y + dy * ln
        poly = [(x - dy * w, y + dx * w), (mx - dy * w * 0.8, my + dx * w * 0.8), (tx, ty),
                (mx + dy * w * 0.8, my - dx * w * 0.8), (x + dy * w, y - dx * w)]
        for ox in (-n * ss, 0, n * ss):
            for oy in (-n * ss, 0, n * ss):
                if -40 * ss < x + ox < n * ss + 40 * ss and -40 * ss < y + oy < n * ss + 40 * ss:
                    d.polygon([(px + ox, py + oy) for px, py in poly], fill=shade)
    grass = np.asarray(img.resize((n, n), Image.BOX), dtype=float) / 255
    grass = centre(grass - ndimage.gaussian_filter(grass, 40, mode="wrap") * 0.7, 0.17)
    # Pebbles: rounded cells with a tone of their own, dark gaps, lit from one side; two sizes.
    f1, f2, tone = worley(n, 34, rng)
    big = np.clip((f2 - f1) * 2.4, 0, 1) ** 0.6
    f1b, f2b, tone_b = worley(n, 70, rng)
    small = np.clip((f2b - f1b) * 2.4, 0, 1) ** 0.6
    pick = tone > 0.45
    h = np.where(pick, big, small * 0.55)
    t = np.where(pick, tone, tone_b)
    pebbles = centre(h * 0.75 + (t - 0.5) * 0.55 + lit(ndimage.gaussian_filter(h, 0.8, mode="wrap"), 0.9) + rng.normal(0, 0.05, (n, n)), 0.2)
    # Forest soil: mottled, crumbs, needles and little twigs.
    base = fbm(n, 6, 6, rng, 0.62)
    c1, c2, ct = worley(n, 60, rng)
    crumbs = np.where(ct > 0.62, np.clip(1 - c1 * 2.6, 0, 1) * (ct - 0.3), 0)
    sticks = Image.new("L", (n, n), 0)
    sd = ImageDraw.Draw(sticks)
    for i in range(1100):
        x, y = rng.random(2) * n
        a, ln = rng.random() * math.pi, rng.uniform(5, 16)
        v = int(rng.uniform(60, 255))
        for ox in (-n, 0, n):
            for oy in (-n, 0, n):
                sd.line([(x + ox, y + oy), (x + ox + math.cos(a) * ln, y + oy + math.sin(a) * ln)], fill=v, width=1)
    st = np.asarray(sticks, dtype=float) / 255
    soil = centre(base * 0.8 + crumbs * 0.8 + st * 0.35 + lit(ndimage.gaussian_filter(base + crumbs, 1, mode="wrap"), 1.3), 0.17)
    # Plaster and stone: fine grain, soft stains, a few pores.
    grain = ndimage.gaussian_filter(rng.normal(0, 1, (n, n)), 0.9, mode="wrap")
    stains = fbm(n, 3, 5, rng, 0.55)
    p1, _, pt = worley(n, 46, rng)
    pores = np.where(pt > 0.8, np.clip(1 - p1 * 4.5, 0, 1), 0)
    plaster = centre(grain * 0.5 + stains * 1.3 - pores * 0.9 + lit(ndimage.gaussian_filter(grain, 1.2, mode="wrap"), 1.4), 0.13)
    save("detail", grass, pebbles, soil, plaster)


def make_water() -> None:
    n, rng = 256, np.random.default_rng(3)
    t = np.arange(n) / n * 2 * np.pi
    x, y = np.meshgrid(t, t)
    h = np.zeros((n, n))
    for _ in range(70):
        k = rng.uniform(2, 22)
        a = rng.normal(0.6, 0.9)
        kx, ky = int(round(k * math.cos(a))), int(round(k * math.sin(a)))
        if kx == 0 and ky == 0:
            continue
        kl = math.hypot(kx, ky)
        s = np.sin(kx * x + ky * y + rng.random() * 2 * np.pi)
        h += (1 - np.abs(s)) ** 1.3 / kl ** 1.15 if rng.random() < 0.5 else s / kl ** 1.25
    h = (h - h.mean()) / h.std()
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 2.2
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 2.2
    l = np.sqrt(gx * gx + gy * gy + 1)
    # Foam lace and caustics: the bright net between cells, two sizes, bent by the waves.
    f1, f2, _ = worley(n, 9, rng)
    g1, g2, _ = worley(n, 17, rng)
    net = np.clip(1 - (f2 - f1) * 3.0, 0, 1) ** 2 * 0.75 + np.clip(1 - (g2 - g1) * 3.0, 0, 1) ** 2 * 0.45
    yy, xx = np.mgrid[0:n, 0:n]
    net = ndimage.map_coordinates(net, [(yy + h * 3) % n, (xx + np.roll(h, 40, 0) * 3) % n], order=1, mode="wrap")
    save("water", -gx / l * 0.5 + 0.5, -gy / l * 0.5 + 0.5, np.clip(net, 0, 1), norm(h))


# --- Leaves -----------------------------------------------------------------------------------

def mirrored(right: list) -> np.ndarray:
    """An outline from its right half (x, y), the stem at (0, 0), the tip up at y = 1."""
    return np.array(right + [(-x, y) for x, y in reversed(right) if abs(x) > 1e-6])


SHAPES = {
    "ovate": mirrored([(0, 0), (0.17, 0.12), (0.27, 0.32), (0.26, 0.52), (0.17, 0.75), (0, 1)]),
    "birch": mirrored([(0, 0), (0.2, 0.06), (0.36, 0.24), (0.27, 0.46), (0.15, 0.7), (0, 1)]),
    "oak": mirrored([(0, 0), (0.08, 0.1), (0.2, 0.17), (0.13, 0.27), (0.3, 0.36), (0.17, 0.46), (0.34, 0.6),
                     (0.18, 0.69), (0.24, 0.84), (0.12, 0.96), (0, 1)]),
    "maple": mirrored([(0, 0), (0.05, 0.22), (0.3, 0.1), (0.27, 0.24), (0.55, 0.36), (0.42, 0.45), (0.5, 0.66), (0.28, 0.58),
                       (0.17, 0.62), (0.2, 0.82), (0.1, 0.8), (0, 1)]),
    "lance": mirrored([(0, 0), (0.07, 0.2), (0.09, 0.45), (0.06, 0.75), (0, 1)]),
    "leaflet": mirrored([(0, 0), (0.05, 0.2), (0.14, 0.5), (0.18, 0.72), (0.1, 0.9), (0, 1)]),
}


class Canvas:
    """The four channels of one cell, drawn large and scaled down."""

    def __init__(self, size: int, ss: int = 4):
        self.size, self.ss, self.n = size, ss, size * ss
        self.img = [Image.new("L", (self.n, self.n), 0) for _ in range(4)]
        self.d = [ImageDraw.Draw(i) for i in self.img]

    def poly(self, pts, shade, hue, mask=0.0, alpha=1.0) -> None:
        p = [(float(x) * self.n, float(y) * self.n) for x, y in pts]
        for d, v in zip(self.d, (shade, hue, mask, alpha)):
            d.polygon(p, fill=int(np.clip(v, 0, 1) * 255))

    def line(self, a, b, width, shade, hue, mask=0.0) -> None:
        w = max(1, int(round(width * self.n)))
        p = [(a[0] * self.n, a[1] * self.n), (b[0] * self.n, b[1] * self.n)]
        for d, v in zip(self.d, (shade, hue, mask, 1.0)):
            d.line(p, fill=int(np.clip(v, 0, 1) * 255), width=w)

    def dot(self, c, r, shade, hue, mask=0.0) -> None:
        box = [(c[0] - r) * self.n, (c[1] - r) * self.n, (c[0] + r) * self.n, (c[1] + r) * self.n]
        for d, v in zip(self.d, (shade, hue, mask, 1.0)):
            d.ellipse(box, fill=int(np.clip(v, 0, 1) * 255))

    def leaf(self, shape: str, base, angle: float, length: float, shade: float, hue: float, mask=0.0, fold=0.13, rim=0.6) -> None:
        """A leaf from its stem at `base` towards `angle` (0 = up): dark rim, one half lighter, a pale midrib."""
        s = SHAPES[shape]
        ca, sa = math.cos(angle), math.sin(angle)

        def at(q):
            x, y = q[..., 0] * length, q[..., 1] * length
            return np.stack([base[0] + x * ca + y * sa, base[1] + x * sa - y * ca], -1)

        mid = np.array([0, 0.5])
        self.poly(at((s - mid) * 1.13 + mid), shade * rim, hue, mask)
        half = len(s) // 2 + 1
        self.poly(at(s), shade * (1 - fold), hue, mask)
        self.poly(at(s[:half]), shade * (1 + fold), hue, mask)
        rib = at(np.array([[0, 0.02], [0, 0.88]]))
        self.line(rib[0], rib[1], length * 0.03, shade * 1.25, hue, mask)

    def arrays(self) -> list:
        out = [np.asarray(i.resize((self.size, self.size), Image.BOX), dtype=float) / 255 for i in self.img]
        # Colours of the empty pixels: those of the nearest leaf, so no dark fringe shows at the edge.
        full = [np.asarray(i, dtype=float) / 255 for i in self.img]
        a = out[3]
        for c in range(3):
            w = np.asarray(Image.fromarray((full[c] * full[3] * 255).astype(np.uint8)).resize((self.size, self.size), Image.BOX), dtype=float) / 255
            out[c] = np.where(a > 0.02, w / np.maximum(a, 0.02), 0)
        idx = ndimage.distance_transform_edt(a < 0.35, return_distances=False, return_indices=True)
        for c in range(3):
            out[c] = out[c][idx[0], idx[1]]
        return out


def twigs(cv: Canvas, rng, tips: list, width=0.012, root=(0.5, 1.0), shade=0.5) -> None:
    for t in tips:
        m = ((root[0] + t[0]) / 2 + rng.normal(0, 0.02), (root[1] + t[1]) / 2 + rng.normal(0, 0.02))
        cv.line(root, m, width, shade, 0.5, 1.0)
        cv.line(m, t, width * 0.6, shade * 1.1, 0.5, 1.0)


def leafy(shape: str, rng, count: int, length: float, spread=(0.4, 0.4), centre_=(0.5, 0.5), outward=0.75, droop=0.0,
          mask_fn=None, small=0.0, twig=True) -> list:
    """A round bunch of leaves: those behind first and darker, most pointing outwards."""
    cv = Canvas(256)
    if twig:
        twigs(cv, rng, [(centre_[0] + math.sin(a) * spread[0] * 0.8, centre_[1] - math.cos(a) * spread[1] * 0.8)
                        for a in np.linspace(-1.9, 1.9, 7)])
    for i in range(count):
        k = i / (count - 1)
        r = math.sqrt(rng.random()) * (1.0 - 0.3 * k)
        a = rng.random() * 2 * math.pi
        px, py = centre_[0] + math.sin(a) * r * spread[0], centre_[1] - math.cos(a) * r * spread[1]
        ang = a * 1.0 + rng.normal(0, 1.1 - outward)
        if droop > 0:
            ang = ang * (1 - droop) + math.pi * droop * (1 if ang > 0 else -1)
        ln = length * rng.uniform(0.75, 1.15) * (1 - small * rng.random())
        base = (px - math.sin(ang) * ln * 0.5, py + math.cos(ang) * ln * 0.5)
        shade = 0.34 + 0.42 * k + rng.normal(0, 0.05)
        cv.leaf(shape, base, ang, ln, shade, np.clip(rng.normal(0.5, 0.2), 0, 1), mask_fn(rng) if mask_fn else 0.0)
    return cv.arrays()


def cell_chestnut(rng) -> list:
    cv = Canvas(256)
    twigs(cv, rng, [(0.5 + math.sin(a) * 0.3, 0.52 - math.cos(a) * 0.3) for a in np.linspace(-1.8, 1.8, 6)])
    n = 15
    for i in range(n):
        k = i / (n - 1)
        a = rng.random() * 2 * math.pi
        r = math.sqrt(rng.random()) * 0.3 * (1 - 0.4 * k)
        c = (0.5 + math.sin(a) * r, 0.5 - math.cos(a) * r)
        turn = rng.normal(a if r > 0.12 else rng.random() * 6.3, 0.5)
        hue, ln = np.clip(rng.normal(0.5, 0.2), 0, 1), rng.uniform(0.17, 0.215)
        for j in range(7):
            da = (j - 3) * 0.62
            cv.leaf("leaflet", c, turn + da, ln * (1 - abs(da) * 0.13), 0.36 + 0.4 * k + rng.normal(0, 0.03), hue)
    return cv.arrays()


def flower_head(cv: Canvas, c, r: float, rng, shade: float, petals=5, mask=1.0) -> None:
    turn = rng.random() * 6.3
    for j in range(petals):
        a = turn + j * 2 * math.pi / petals
        p = (c[0] + math.sin(a) * r * 0.55, c[1] - math.cos(a) * r * 0.55)
        cv.dot(p, r * 0.56, shade * 0.72, 0.55, mask)
    for j in range(petals):
        a = turn + j * 2 * math.pi / petals
        p = (c[0] + math.sin(a) * r * 0.55, c[1] - math.cos(a) * r * 0.55)
        cv.dot(p, r * 0.46, shade * rng.uniform(0.92, 1.08), 0.35, mask)
    cv.dot(c, r * 0.24, shade * 0.72, 1.0, mask)


def cell_blossom(rng, count=95, size=0.05) -> list:
    cv = Canvas(256)
    twigs(cv, rng, [(0.5 + math.sin(a) * 0.36, 0.5 - math.cos(a) * 0.36) for a in np.linspace(-2.2, 2.2, 8)], 0.014, shade=0.35)
    for i in range(12):
        a = rng.random() * 6.3
        cv.leaf("ovate", (0.5 + math.sin(a) * 0.3, 0.5 - math.cos(a) * 0.3), a, 0.1, 0.55, 0.4)
    for i in range(count):
        k = i / count
        a, r = rng.random() * 6.3, math.sqrt(rng.random()) * 0.42 * (1 - 0.25 * k)
        flower_head(cv, (0.5 + math.sin(a) * r, 0.5 - math.cos(a) * r), size * rng.uniform(0.8, 1.2), rng, 0.62 + 0.36 * k)
    return cv.arrays()


def cell_willow(rng) -> list:
    """Hanging strands: from the top edge down (the card hangs from its base)."""
    cv = Canvas(256)
    for s in range(9):
        x = 0.1 + 0.8 * s / 8 + rng.normal(0, 0.025)
        end = rng.uniform(0.8, 1.0)
        shade = rng.uniform(0.42, 0.72)
        prev = (x, 0.0)
        for i in range(1, 19):
            y = end * i / 18
            q = (x + math.sin(y * 5 + s) * 0.018, y)
            cv.line(prev, q, 0.007, 0.5, 0.5, 0.6)
            prev = q
            for side in (-1, 1):
                cv.leaf("lance", q, math.pi - side * rng.uniform(0.3, 0.75), rng.uniform(0.075, 0.115), shade + rng.normal(0, 0.06),
                        np.clip(rng.normal(0.5, 0.18), 0, 1), fold=0.1, rim=0.72)
    return cv.arrays()


def cell_twig(rng) -> list:
    """Bare branches from the middle of the lower edge."""
    cv = Canvas(256)

    def grow(p, a, ln, w, depth):
        steps = 3
        for _ in range(steps):
            q = (p[0] + math.sin(a) * ln / steps, p[1] - math.cos(a) * ln / steps)
            cv.line(p, q, max(w, 0.0052), 0.42 + 0.1 * depth, 0.5, 1.0)
            p = q
            a += rng.normal(0, 0.13)
            if depth < 4 and rng.random() < 0.85:
                side = 1 if rng.random() < 0.5 else -1
                grow(p, a + side * rng.uniform(0.45, 0.95), ln * rng.uniform(0.5, 0.72), w * 0.6, depth + 1)
        if depth < 4:
            grow(p, a + rng.uniform(-0.4, 0.4), ln * 0.62, w * 0.65, depth + 1)

    for a in (-0.75, -0.28, 0.12, 0.6):
        grow((0.5, 1.0), a, 0.42, 0.017, 0)
    return cv.arrays()


def cell_fir(rng) -> list:
    """A flat spray of a fir from the middle of the lower edge: side twigs with needles on both sides."""
    cv = Canvas(256)

    def needles(a, b, n, ln, shade):
        ang = math.atan2(b[0] - a[0], a[1] - b[1])
        for i in range(n):
            t = i / n
            p = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
            for side in (-1, 1):
                q_a = ang + side * rng.uniform(0.7, 1.15)
                l2 = ln * rng.uniform(0.8, 1.15) * (1 - 0.35 * t)
                q = (p[0] + math.sin(q_a) * l2, p[1] - math.cos(q_a) * l2)
                cv.line(p, q, 0.0095, shade + rng.normal(0, 0.08) + 0.12 * t, np.clip(rng.normal(0.5, 0.2), 0, 1))
        cv.line(a, b, 0.009, 0.4, 0.5, 0.5)

    tips = []
    for i in range(11):
        t = 0.06 + 0.86 * i / 11
        for side in (-1, 1):
            p = (0.5, 1 - t)
            ln = 0.47 * (1 - t * 0.78) * rng.uniform(0.88, 1.08)
            a = side * (1.05 - 0.35 * t) + rng.normal(0, 0.06)
            q = (p[0] + math.sin(a) * ln, p[1] - math.cos(a) * ln)
            tips.append((p, q, ln, t))
    for p, q, ln, t in tips:
        needles(p, q, int(10 + ln * 60), 0.06, 0.4 + 0.18 * t)
        m = ((p[0] + q[0]) / 2, (p[1] + q[1]) / 2)
        for side in (-1, 1):
            a = math.atan2(q[0] - p[0], p[1] - q[1]) + side * 0.7
            needles(m, (m[0] + math.sin(a) * ln * 0.4, m[1] - math.cos(a) * ln * 0.4), int(5 + ln * 26), 0.05, 0.46 + 0.18 * t)
    needles((0.5, 1.0), (0.5, 0.03), 52, 0.06, 0.6)
    return cv.arrays()


def cell_pine(rng) -> list:
    cv = Canvas(256)
    for i in range(22):
        k = i / 21
        a = i * 2.4 + rng.random()
        r = math.sqrt((i + 0.5) / 22) * 0.3 * (1 - 0.25 * k)
        c = (0.5 + math.sin(a) * r, 0.5 - math.cos(a) * r)
        shade = 0.34 + 0.34 * k
        cv.line((0.5, 1.0), c, 0.012, 0.35, 0.5, 1.0)
        for j in range(74):
            b = rng.random() * 6.3
            ln = rng.uniform(0.12, 0.19) * (1.0 if math.cos(b) > -0.3 else 0.8)
            q = (c[0] + math.sin(b) * ln, c[1] - math.cos(b) * ln)
            cv.line(c, q, 0.0085, shade + rng.normal(0, 0.09) + 0.1 * math.cos(b), np.clip(rng.normal(0.5, 0.2), 0, 1))
    return cv.arrays()


def cell_hedge(rng) -> list:
    """Dense small leaves over the whole cell."""
    cv = Canvas(256)
    cv.poly([(0.03, 0.04), (0.97, 0.03), (0.98, 0.97), (0.02, 0.98)], 0.2, 0.5)
    n = 520
    for i in range(n):
        k = i / n
        p = rng.random(2) * 0.95 + 0.025
        a = rng.normal(0, 1.2)
        cv.leaf("ovate", p, a, rng.uniform(0.06, 0.085), 0.3 + 0.42 * k + rng.normal(0, 0.05), np.clip(rng.normal(0.5, 0.2), 0, 1))
    # A plain dark corner for solid hearts of crowns (PlantKit.core).
    cv.poly([(0.0, 0.0), (0.06, 0.0), (0.06, 0.06), (0.0, 0.06)], 0.24, 0.3)
    # … and a plain light one for single blades (PlantKit.blade).
    cv.poly([(0.94, 0.0), (1.0, 0.0), (1.0, 0.06), (0.94, 0.06)], 0.62, 0.5)
    return cv.arrays()


def cell_fern(rng) -> list:
    """Fern fronds arching from the middle of the lower edge."""
    cv = Canvas(256)
    order = [-1.15, 1.2, -0.8, 0.85, -0.42, 0.5, 0.05]
    for f, lean in enumerate(order):
        p, a, shade = (0.5, 0.99), lean * 0.45, 0.4 + 0.05 * f
        for i in range(24):
            t = i / 24
            a += lean * 0.045
            q = (p[0] + math.sin(a) * 0.038, p[1] - math.cos(a) * 0.038)
            cv.line(p, q, 0.008, shade * 0.9, 0.5, 0.4)
            for side in (-1, 1):
                ln = 0.13 * math.sin(min(1.0, t * 1.15 + 0.12) * math.pi) ** 0.8 + 0.015
                cv.leaf("lance", q, a + side * 1.15, ln, shade + 0.15 * t + rng.normal(0, 0.04), np.clip(rng.normal(0.5, 0.15), 0, 1), rim=0.75)
            p = q
    return cv.arrays()


def cell_reed(rng) -> list:
    cv = Canvas(256)
    for i in range(15):
        x = 0.5 + (i - 7) * 0.028 + rng.normal(0, 0.01)
        lean, top = (i - 7) * 0.05 + rng.normal(0, 0.05), rng.uniform(0.04, 0.4)
        shade, w = rng.uniform(0.42, 0.75), 0.013
        pts_l, pts_r = [], []
        for k in range(9):
            t = k / 8
            y = 1 - t * (1 - top)
            cx = x + lean * t * t
            ww = w * (1 - t * 0.9)
            pts_l.append((cx - ww, y))
            pts_r.append((cx + ww, y))
        cv.poly(pts_l + pts_r[::-1], shade, np.clip(rng.normal(0.5, 0.2), 0, 1))
        cv.line(pts_l[0], (pts_l[-1][0] + 0.001, pts_l[-1][1]), 0.004, shade * 1.2, 0.5)
    for i in range(4):
        x, top = 0.4 + 0.07 * i + rng.normal(0, 0.01), rng.uniform(0.02, 0.2)
        cv.line((x, 1.0), (x, top), 0.013, 0.6, 0.5)
        cv.line((x, top + 0.02), (x, top + 0.15), 0.03, 0.45, 0.5, 1.0)
    return cv.arrays()


def make_plants() -> None:
    rng = np.random.default_rng(7)
    cells = {
        "oak": lambda: leafy("oak", rng, 78, 0.2),
        "maple": lambda: leafy("maple", rng, 56, 0.2),
        "chestnut": lambda: cell_chestnut(rng),
        "birch": lambda: leafy("birch", rng, 92, 0.115, (0.4, 0.42), droop=0.35),
        "ovate": lambda: leafy("ovate", rng, 88, 0.165),
        "blossom": lambda: cell_blossom(rng),
        "willow": lambda: cell_willow(rng),
        "twig": lambda: cell_twig(rng),
        "fir": lambda: cell_fir(rng),
        "pine": lambda: cell_pine(rng),
        "hedge": lambda: cell_hedge(rng),
        "fern": lambda: cell_fern(rng),
        "far": lambda: leafy("ovate", rng, 260, 0.085, (0.44, 0.44), small=0.2, twig=False),
        "far_blossom": lambda: cell_blossom(rng, 250, 0.034),
        "flowering": lambda: leafy("ovate", rng, 90, 0.13, twig=False),
        "reed": lambda: cell_reed(rng),
    }
    atlas = np.zeros((4, 1024, 1024))
    for i, name in enumerate(CELLS):
        ch = cells[name]()
        if name == "flowering":   # blossoms on top of the leaves
            cv = Canvas(256)
            for _ in range(24):
                a, r = rng.random() * 6.3, math.sqrt(rng.random()) * 0.4
                flower_head(cv, (0.5 + math.sin(a) * r, 0.5 - math.cos(a) * r), rng.uniform(0.045, 0.065), rng, rng.uniform(0.75, 0.98))
            fl = cv.arrays()
            on = fl[3] > 0.5
            ch = [np.where(on, fl[c], ch[c]) for c in range(3)] + [np.maximum(ch[3], fl[3])]
        y, x = i // 4 * 256, i % 4 * 256
        for c in range(4):
            part = ch[c].copy()
            if c == 3:   # an empty rim keeps neighbours out of the smaller mipmaps
                part[:2], part[-2:], part[:, :2], part[:, -2:] = 0, 0 if name not in ("twig", "fir", "fern", "reed", "pine") else part[-3], 0, 0
            atlas[c, y:y + 256, x:x + 256] = part
    save("plants", *atlas)


def make_litter() -> None:
    n, ss, rng = 512, 2, np.random.default_rng(9)
    big = n * ss
    img = [Image.new("L", (big, big), 0) for _ in range(4)]
    dr = [ImageDraw.Draw(i) for i in img]
    count = 620
    for i in range(count):
        shape = ["ovate", "oak", "maple", "birch", "maple"][rng.integers(5)]
        s = SHAPES[shape]
        c, a = rng.random(2) * big, rng.random() * 2 * math.pi
        ln = rng.uniform(34, 52) * ss
        shade, hue, order = rng.uniform(0.5, 0.95), rng.random(), rng.random()
        ca, sa = math.cos(a), math.sin(a)

        def at(q):
            x, y = q[:, 0] * ln, (q[:, 1] - 0.5) * ln
            return np.stack([c[0] + x * ca - y * sa, c[1] + x * sa + y * ca], -1)

        half = len(s) // 2 + 1
        parts = [((s - [0, 0.5]) * 1.12 + [0, 0.5], shade * 0.5), (s, shade * 0.86), (s[:half], shade * 1.1)]
        for ox in (-big, 0, big):
            for oy in (-big, 0, big):
                if not (-ln < c[0] + ox < big + ln and -ln < c[1] + oy < big + ln):
                    continue
                for pts, sh in parts:
                    p = [(x + ox, y + oy) for x, y in at(np.asarray(pts))]
                    for d, v in zip(dr, (sh, hue, order, 1.0)):
                        d.polygon(p, fill=int(np.clip(v, 0, 1) * 255))
                rib = at(np.array([[0, 0.05], [0, 0.95]]))
                p = [(x + ox, y + oy) for x, y in rib]
                dr[0].line(p, fill=int(np.clip(shade * 1.25, 0, 1) * 255), width=ss)
    ch = [np.asarray(i.resize((n, n), Image.BOX), dtype=float) / 255 for i in img]
    save("litter", *ch)


# --- Flowers (colours) --------------------------------------------------------------------------

def make_flowers() -> None:
    rng = np.random.default_rng(11)
    size, ss = 128, 6
    n = size * ss
    sheet = Image.new("RGBA", (size * 8, size), (0, 0, 0, 0))

    def rgb(h, k=1.0):
        return tuple(int(np.clip(int(h[i:i + 2], 16) * k, 0, 255)) for i in (0, 2, 4)) + (255,)

    for f, name in enumerate(FLOWERS):
        img = Image.new("RGBA", (n, n), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)

        def P(x, y):
            return (x * n, y * n)

        def dot(x, y, r, col, ry=None):
            ry = ry or r
            d.ellipse([P(x - r, y - ry), P(x + r, y + ry)], fill=col)

        def petal(x, y, a, ln, w, col):
            pts = []
            for t in np.linspace(0, 1, 14):
                ww = w * math.sin(math.pi * min(1, t * 0.92 + 0.06)) ** 0.7
                pts.append((t * ln, ww))
            out = [(x + math.sin(a) * l + math.cos(a) * ww, y - math.cos(a) * l + math.sin(a) * ww) for l, ww in pts]
            out += [(x + math.sin(a) * l - math.cos(a) * ww, y - math.cos(a) * l - math.sin(a) * ww) for l, ww in reversed(pts)]
            d.polygon([P(*q) for q in out], fill=col)

        def stem(x0, x1, y1, w=0.014, col="4e8a38"):
            pts = [(x0 + (x1 - x0) * t * t, 1 - (1 - y1) * t) for t in np.linspace(0, 1, 12)]
            for a, b in zip(pts, pts[1:]):
                d.line([P(*a), P(*b)], fill=rgb(col), width=int(w * n))

        def blade(x0, lean, top, w=0.022, col="5a9a3e"):
            l, r = [], []
            for t in np.linspace(0, 1, 9):
                cx, y, ww = x0 + lean * t * t, 1 - (1 - top) * t, w * (1 - t * 0.92)
                l.append(P(cx - ww, y))
                r.append(P(cx + ww, y))
            d.polygon(l + r[::-1], fill=rgb(col, rng.uniform(0.85, 1.1)))

        spots = [(0.5, 0.27, 1.0), (0.24, 0.44, 0.82), (0.77, 0.4, 0.88)]
        if name in ("daisy", "poppy", "cornflower", "clover", "aster"):
            spots.append((0.6, 0.6, 0.7))
        for x, y, k in spots:
            stem(0.5 + (x - 0.5) * 0.35, x, y)
        for i in range(6):
            blade(0.36 + 0.055 * i, rng.normal(0, 0.16), rng.uniform(0.45, 0.72), col="4f8f3a" if name not in ("daffodil", "tulip") else "5d9c58")
        for x, y, k in spots:
            tilt = (x - 0.5) * 0.9
            if name == "crocus":
                for a, c in ((-0.42, "7d56c8"), (0.42, "7d56c8"), (-0.2, "9a75e0"), (0.2, "9a75e0"), (0.0, "b596f0")):
                    petal(x, y + 0.13 * k, tilt * 0.5 + a, 0.25 * k, 0.06 * k, rgb(c))
                petal(x, y + 0.02 * k, tilt, 0.09 * k, 0.016 * k, rgb("f7a02a"))
            elif name == "daffodil":
                for j in range(6):
                    petal(x, y, j * math.pi / 3 + 0.3, 0.155 * k, 0.05 * k, rgb("ffe04a" if j % 2 else "fff07a"))
                dot(x, y, 0.066 * k, rgb("f0962a"))
                dot(x, y, 0.048 * k, rgb("ffb52e"))
                dot(x, y, 0.024 * k, rgb("c96f1a"))
            elif name == "tulip":
                c = ["e23b4e", "f2a03a", "d957a8", "e23b4e"][spots.index((x, y, k))]
                petal(x - 0.035 * k, y + 0.12 * k, tilt * 0.4 - 0.12, 0.23 * k, 0.07 * k, rgb(c, 0.86))
                petal(x + 0.035 * k, y + 0.12 * k, tilt * 0.4 + 0.12, 0.23 * k, 0.07 * k, rgb(c, 0.92))
                petal(x, y + 0.13 * k, tilt * 0.4, 0.22 * k, 0.07 * k, rgb(c, 1.08))
            elif name == "daisy":
                for j in range(13):
                    petal(x, y, j * 2 * math.pi / 13, 0.125 * k, 0.021 * k, rgb("ffffff" if j % 2 else "e9ecf4"))
                dot(x, y, 0.045 * k, rgb("e8a51c"))
                dot(x - 0.008, y - 0.01, 0.032 * k, rgb("ffcf3a"))
            elif name == "poppy":
                for j, c in enumerate(("c92a1c", "d93424", "e8412c", "f0523a")):
                    a = j * math.pi / 2 + 0.5
                    dot(x + math.sin(a) * 0.05 * k, y - math.cos(a) * 0.045 * k, 0.088 * k, rgb(c), 0.08 * k)
                dot(x, y, 0.034 * k, rgb("2a1a20"))
                dot(x, y - 0.004, 0.014 * k, rgb("5d6a3a"))
            elif name == "cornflower":
                for j in range(10):
                    petal(x, y, j * 2 * math.pi / 10, 0.12 * k, 0.026 * k, rgb("3f63dc" if j % 2 else "5a82f2"))
                for j in range(6):
                    petal(x, y, j * math.pi / 3 + 0.2, 0.06 * k, 0.017 * k, rgb("7a46b8"))
            elif name == "clover":
                for ring, m in ((0.075, 13), (0.048, 9), (0.02, 4)):
                    for j in range(m):
                        a = j * 2 * math.pi / m
                        dot(x + math.sin(a) * ring * k, y - math.cos(a) * ring * k * 0.85, 0.021 * k, rgb("d977b4" if (j + m) % 2 else "f0a6d2"))
            else:   # aster
                for j in range(16):
                    petal(x, y, j * 2 * math.pi / 16, 0.12 * k, 0.018 * k, rgb("9a62d0" if j % 2 else "b98af0"))
                dot(x, y, 0.036 * k, rgb("f2b92e"))
        cell = np.asarray(img.resize((size, size), Image.LANCZOS), dtype=float)
        a = cell[..., 3] / 255
        idx = ndimage.distance_transform_edt(a < 0.5, return_distances=False, return_indices=True)
        for c in range(3):
            cell[..., c] = cell[..., c][idx[0], idx[1]]
        cell[:1, :, 3] = cell[:, :1, 3] = cell[:, -1:, 3] = 0
        sheet.paste(Image.fromarray(np.clip(cell, 0, 255).astype(np.uint8), "RGBA"), (f * size, 0))
    OUT.mkdir(parents=True, exist_ok=True)
    sheet.save(OUT / "flowers.png", optimize=True)
    print(f"flowers.png {sheet.size[0]}x{sheet.size[1]} {(OUT / 'flowers.png').stat().st_size // 1024} KB")
    import_settings("flowers")


# --- Stones -----------------------------------------------------------------------------------

STONES = 16


def make_stones() -> None:
    rng = np.random.default_rng(91)
    n, k = 512, 512 // STONES
    t = (np.arange(n) + 0.5) / k
    x, y = np.meshgrid(t, t)
    row = np.floor(y).astype(int)
    x = (x + 0.5 * (row % 2)) % STONES           # every other row half a stone further
    col = np.floor(x).astype(int)
    tone, hue = rng.random((STONES, STONES)), rng.random((STONES, STONES))
    fx, fy = x - col, y - row
    save("stones", tone[row, col], hue[row, col], np.minimum(fx, 1 - fx) * 2, np.minimum(fy, 1 - fy) * 2)


ALL = {"stones": make_stones, "noise": make_noise, "detail": make_detail, "water": make_water, "litter": make_litter, "plants": make_plants, "flowers": make_flowers}

if __name__ == "__main__":
    for key in sys.argv[1:] or ALL:
        ALL[key]()
