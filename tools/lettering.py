#!/usr/bin/env python3
"""Letters done by hand: the marker-pen figures on the shed's price tags and the painted name boards.

  python3 tools/lettering.py       writes assets/textures/iras.png, tabla_*.png and scripts/penman.gd
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEX = os.path.join(ROOT, "assets/textures")

# ------------------------------------------------------------------ the pen
# strokes in a box one unit high, the baseline at 0
PEN = {
    "0": [[(0.42, 0.97), (0.17, 0.82), (0.07, 0.44), (0.24, 0.05), (0.48, 0.02), (0.68, 0.32), (0.66, 0.72), (0.46, 0.96), (0.32, 0.93)]],
    "1": [[(0.06, 0.62), (0.24, 0.80), (0.40, 0.99)], [(0.40, 0.99), (0.37, 0.52), (0.33, 0.0)]],
    "2": [[(0.08, 0.74), (0.22, 0.95), (0.48, 0.96), (0.62, 0.74), (0.44, 0.38), (0.06, 0.03)], [(0.06, 0.03), (0.36, 0.07), (0.72, 0.01)]],
    "3": [[(0.10, 0.90), (0.36, 1.00), (0.60, 0.86), (0.52, 0.62), (0.28, 0.53)], [(0.28, 0.53), (0.58, 0.49), (0.67, 0.23), (0.44, 0.0), (0.06, 0.09)]],
    "4": [[(0.40, 1.02), (0.26, 0.66), (0.06, 0.34), (0.38, 0.35), (0.76, 0.38)], [(0.56, 0.66), (0.51, 0.30), (0.48, -0.06)]],
    "5": [[(0.68, 0.98), (0.26, 0.95), (0.20, 0.57)], [(0.20, 0.57), (0.46, 0.63), (0.68, 0.41), (0.55, 0.08), (0.28, 0.0), (0.05, 0.11)]],
    "6": [[(0.58, 1.00), (0.26, 0.70), (0.09, 0.30), (0.24, 0.03), (0.50, 0.03), (0.65, 0.26), (0.48, 0.47), (0.24, 0.40), (0.11, 0.22)]],
    "7": [[(0.06, 0.92), (0.38, 0.96), (0.72, 0.95)], [(0.72, 0.95), (0.50, 0.50), (0.32, -0.02)], [(0.20, 0.49), (0.64, 0.53)]],
    "8": [[(0.60, 0.84), (0.40, 0.99), (0.18, 0.83), (0.30, 0.58), (0.58, 0.38), (0.60, 0.13), (0.36, 0.0), (0.12, 0.16), (0.23, 0.42), (0.50, 0.62), (0.61, 0.84)]],
    "9": [[(0.62, 0.80), (0.42, 0.98), (0.16, 0.84), (0.14, 0.61), (0.38, 0.51), (0.60, 0.74)], [(0.63, 0.86), (0.58, 0.44), (0.42, -0.02)]],
    "$": [[(0.64, 0.80), (0.46, 0.95), (0.20, 0.87), (0.14, 0.66), (0.36, 0.51), (0.60, 0.36), (0.62, 0.15), (0.38, 0.02), (0.08, 0.13)], [(0.43, 1.10), (0.38, 0.50), (0.34, -0.12)]],
    ".": [[(0.08, 0.03), (0.09, 0.01), (0.10, 0.03)]],
    ",": [[(0.12, 0.06), (0.11, -0.04), (0.04, -0.16)]],
}
CELL = (104, 160)
UP = 104                                 # pixels in one unit of height
BASE = 124                               # the baseline's row in a cell


def spline(pts, n=40):
    P = np.asarray(pts, float)
    if len(P) == 2:
        return P[0] + (P[1] - P[0]) * np.linspace(0, 1, n)[:, None]
    q = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]])
    out = []
    m = len(P) - 1
    for i in range(m):
        a, b, c, d = q[i:i + 4]
        t = np.linspace(0, 1, n // m + 2)[:, None]
        out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    return np.vstack(out)


def noise(shape, scale, seed):
    r = np.random.default_rng(seed)
    n = nd.gaussian_filter(r.standard_normal(shape), scale, mode="wrap")
    return n / n.std()


def pen_sheet():
    cols = 7
    rows = int(math.ceil(len(PEN) / cols))
    ss = 3
    sheet = np.zeros((rows * CELL[1], cols * CELL[0]), float)
    info = {}
    for i, (ch, strokes) in enumerate(PEN.items()):
        im = Image.new("L", (CELL[0] * ss, CELL[1] * ss), 0)
        d = ImageDraw.Draw(im)
        wide = 0.0
        for k, st in enumerate(strokes):
            P = spline(st, 60)
            for j, (x, y) in enumerate(P):
                t = j / (len(P) - 1)
                r = (6.2 + 0.9 * math.sin(t * math.pi) - 1.3 * t + 0.5 * math.sin(i * 2.3 + k + t * 7)) * ss      # felt tip: presses in the middle, lifts at the end
                cx, cy = (14 + x * UP) * ss, (BASE - y * UP) * ss
                d.ellipse((cx - r, cy - r * 0.94, cx + r, cy + r * 0.94), fill=255)
                wide = max(wide, x)
        a = np.asarray(im.resize(CELL, Image.BOX), float) / 255
        r0, c0 = (i // cols) * CELL[1], (i % cols) * CELL[0]
        sheet[r0:r0 + CELL[1], c0:c0 + CELL[0]] = a
        info[ch] = (i % cols, i // cols, wide + 0.19)
    soak = 0.90 + 0.07 * noise(sheet.shape, 1.2, 3) + 0.06 * noise(sheet.shape, 9, 4)      # ink on rough card
    a = np.clip(sheet * soak, 0, 1)
    h, w = a.shape
    out = np.zeros((h, w, 4), np.uint8)
    out[..., :3] = (26, 30, 46)
    out[..., 3] = (a * 255).astype(np.uint8)
    Image.fromarray(out).save(os.path.join(TEX, "iras.png"), optimize=True)
    with open(os.path.join(ROOT, "scripts/penman.gd"), "w") as f:
        f.write('class_name Penman\n## Written by tools/lettering.py: the felt-tip figures in assets/textures/iras.png.\n'
                "## Sizes are in units of a figure's height; each glyph: its cell's column and row, how far it takes the pen.\n"
                "const CELLS := Vector2(%d, %d)\nconst CELL := Vector2(%.4f, %.4f)\nconst LEFT := %.4f\nconst DOWN := %.4f\nconst GLYPHS := {\n"
                % (cols, rows, CELL[0] / UP, CELL[1] / UP, 14 / UP, (CELL[1] - BASE) / UP))
        for ch, (c, r, adv) in info.items():
            f.write('\t"%s": Vector3(%d, %d, %.3f),\n' % (ch, c, r, adv))
        f.write("}\n\n")
        f.write('''## The text as a mesh in the xy plane, its first baseline at the origin and centred on it, a figure
## size metres high.
static func write(text: String, size: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y := 0.0
	var k := 0
	for line in text.split("\\n"):
		var wide := 0.0
		for ch in line:
			wide += _step(ch)
		var x := -wide * 0.5
		for ch in line:
			if GLYPHS.has(ch):
				var g: Vector3 = GLYPHS[ch]
				# no two figures sit quite level
				var up := 0.035 * sin(k * 2.7 + x * 3.0)
				var a := Vector2(x - LEFT, y + up - DOWN) * size
				var b := a + CELL * size
				var u0 := Vector2(g.x, g.y) / CELLS
				var u1 := Vector2(g.x + 1.0, g.y + 1.0) / CELLS
				for q in [[a.x, a.y, u0.x, u1.y], [a.x, b.y, u0.x, u0.y], [b.x, b.y, u1.x, u0.y], [a.x, a.y, u0.x, u1.y], [b.x, b.y, u1.x, u0.y], [b.x, a.y, u1.x, u1.y]]:
					st.set_normal(Vector3(0, 0, 1))
					st.set_uv(Vector2(q[2], q[3]))
					st.add_vertex(Vector3(q[0], q[1], 0))
			x += _step(ch)
			k += 1
		y -= 1.42
	return st.commit()

## How wide the widest line is, in figure heights.
static func width(text: String) -> float:
	var out := 0.0
	for line in text.split("\\n"):
		var w := 0.0
		for ch in line:
			w += _step(ch)
		out = maxf(out, w)
	return out

static func _step(ch: String) -> float:
	return (GLYPHS[ch] as Vector3).z if GLYPHS.has(ch) else 0.30
''')
    print("iras.png", w, h, "glyphs", len(info))


# ------------------------------------------------------------------ the brush

def snail(d, cx, cy, s, flip, body, shell, line):
    """A little snail in a few brush strokes, s = pixels across its shell."""
    f = -1 if flip else 1
    def dab(pts, w0, w1, col):
        P = spline([(cx + f * x * s, cy - y * s) for x, y in pts], 90)
        for j, (x, y) in enumerate(P):
            t = j / (len(P) - 1)
            r = (w0 + (w1 - w0) * t) * s
            d.ellipse((x - r, y - r, x + r, y + r), fill=col)
    dab([(-0.98, -0.52), (-0.40, -0.50), (0.30, -0.50), (0.72, -0.36), (0.94, 0.02), (1.06, 0.22)], 0.05, 0.13, body)
    dab([(1.08, 0.26), (1.16, 0.46), (1.20, 0.60)], 0.032, 0.026, body)
    dab([(1.00, 0.26), (1.00, 0.46), (0.97, 0.62)], 0.032, 0.026, body)
    for q in ((1.205, 0.62), (0.965, 0.645)):
        x, y = cx + f * q[0] * s, cy - q[1] * s
        d.ellipse((x - 0.05 * s, y - 0.05 * s, x + 0.05 * s, y + 0.05 * s), fill=body)
    x, y = cx - f * 0.05 * s, cy - 0.03 * s
    d.ellipse((x - 0.56 * s, y - 0.52 * s, x + 0.56 * s, y + 0.52 * s), fill=shell)
    sp = []
    for i in range(130):
        a = i / 129 * TAU * 2.35
        r = 0.50 * (1 - i / 129) ** 0.85 + 0.015
        sp.append((-0.05 + math.cos(a + 2.6) * r * 1.02, 0.03 + math.sin(a + 2.6) * r * 0.96))
    for j, (px, py) in enumerate(sp):
        r = (0.050 - 0.020 * j / 129) * s
        d.ellipse((cx + f * px * s - r, cy - py * s - r, cx + f * px * s + r, cy - py * s + r), fill=line)


TAU = math.tau


SIGN_FONT = "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf"


def block(text, h, narrow=0.8, spacing=0.0):
    """Block capitals h pixels high, pressed narrower than the font has them: a mask cut close round them."""
    f = ImageFont.truetype(SIGN_FONT, max(1, int(round(h / 0.716))))
    x, places = 0.0, []
    for c in text:
        places.append(x)
        x += f.getlength(c) + spacing / narrow
    m = Image.new("L", (int(x + 2 * h), int(h * 2)), 0)
    d = ImageDraw.Draw(m)
    for c, a in zip(text, places):
        d.text((h + a, h * 1.5), c, font=f, fill=255, anchor="ls")
    m = m.crop(m.getbbox())
    return m.resize((max(1, int(m.width * narrow)), m.height), Image.LANCZOS)


def sign(name, text, size, face, shade, h_letter, seed, snails=None, seam=None, down=0.0):
    brushed(text, size, face, shade, h_letter, seed, snails, seam, down).save(os.path.join(TEX, name), optimize=True)
    print(name, *size)


def brushed(text, size, face, shade, h_letter, seed, snails=None, seam=None, down=0.0, wght=600, tight=0.055, fnt="Fredoka.ttf", weather=1.0):
    """One line of painted letters on a clear ground, as a picture `size` pixels large."""
    w, h = size
    ss = 2
    W, H = w * ss, h * ss
    font = ImageFont.truetype(os.path.join(ROOT, "assets/fonts", fnt), int(h_letter * ss * 1.38))
    try:
        font.set_variation_by_axes([wght, 100] if fnt == "Fredoka.ttf" else [wght])
    except Exception:
        pass
    r = np.random.default_rng(seed)
    letters = Image.new("L", (W, H), 0)
    adv = [font.getlength(c) + tight * h_letter * ss for c in text]
    x = (W - sum(adv)) / 2
    mid = H * (0.5 + down)
    for c, a in zip(text, adv):          # every letter set by eye
        cell = Image.new("L", (int(a * 1.8), H), 0)
        ImageDraw.Draw(cell).text((cell.width / 2, mid + r.normal(0, 0.012) * h_letter * ss), c, font=font, fill=255, anchor="mm" if c not in "ÁŰÉÍÓÖÜŐÚ" else "mm")
        cell = cell.rotate(r.normal(0, 0.9), Image.BICUBIC, center=(cell.width / 2, mid))
        letters.paste(255, (int(x + a / 2 - cell.width / 2), 0), cell)
        x += a
    L = np.asarray(letters, float) / 255
    # the brush's edge wavers a little
    ox, oy = noise((H, W), 26, seed + 1) * 1.3 * ss, noise((H, W), 26, seed + 2) * 1.3 * ss
    yy, xx = np.mgrid[0:H, 0:W]
    L = nd.map_coordinates(L, [yy + oy, xx + ox], order=1, mode="constant")
    col = np.zeros((H, W, 3), float)
    al = np.zeros((H, W), float)
    off = 0.055 * h_letter * ss
    if shade is not None:                 # the drop shade, as sign painters do it
        sh = np.zeros_like(L)
        for k in range(1, int(off) + 1):
            sh = np.maximum(sh, nd.shift(L, (k, k * 0.85), order=0))
        col[:] = np.array(shade) / 255
        al = np.maximum(al, sh * 0.92)
    pic = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    if snails:
        d = ImageDraw.Draw(pic)
        for (cx, cy, s, flip) in snails:
            snail(d, cx * W, cy * H, s * H, flip, (128, 88, 50, 255), (178, 108, 48, 255), (84, 42, 24, 255))
    f = np.array(face) / 255
    col = col * (1 - L[..., None]) + f * L[..., None]
    al = np.maximum(al, L)
    P = np.asarray(pic, float) / 255
    col = col * (1 - P[..., 3:]) + P[..., :3] * P[..., 3:]
    al = np.maximum(al, P[..., 3])
    # bristles along the strokes, thin places, and what the weather has taken
    streak = nd.gaussian_filter1d(noise((H, W), 1.1, seed + 3), 26 * ss, axis=1)
    streak /= streak.std()
    col *= np.clip(1 + 0.055 * streak + 0.05 * noise((H, W), 40, seed + 4), 0.75, 1.25)[..., None]
    gone = 0.55 * noise((H, W), 2.2 * ss, seed + 5) + 0.62 * noise((H, W), 34, seed + 6) + 0.5 * streak
    al *= 1 - weather * np.clip((gone - 1.62) * 3.0, 0, 1)
    al *= np.clip(0.96 + 0.04 * streak, 0, 1)
    if seam is not None:                  # nothing over the gap between the planks
        al *= 1 - np.exp(-((yy - seam * H) / (2.2 * ss)) ** 2)
    out = np.dstack([np.clip(col, 0, 1), np.clip(al, 0, 1)])
    im = Image.fromarray((out * 255).astype(np.uint8), "RGBA")
    # colour kept under the clear parts, so the edges stay clean when it is made smaller
    im = im.resize((w, h), Image.BOX)
    a = np.asarray(im).copy()
    k = a[..., 3] > 40
    idx = nd.distance_transform_edt(~k, return_distances=False, return_indices=True)
    a[..., :3] = a[idx[0], idx[1], :3]
    return Image.fromarray(a, "RGBA")


if __name__ == "__main__":
    pen_sheet()
    sign("tabla_csigabazis.png", "SNAIL HQ", (1472, 272), (134, 38, 26), (52, 40, 30), 136, 5, snails=[(0.058, 0.56, 0.205, False), (0.942, 0.56, 0.205, True)], seam=0.5)
    sign("tabla_muhely.png", "WORKSHOP", (576, 128), (226, 212, 172), None, 70, 9, down=0.055)
    # two lines on the front of the store
    big = brushed("GENERAL STORE", (1536, 264), (232, 214, 168), (14, 20, 16), 138, 14, down=0.140)
    small = brushed("SNAIL HOLLOW", (1536, 264), (206, 168, 92), None, 46, 15, down=-0.345, tight=0.42)
    a, b = np.asarray(big, float), np.asarray(small, float)
    k = (b[..., 3:] > a[..., 3:]).astype(float)
    Image.fromarray((a * (1 - k) + b * k).astype(np.uint8), "RGBA").save(os.path.join(TEX, "tabla_bolt.png"), optimize=True)
    print("tabla_bolt.png 1536 264")
