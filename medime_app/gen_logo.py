"""Generate MediMe launcher icons — gradient circle with ECG-cross mark.

Redesign: replaces the plain medical cross with an ECG heartbeat line.
The R-peak spike forms the vertical arm of a medical cross; a horizontal
bar at the apex completes the plus symbol. Light and dark variants use
the same gradient palette as the original.

Light:  #00C9A7 → #1A7FFF  (teal → blue)
Dark:   #2DD4BF → #60A5FA  (bright teal → sky, legible on #07090C splash)
"""
from PIL import Image, ImageDraw
import math, os

SIZE = 1024
out_dir = os.path.join(os.path.dirname(__file__), "assets", "images")
os.makedirs(out_dir, exist_ok=True)


def render_logo(c1, c2, filename):
    img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    cx, cy = SIZE // 2, SIZE // 2

    # Gradient circle — column-by-column left→right
    r = SIZE // 2
    for x in range(SIZE):
        t = x / (SIZE - 1)
        col = tuple(int(c1[k] + (c2[k] - c1[k]) * t) for k in range(3))
        chord = int(math.sqrt(max(0, r * r - (x - r) ** 2)))
        draw.line([(x, r - chord), (x, r + chord)], fill=(*col, 255))

    # ── ECG heartbeat mark ──────────────────────────────────────────
    lw = max(10, int(SIZE * 0.024))      # stroke thickness
    base_y = cy + int(SIZE * 0.08)       # baseline: 8% below centre

    x0 = cx - int(SIZE * 0.35)          # left terminus
    x1 = cx + int(SIZE * 0.35)          # right terminus
    span = x1 - x0

    rx = cx                              # R-peak x (centre)
    ry = base_y - int(SIZE * 0.32)      # R-peak y (height of spike)

    waypoints = [
        (x0,                            base_y),
        (x0 + int(span * 0.22),         base_y),
        (x0 + int(span * 0.28),         base_y - int(SIZE * 0.040)),   # P rise
        (x0 + int(span * 0.34),         base_y),                        # P fall
        (x0 + int(span * 0.40),         base_y),
        (x0 + int(span * 0.43),         base_y + int(SIZE * 0.040)),   # Q dip
        (rx,                             ry),                            # R apex
        (x0 + int(span * 0.57),         base_y + int(SIZE * 0.052)),   # S dip
        (x0 + int(span * 0.62),         base_y),
        (x0 + int(span * 0.70),         base_y),
        (x0 + int(span * 0.76),         base_y - int(SIZE * 0.072)),   # T rise
        (x0 + int(span * 0.83),         base_y),                        # T fall
        (x1,                            base_y),
    ]

    for i in range(len(waypoints) - 1):
        draw.line([waypoints[i], waypoints[i + 1]],
                  fill=(255, 255, 255, 255), width=lw)

    # Horizontal cross arm at R apex — forms the medical plus (+)
    arm = int(SIZE * 0.065)
    draw.rectangle(
        [rx - arm, ry - lw // 2, rx + arm, ry + lw // 2],
        fill=(255, 255, 255, 255),
    )

    img.save(os.path.join(out_dir, filename), "PNG")
    print(f"Saved {os.path.join(out_dir, filename)} ({SIZE}x{SIZE})")


render_logo((0x00, 0xC9, 0xA7), (0x1A, 0x7F, 0xFF), "app_logo.png")
render_logo((0x2D, 0xD4, 0xBF), (0x60, 0xA5, 0xFA), "app_logo_dark.png")
