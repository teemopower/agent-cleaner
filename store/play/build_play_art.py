"""Google Play art for Agent Cleaner: framed phone screenshots (1080x1920), feature graphic (1024x500), icon (512)."""
import sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

SNAP = sys.argv[1]      # folder with Paparazzi renders
ICON = sys.argv[2]      # 1024 icon png
OUT = sys.argv[3]
PAPER, INK, PINE, SPARK = (246, 242, 233), (26, 34, 31), (22, 114, 85), (244, 132, 46)
BOLD = "/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf"
SEMI = "/usr/share/fonts/opentype/inter/Inter-SemiBold.otf"
W, H = 1080, 1920
CARDS = [
    ("agent", "YOUR AGENT", "Free up space,\nyou approve it"),
    ("lookalikes", "LOOKALIKES", "It keeps\nthe best shot"),
    ("shelves", "SHELVES", "Every kind of\nclutter, sorted"),
    ("twins", "DUPLICATES", "Copies cleared,\nalways free"),
    ("heavy", "HEAVY VIDEOS", "Find the files\neating space"),
    ("settings", "ONE PRICE", "No subscription.\nEver."),
]
for i, (name, tag, line) in enumerate(CARDS, 1):
    card = Image.new("RGB", (W, H), PAPER)
    d = ImageDraw.Draw(card)
    d.ellipse([W - 300, -190, W + 140, 250], fill=PINE if i % 2 else SPARK)
    d.text((76, 120), tag, font=ImageFont.truetype(SEMI, 36), fill=SPARK if i % 2 else PINE)
    d.multiline_text((72, 172), line, font=ImageFont.truetype(BOLD, 92), fill=INK, spacing=8)
    screen = Image.open(f"{SNAP}/com.adaptationapps.agentcleaner_StoreShots_{name}_{name}.png").convert("RGB")
    sw = 700; sh = int(screen.height * sw / screen.width)
    screen = screen.resize((sw, sh), Image.LANCZOS)
    x, y = (W - sw) // 2, 470
    mask = Image.new("L", (sw, sh), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, sw, sh], radius=56, fill=255)
    shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle([x - 6, y + 20, x + sw + 6, y + sh + 34], radius=64, fill=(26, 34, 31, 70))
    card = Image.alpha_composite(card.convert("RGBA"), shadow.filter(ImageFilter.GaussianBlur(26))).convert("RGB")
    ImageDraw.Draw(card).rounded_rectangle([x - 12, y - 12, x + sw + 12, y + sh + 12], radius=66, fill=INK)
    card.paste(screen, (x, y), mask)
    card.save(f"{OUT}/phone-{i}-{name}.png")

# feature graphic
fg = Image.new("RGB", (1024, 500), PAPER)
d = ImageDraw.Draw(fg)
d.ellipse([790, -200, 1220, 230], fill=PINE)
d.ellipse([880, 330, 1140, 590], fill=SPARK)
icon = Image.open(ICON).convert("RGBA").resize((210, 210), Image.LANCZOS)
m = Image.new("L", (210, 210), 0); ImageDraw.Draw(m).rounded_rectangle([0, 0, 210, 210], radius=48, fill=255)
d.rounded_rectangle([722, 132, 946, 356], radius=55, fill=PAPER)
fg.paste(icon, (729, 139), m)
d.text((64, 120), "Agent Cleaner", font=ImageFont.truetype(BOLD, 76), fill=INK)
d.multiline_text((66, 222), "Duplicates, lookalikes and heavy videos,\nfound for you. Nothing goes until you say so.",
                 font=ImageFont.truetype(SEMI, 27), fill=(70, 78, 74), spacing=10)
pf = ImageFont.truetype(SEMI, 25); label = "One price, no subscription"
pw = d.textlength(label, font=pf)
d.rounded_rectangle([66, 340, 66 + pw + 52, 400], radius=30, fill=SPARK)
d.text((92, 355), label, font=pf, fill="white")
fg.save(f"{OUT}/feature-1024x500.png")

Image.open(ICON).convert("RGB").resize((512, 512), Image.LANCZOS).save(f"{OUT}/icon-512.png")
print("done")
