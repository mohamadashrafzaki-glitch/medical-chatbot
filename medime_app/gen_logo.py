"""Generate MediMe launcher icon: teal-to-blue gradient circle with medical cross."""
from PIL import Image, ImageDraw
import math, os

SIZE = 1024
out_dir = os.path.join(os.path.dirname(__file__), "assets", "images")
os.makedirs(out_dir, exist_ok=True)

img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
draw = ImageDraw.Draw(img)

c1 = (0x00, 0xC9, 0xA7)
c2 = (0x1A, 0x7F, 0xFF)

r = SIZE // 2
for x in range(SIZE):
    t = x / (SIZE - 1)
    cr = int(c1[0] + (c2[0] - c1[0]) * t)
    cg = int(c1[1] + (c2[1] - c1[1]) * t)
    cb = int(c1[2] + (c2[2] - c1[2]) * t)
    chord = int(math.sqrt(max(0, r * r - (x - r) ** 2)))
    draw.line([(x, r - chord), (x, r + chord)], fill=(cr, cg, cb, 255))

arm_w = int(SIZE * 0.12)
arm_l = int(SIZE * 0.42)
cx, cy = SIZE // 2, SIZE // 2
for rect in [
    (cx - arm_w // 2, cy - arm_l // 2, cx + arm_w // 2, cy + arm_l // 2),
    (cx - arm_l // 2, cy - arm_w // 2, cx + arm_l // 2, cy + arm_w // 2),
]:
    draw.rectangle(rect, fill=(255, 255, 255, 255))

path = os.path.join(out_dir, "app_logo.png")
img.save(path, "PNG")
print(f"Saved {path} ({SIZE}x{SIZE})")
