"""Captioned picture: python whatsnew.py out.jpg "Title" img "caption" [img "caption" ...]"""
import sys
from PIL import Image, ImageDraw, ImageFont
out, title, rest = sys.argv[1], sys.argv[2], sys.argv[3:]; W, H, C, T, G = 640, 360, 44, 70, 10
B = ImageFont.truetype("C:/Windows/Fonts/segoeuib.ttf", 38); F = ImageFont.truetype("C:/Windows/Fonts/segoeui.ttf", 21)
n = len(rest) // 2; rows = -(-n // 3); im = Image.new("RGB", (3 * W + 4 * G, T + rows * (H + C + G) + G), (22, 26, 23)); d = ImageDraw.Draw(im)
d.text((G + 6, 10), title, font=B, fill=(240, 170, 70))
for i in range(n):
    p, cap = rest[2 * i], rest[2 * i + 1]; box = None
    if "@" in p: p, b = p.split("@"); box = tuple(int(v) for v in b.split(","))
    a = Image.open(p).convert("RGB"); a = a.crop(box) if box else a
    x, y = G + (i % 3) * (W + G), T + (i // 3) * (H + C + G)
    im.paste(a.resize((W, H), Image.LANCZOS), (x, y)); d.text((x + 6, y + H + 7), cap, font=F, fill=(230, 232, 228))
im.save(out, quality=90)
