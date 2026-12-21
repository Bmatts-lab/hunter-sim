"""Draws the game's icon and start-up picture (a stag in a rifle scope) from scratch.
Writes icon.png (1024), icon.ico (Windows) and splash.png.  Run from the project folder: python tools/make_icon.py"""
import math
from PIL import Image, ImageDraw, ImageFilter, ImageFont

N = 2048
ORANGE = (232, 163, 61); CREAM = (240, 232, 214); DARK = (18, 28, 23); NECK = (33, 49, 40)


def stroke(d, pts, w0, w1, fill):
    """A tapering line through pts (an antler beam or tine), smoothed with a Catmull-Rom curve."""
    p = [pts[0]] + pts + [pts[-1]]; out = []
    for i in range(1, len(p) - 2):
        for k in range(40):
            t = k / 40.0
            out.append(tuple(0.5 * (2 * p[i][a] + (p[i + 1][a] - p[i - 1][a]) * t + (2 * p[i - 1][a] - 5 * p[i][a] + 4 * p[i + 1][a] - p[i + 2][a]) * t * t
                                    + (3 * p[i][a] - p[i - 1][a] - 3 * p[i + 1][a] + p[i + 2][a]) * t ** 3) for a in (0, 1)))
    out.append(pts[-1])
    for i, (x, y) in enumerate(out):
        r = (w0 + (w1 - w0) * i / len(out)) / 2
        d.ellipse([x - r, y - r, x + r, y + r], fill=fill)


def smooth(pts, n=24):
    out = []; m = len(pts)
    for i in range(m):
        a, b, c, e = pts[i - 1], pts[i], pts[(i + 1) % m], pts[(i + 2) % m]
        for k in range(n):
            t = k / n
            out.append(tuple(0.5 * (2 * b[j] + (c[j] - a[j]) * t + (2 * a[j] - 5 * b[j] + 4 * c[j] - e[j]) * t * t + (3 * b[j] - a[j] - 3 * c[j] + e[j]) * t ** 3) for j in (0, 1)))
    return out


def scene(size=N):
    im = Image.new("RGB", (N, N)); px = ImageDraw.Draw(im)
    for y in range(N):                                                    # dusk sky
        t = min(1.0, y / (N * 0.72))
        a, b = (38, 62, 58), (226, 150, 66)
        px.line([(0, y), (N, y)], fill=tuple(int(a[i] + (b[i] - a[i]) * t ** 1.7) for i in range(3)))
    def ridge(base, amp, col, trees, seed):
        pts = [(0, N)]
        for x in range(0, N + 1, 8):
            y = base + amp * (math.sin(x * 0.0031 + seed) * 0.6 + math.sin(x * 0.0077 + seed * 2.3) * 0.4)
            pts.append((x, y))
        px.polygon(pts + [(N, N)], fill=col)
        if trees:
            for k in range(trees):
                x = (k + 0.5 + 0.35 * math.sin(k * 12.9 + seed)) * N / trees; h = 190 + 90 * math.sin(k * 7.7 + seed)
                y = base + amp * (math.sin(x * 0.0031 + seed) * 0.6 + math.sin(x * 0.0077 + seed * 2.3) * 0.4) + 20
                for j in range(4):
                    w = h * (0.13 + 0.075 * j); top = y - h + h * 0.2 * j
                    px.polygon([(x, top), (x - w, top + h * 0.38), (x + w, top + h * 0.38)], fill=col)
    ridge(1290, 90, (92, 92, 66), 0, 1.0)
    ridge(1470, 70, (48, 66, 52), 15, 2.2)
    ridge(1760, 60, (24, 38, 31), 0, 4.0)
    return im


