"""
Generate MediMe launcher icon — white circle, teal ECG path + wordmark.
Matches the website nav logo: ECG stroke #2dd4bf on white, "MediMe" text.
"""
from PIL import Image, ImageDraw, ImageFont
import math, os, sys

SIZE = 1024
RADIUS = 480
out_dir = os.path.join(os.path.dirname(os.path.abspath(__file__)), "medime_app", "assets", "images")
os.makedirs(out_dir, exist_ok=True)


def make_logo(bg, ecg_color, text_color, em_color, filename):
    img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # Circle background
    cx, cy = SIZE // 2, SIZE // 2
    draw.ellipse(
        [cx - RADIUS, cy - RADIUS, cx + RADIUS, cy + RADIUS],
        fill=bg,
    )

    # ECG path — viewBox 0 0 90 72, scaled to fill upper ~55% of circle
    VW, VH = 90, 72
    TW = int(SIZE * 0.72)
    TH = int(TW * VH / VW)
    OX = (SIZE - TW) / 2
    OY = int(SIZE * 0.15)

    def sp(vx, vy):
        return (OX + vx * TW / VW, OY + vy * TH / VH)

    pts = [sp(*p) for p in [
        (8, 64), (8, 8), (30, 44), (35, 44),
        (38, 24), (44, 63), (49, 44), (54, 44),
        (82, 8), (82, 64),
    ]]

    lw = max(14, int(SIZE * 0.028))
    for i in range(len(pts) - 1):
        draw.line([pts[i], pts[i + 1]], fill=ecg_color, width=lw)

    # Rounded line caps
    for pt in pts:
        r = lw // 2
        draw.ellipse([pt[0]-r, pt[1]-r, pt[0]+r, pt[1]+r], fill=ecg_color)

    # Wordmark — "Medi" + "Me" (em color accent)
    text_y = int(SIZE * 0.64)
    font_size = int(SIZE * 0.165)

    try:
        # Try to use Inter or a system bold font
        font_paths = [
            "C:/Windows/Fonts/arialbd.ttf",
            "C:/Windows/Fonts/calibrib.ttf",
            "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        ]
        font = None
        for fp in font_paths:
            if os.path.exists(fp):
                font = ImageFont.truetype(fp, font_size)
                break
        if font is None:
            font = ImageFont.load_default()
    except Exception:
        font = ImageFont.load_default()

    medi = "Medi"
    me = "Me"

    try:
        medi_w = font.getlength(medi)
        me_w = font.getlength(me)
    except Exception:
        medi_w = font_size * len(medi) * 0.6
        me_w = font_size * len(me) * 0.6

    total_w = medi_w + me_w
    start_x = (SIZE - total_w) / 2

    draw.text((start_x, text_y), medi, font=font, fill=text_color)
    draw.text((start_x + medi_w, text_y), me, font=font, fill=em_color)

    path = os.path.join(out_dir, filename)
    img.save(path, "PNG")
    print(f"Saved {path} ({SIZE}x{SIZE})")


# Light: white circle, teal ECG, dark text, teal accent "Me"
make_logo(
    bg=(255, 255, 255, 255),
    ecg_color=(0x2D, 0xD4, 0xBF, 255),
    text_color=(0x11, 0x18, 0x27, 255),
    em_color=(0x0D, 0x94, 0x88, 255),
    filename="app_logo.png",
)

# Dark: dark circle, brighter teal ECG, white text, teal accent "Me"
make_logo(
    bg=(0x07, 0x09, 0x0C, 255),
    ecg_color=(0x2D, 0xD4, 0xBF, 255),
    text_color=(0xF1, 0xF5, 0xF9, 255),
    em_color=(0x2D, 0xD4, 0xBF, 255),
    filename="app_logo_dark.png",
)
