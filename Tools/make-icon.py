"""Draws the app icon (1024 px): a numbered gold pin on a night-map grid.

    uv run --no-project --with pillow python Tools/make-icon.py

Writes Places/Assets.xcassets/AppIcon.appiconset/icon-1024.png and icon.png.
"""
from pathlib import Path

from PIL import Image, ImageDraw

SIZE, SCALE = 1024, 3
S = SIZE * SCALE
img = Image.new("RGB", (S, S), "#14161f")
d = ImageDraw.Draw(img)

# Streets: a slanted grid, like Midtown.
for i in range(-6, 14):
    x = i * 150 * SCALE
    d.line([(x, 0), (x + 330 * SCALE, S)], fill="#252938", width=26 * SCALE)
for j in range(-2, 12):
    y = j * 190 * SCALE
    d.line([(0, y + 120 * SCALE), (S, y)], fill="#252938", width=18 * SCALE)

# The route: dark casing, gold stroke, three stops.
route = [(250, 800), (430, 560), (640, 470), (780, 240)]
pts = [(x * SCALE, y * SCALE) for x, y in route]
d.line(pts, fill="#0b0b14", width=58 * SCALE, joint="curve")
d.line(pts, fill="#c98500", width=34 * SCALE, joint="curve")
for (x, y), r in zip(pts, (70, 54, 54, 92)):
    r *= SCALE
    d.ellipse([x - r, y - r, x + r, y + r], fill="#c98500", outline="#ffffff", width=14 * SCALE)

img = img.resize((SIZE, SIZE), Image.LANCZOS)
root = Path(__file__).resolve().parent.parent
img.save(root / "Places/Assets.xcassets/AppIcon.appiconset/icon-1024.png")
img.save(root / "icon.png")
print("icon written")
