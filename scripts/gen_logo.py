"""
MediMe launcher icon — gradient circle, uppercase M with integrated ECG spike.
The M outer strokes frame a clean QRS complex at the center valley.
Readable at 48dp Android launcher size. Matches brand gradient #00C9A7→#1A7FFF.
"""
from PIL import Image, ImageDraw
import math, os

SIZE = 1024
RADIUS = 480
out_dir = os.path.join(os.path.dirname(os.path.abspath(__file__)), "medime_app", "assets", "images")
os.makedirs(out_dir, exist_ok=True)


def draw_polyline(draw, pts, color, lw):
    for i in range(len(pts) - 1):
        draw.line([pts[i], pts[i + 1]], fill=color, width=lw)
    for pt in pts:
        r = lw // 2
        draw.ellipse([pt[0]-r, pt[1]-r, pt[0]+r, pt[1]+r], fill=color)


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

    # M + ECG logo. Coordinates in a 90×72 viewBox scaled to SIZE×SIZE.
    # Outer M frame: two verticals + inner diagonals meeting at center valley.
    # Center valley replaced by QRS complex (Q dip, sharp R spike, S dip).
    lw = int(SIZE * 0.062)
    sx = SIZE / 90
    sy = SIZE / 72

    def p(vx, vy):
        return (int(vx * sx), int(vy * sy))

    pts = [
        p(6,  66),   # bottom-left
        p(6,  6),    # up: left vertical
        p(30, 48),   # diagonal down: left slope of M
        p(36, 54),   # Q: small dip
        p(45, 6),    # R: sharp spike to top (ECG R wave)
        p(54, 54),   # S: dip back down
        p(60, 48),   # recover to right-center
        p(84, 6),    # diagonal up: right slope of M
        p(84, 66),   # down: right vertical
    ]

    draw_polyline(draw, pts, (255, 255, 255, 255), lw)

    path = os.path.join(out_dir, filename)
    img.save(path, "PNG")
    print(f"Saved {path}")


# Light
make_icon((0x00, 0xC9, 0xA7), (0x1A, 0x7F, 0xFF), "app_logo.png")
# Dark (brighter teal → sky)
make_icon((0x2D, 0xD4, 0xBF), (0x60, 0xA5, 0xFA), "app_logo_dark.png")
