"""
MediMe launcher icon — gradient circle, single bold heartbeat spike.
Readable at 48dp Android launcher size. Matches brand gradient #00C9A7→#1A7FFF.
"""
from PIL import Image, ImageDraw
import math, os

SIZE = 1024
RADIUS = 480
out_dir = os.path.join(os.path.dirname(os.path.abspath(__file__)), "medime_app", "assets", "images")
os.makedirs(out_dir, exist_ok=True)


def make_icon(grad_start, grad_end, filename):
    img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    cx, cy = SIZE // 2, SIZE // 2

    # Gradient circle — column by column
    for x in range(SIZE):
        t = x / (SIZE - 1)
        col = tuple(int(grad_start[k] + (grad_end[k] - grad_start[k]) * t) for k in range(3))
        chord = int(math.sqrt(max(0, RADIUS * RADIUS - (x - cx) ** 2)))
        if chord > 0:
            draw.line([(x, cy - chord), (x, cy + chord)], fill=(*col, 255))

    # Single heartbeat spike — flat baseline with one sharp QRS spike
    # Designed to be unambiguous at small sizes
    lw = int(SIZE * 0.055)   # thick stroke for legibility at small sizes
    pad = int(SIZE * 0.12)
    mid_y = int(SIZE * 0.52)  # baseline y

    spike_x = cx               # spike at center
    spike_top = int(SIZE * 0.18)   # peak height
    spike_bot = int(SIZE * 0.72)   # S-wave dip (short)

    pts = [
        (pad,               mid_y),             # left baseline start
        (int(SIZE * 0.30),  mid_y),             # baseline before spike
        (int(SIZE * 0.38),  int(SIZE * 0.60)),  # Q dip
        (spike_x,           spike_top),          # R peak (sharp up)
        (int(SIZE * 0.56),  spike_bot),          # S dip
        (int(SIZE * 0.64),  mid_y),             # back to baseline
        (SIZE - pad,        mid_y),             # right baseline end
    ]

    # Draw with round caps
    for i in range(len(pts) - 1):
        draw.line([pts[i], pts[i + 1]], fill=(255, 255, 255, 255), width=lw)
    for pt in pts:
        r = lw // 2
        draw.ellipse([pt[0]-r, pt[1]-r, pt[0]+r, pt[1]+r], fill=(255, 255, 255, 255))

    path = os.path.join(out_dir, filename)
    img.save(path, "PNG")
    print(f"Saved {path}")


# Light
make_icon((0x00, 0xC9, 0xA7), (0x1A, 0x7F, 0xFF), "app_logo.png")
# Dark (brighter teal → sky)
make_icon((0x2D, 0xD4, 0xBF), (0x60, 0xA5, 0xFA), "app_logo_dark.png")
