"""Places raw simulator screens on store cards: caption block on top, the screen below in a soft frame."""
import sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

SRC, OUT = sys.argv[1], sys.argv[2]
W, H = 1206, 2622
PAPER, INK, PINE, SPARK = (246, 242, 233), (26, 34, 31), (22, 114, 85), (244, 132, 46)
BOLD = "/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf"
SEMI = "/usr/share/fonts/opentype/inter/Inter-SemiBold.otf"
CARDS = [
    ("agent", "YOUR AGENT", "A cleanup plan\nyou approve"),
    ("review", "LOOKALIKES", "It keeps\nthe best shot"),
    ("shelves", "SHELVES", "Every kind of\nclutter, sorted"),
    ("swipe", "SWIPE", "Left to delete,\nright to keep"),
    ("tools", "TOOLS", "Shrink, merge\nand lock away"),
]
for i, (name, tag, line) in enumerate(CARDS, 1):
    card = Image.new("RGB", (W, H), PAPER)
    d = ImageDraw.Draw(card)
    d.ellipse([W - 330, -210, W + 150, 270], fill=PINE if i % 2 else SPARK)
    d.text((86, 150), tag, font=ImageFont.truetype(SEMI, 40), fill=SPARK if i % 2 else PINE)
    d.multiline_text((82, 214), line, font=ImageFont.truetype(BOLD, 112), fill=INK, spacing=10)
    screen = Image.open(f"{SRC}/{name}.png").convert("RGB")
    sw = 900; sh = int(screen.height * sw / screen.width)
    screen = screen.resize((sw, sh), Image.LANCZOS)
    mask = Image.new("L", (sw, sh), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, sw, sh], radius=92, fill=255)
    x, y = (W - sw) // 2, 610
    shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle([x - 6, y + 22, x + sw + 6, y + sh + 40], radius=100, fill=(26, 34, 31, 70))
    card = Image.alpha_composite(card.convert("RGBA"), shadow.filter(ImageFilter.GaussianBlur(30))).convert("RGB")
    ImageDraw.Draw(card).rounded_rectangle([x - 14, y - 14, x + sw + 14, y + sh + 14], radius=104, fill=INK)
    card.paste(screen, (x, y), mask)
    card.save(f"{OUT}/{i}-{name}.png")
print("framed", len(CARDS))
