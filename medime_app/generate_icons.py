"""Generate MediMe launcher icons at all required Android densities."""
import os, math
from PIL import Image, ImageDraw, ImageFont

RES = r"c:\Users\moham\.gemini\antigravity\scratch\medime\medime_app\android\app\src\main\res"

SIZES = {
    "mipmap-mdpi":    48,
    "mipmap-hdpi":    72,
    "mipmap-xhdpi":   96,
    "mipmap-xxhdpi":  144,
    "mipmap-xxxhdpi": 192,
}

PRIMARY   = (37, 99, 235)   # #2563eb — MediMe brand blue
PRIMARY_D = (29, 78, 216)   # slightly darker for gradient feel
WHITE     = (255, 255, 255)
BG        = (255, 255, 255)

def make_icon(size: int) -> Image.Image:
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # ── Rounded-square background (like modern Android icons) ────────────────
    radius = size * 0.22
    draw.rounded_rectangle([0, 0, size - 1, size - 1], radius=radius,
                            fill=PRIMARY)

    # ── White medical cross ──────────────────────────────────────────────────
    # Cross arms: thickness = 20% of size, length = 60% of size, centred
    arm_w  = round(size * 0.20)
    arm_l  = round(size * 0.60)
    cx     = size // 2
    cy     = size // 2
    pad    = round(size * 0.08)   # slight inset from background edge

    # Horizontal arm
    draw.rounded_rectangle(
        [cx - arm_l // 2, cy - arm_w // 2,
         cx + arm_l // 2, cy + arm_w // 2],
        radius=arm_w // 2, fill=WHITE)
    # Vertical arm
    draw.rounded_rectangle(
        [cx - arm_w // 2, cy - arm_l // 2,
         cx + arm_w // 2, cy + arm_l // 2],
        radius=arm_w // 2, fill=WHITE)

    return img

for folder, size in SIZES.items():
    out_dir = os.path.join(RES, folder)
    os.makedirs(out_dir, exist_ok=True)
    icon = make_icon(size)
    path = os.path.join(out_dir, "ic_launcher.png")
    icon.save(path, "PNG")
    # Also save round variant (same image — rounded square already looks round)
    path_round = os.path.join(out_dir, "ic_launcher_round.png")
    icon.save(path_round, "PNG")
    print(f"  {folder}/{size}x{size} -> {path}")

# ── Adaptive icon foreground (208 dp canvas, safe zone = 66 dp centred) ─────
fg_size = 432    # xxxhdpi adaptive foreground
fg = Image.new("RGBA", (fg_size, fg_size), (0, 0, 0, 0))
draw = ImageDraw.Draw(fg)
# Draw cross on transparent background (background layer is solid blue)
arm_w = round(fg_size * 0.20)
arm_l = round(fg_size * 0.58)
cx = cy = fg_size // 2
draw.rounded_rectangle([cx - arm_l//2, cy - arm_w//2, cx + arm_l//2, cy + arm_w//2],
                        radius=arm_w//2, fill=WHITE)
draw.rounded_rectangle([cx - arm_w//2, cy - arm_l//2, cx + arm_w//2, cy + arm_l//2],
                        radius=arm_w//2, fill=WHITE)
fg_dir = os.path.join(RES, "mipmap-xxxhdpi")
fg.save(os.path.join(fg_dir, "ic_launcher_foreground.png"), "PNG")
print(f"  Adaptive foreground saved")

print("\nAll icons generated.")