def stag(d, cx, cy, s, col):
    P = lambda x, y, m: (cx + x * s * m, cy + y * s)
    neck = [(58, -10), (96, 120), (150, 270), (214, 430), (0, 440)]
    d.polygon([P(x, y, 1) for x, y in neck] + [P(x, y, -1) for x, y in neck[-2::-1]], fill=NECK)
    for m in (-1, 1):
        stroke(d, [P(*q, m) for q in [(34, -128), (62, -190), (128, -238), (188, -300), (200, -392), (160, -470)]], 40 * s, 14 * s, col)      # main beam
        for q in ([(74, -200), (66, -262), (40, -318)], [(150, -256), (140, -330), (104, -408)], [(196, -330), (246, -372), (268, -436)]):
            stroke(d, [P(*r, m) for r in q], 28 * s, 8 * s, col)
        d.polygon(smooth([P(*q, m) for q in [(58, -84), (128, -146), (222, -150), (196, -88), (120, -48), (66, -40)]]), fill=col)              # ear
    face = [(0, -150), (46, -136), (76, -84), (74, -20), (54, 60), (44, 130), (36, 172), (0, 190)]
    d.polygon(smooth([P(x, y, 1) for x, y in face] + [P(x, y, -1) for x, y in face[-2:0:-1]]), fill=col)


def emblem():
    """The round scope picture, with everything outside the scope left clear."""
    im = scene().convert("RGBA"); d = ImageDraw.Draw(im); c = N // 2
    stag(d, c, 1150, 1.62, DARK)
    # muzzle and eyes, just enough to read as a face
    for m in (-1, 1): d.ellipse([c + m * 78 - 15, 1064 - 13, c + m * 78 + 15, 1064 + 13], fill=ORANGE)
    d.ellipse([c - 46, 1392, c + 46, 1444], fill=(58, 70, 60))
    R = 900
    mask = Image.new("L", (N, N), 0); ImageDraw.Draw(mask).ellipse([c - R, c - R, c + R, c + R], fill=255)
    shade = Image.new("L", (N, N), 170); ImageDraw.Draw(shade).ellipse([c - R + 90, c - R + 90, c + R - 90, c + R - 90], fill=0)
    im.paste((0, 0, 0, 255), (0, 0), shade.filter(ImageFilter.GaussianBlur(70)))
    out = Image.new("RGBA", (N, N), (0, 0, 0, 0)); out.paste(im, (0, 0), mask)
    d = ImageDraw.Draw(out)
    for a, b in (((c - R, c), (c - 560, c)), ((c + 560, c), (c + R, c)), ((c, c + 640), (c, c + R)), ((c, c - R), (c, c - 760))): d.line([a, b], fill=(10, 14, 12, 255), width=34)
    d.ellipse([c - R - 62, c - R - 62, c + R + 62, c + R + 62], outline=(14, 19, 17, 255), width=120)
    d.ellipse([c - R - 62, c - R - 62, c + R + 62, c + R + 62], outline=ORANGE + (255,), width=26)
    return out


if __name__ == "__main__":
    e = emblem(); icon = e.resize((1024, 1024), Image.LANCZOS)
    icon.save("icon.png"); icon.save("icon.ico", sizes=[(k, k) for k in (16, 24, 32, 48, 64, 128, 256)])
    sp = Image.new("RGBA", (1600, 900), (30, 38, 40, 255)); em = e.resize((430, 430), Image.LANCZOS); sp.alpha_composite(em, (585, 150))
    d = ImageDraw.Draw(sp); import os
    f = ImageFont.truetype("assets/fonts/title.ttf", 92) if os.path.exists("assets/fonts/title.ttf") else ImageFont.load_default(92)
    w1, w2 = d.textlength("HUNTER ", f), d.textlength("SIM", f); x = 800 - (w1 + w2) / 2
    d.text((x, 640), "HUNTER ", CREAM, f); d.text((x + w1, 640), "SIM", ORANGE, f)
    sp.convert("RGB").save("splash.png")
    sheet = Image.new("RGB", (1500, 560), (200, 200, 205)); x = 20
    for k in (512, 256, 128, 64, 48, 32, 16):
        sheet.paste(icon.resize((k, k), Image.LANCZOS), (x, 24), icon.resize((k, k), Image.LANCZOS)); x += k + 20
    sheet.save(os.path.join(os.environ.get("TEMP", "."), "icon_sheet.png"))
