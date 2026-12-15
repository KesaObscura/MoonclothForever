# CurseForge gallery images (1280x720), README/CurseForge images, the lead GIF and the GitHub social
# preview (1280x640) from the owner's in-game screenshots and video (English client), in the gallery
# style of the Forever series (as Full Mana Forever and Last Breath Forever; accent: the icon's teal).
# Usage: python3 tools/gallery.py <work dir>/   (Pillow, ffmpeg and the Inter fonts; not in the zip)
# The work dir holds images/<name>.png|jpg, video/<name>.mp4 and icon.png; results go to <work dir>/out/.
# SHOTS below names the source files and crops; a missing source skips its image.
import os, subprocess, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont
BASE = sys.argv[1].rstrip("/") + "/" if len(sys.argv) > 1 else "./"
W, H = 1280, 720
FONTS = "/usr/share/fonts/opentype/inter/"
HEAD, SUBF, NAME = FONTS + "InterDisplay-Bold.otf", FONTS + "Inter-Medium.otf", FONTS + "Inter-SemiBold.otf"
TOP, BOTTOM = (0x0D, 0x10, 0x18), (0x14, 0x1B, 0x2B)
ACCENT, GLOW, WHITE, SUB = (0x3C, 0xDC, 0xE6), (0x1A, 0x9C, 0xA8), (246, 244, 252), (0xA9, 0xB6, 0xD3)
ADDON = "Mooncloth Forever"

def background(h, glow_box):
    bg = Image.new("RGB", (W, h))
    d = ImageDraw.Draw(bg)
    for y in range(h):
        t = y / (h - 1)
        d.line([(0, y), (W, y)], fill=tuple(int(TOP[i] + (BOTTOM[i] - TOP[i]) * t) for i in range(3)))
    g = Image.new("L", (W, h), 0)
    x0, y0, x1, y1 = glow_box
    ImageDraw.Draw(g).ellipse((x0 - 60, y0 - 40, x1 + 60, y1 + 40), fill=95)
    g = g.filter(ImageFilter.GaussianBlur(90))
    return Image.composite(Image.new("RGB", (W, h), GLOW), bg, g)

def source(name):
    for ext in ("png", "jpg"):
        if os.path.exists(BASE + "images/%s.%s" % (name, ext)):
            return BASE + "images/%s.%s" % (name, ext)

def shot(name, box, scale, blur=()):
    im = Image.open(source(name)).convert("RGB")
    for b in blur: # every blur box covers a name or a chat line of someone else
        im.paste(im.crop(b).filter(ImageFilter.GaussianBlur(7)), b[:2])
    im = im.crop(box)
    assert scale <= 2, "crops are enlarged at most x2"
    return im.resize((round(im.width * scale), round(im.height * scale)), Image.LANCZOS)

def framed(bg, im, x, y):
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, im.width - 1, im.height - 1), 18, fill=255)
    sh = Image.new("RGBA", (im.width + 60, im.height + 60), (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle((30, 38, im.width + 30, im.height + 38), 18, fill=(0, 0, 0, 170))
    sh = sh.filter(ImageFilter.GaussianBlur(14))
    bg.paste(sh, (x - 30, y - 30), sh)
    bg.paste(im, (x, y), mask)
    ImageDraw.Draw(bg).rounded_rectangle((x - 1, y - 1, x + im.width, y + im.height), 19, outline=ACCENT, width=3)

def brand(bg, h):
    icon = Image.open(BASE + "icon.png").convert("RGBA").resize((36, 36), Image.LANCZOS)
    bg.paste(icon, (40, h - 56), icon)
    ImageDraw.Draw(bg).text((86, h - 48), ADDON, font=ImageFont.truetype(NAME, 18), fill=WHITE)

def make(out, title, subtitle, im, feature=False):
    size = 84 if feature else 58
    head_h = 40 + size + (44 if subtitle else 18)
    x, y = (W - im.width) // 2, head_h + (H - 70 - head_h - im.height) // 2
    bg = background(H, (x, y, x + im.width, y + im.height))
    d = ImageDraw.Draw(bg)
    d.text((56, 34), title, font=ImageFont.truetype(HEAD, size), fill=WHITE)
    if subtitle:
        d.text((58, 40 + size + 6), subtitle, font=ImageFont.truetype(SUBF, 26), fill=SUB)
    framed(bg, im, x, y)
    brand(bg, H)
    bg.save(BASE + "out/" + out, optimize=True)

def social(im):
    h = 640
    bg = background(h, (80, 40, 1200, 600))
    d = ImageDraw.Draw(bg)
    av = Image.open(BASE + "icon.png").convert("RGBA").resize((200, 200), Image.LANCZOS)
    bg.paste(av, (64, 48), av)
    d.text((300, 62), ADDON, font=ImageFont.truetype(HEAD, 72), fill=WHITE)
    d.text((304, 160), "Mooncloth cooldown on every character", font=ImageFont.truetype(SUBF, 30), fill=SUB)
    d.text((304, 202), "All your tailors and alts  ·  WoW: Forever", font=ImageFont.truetype(SUBF, 30), fill=SUB)
    framed(bg, im, (W - im.width) // 2, 300)
    bg.save(BASE + "out/social-preview.png", optimize=True)

def gif(video, start, length, box, width, out):
    # the lead GIF: the moment a tailor becomes ready (icon, flash, golden frame, chat line)
    x0, y0, x1, y1 = box
    vf = "crop=%d:%d:%d:%d,fps=15,scale=%d:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=128[p];[b][p]paletteuse=dither=bayer:bayer_scale=4" % (x1 - x0, y1 - y0, x0, y0, width)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", str(start), "-t", str(length), "-i", BASE + "video/" + video,
                    "-vf", vf, "-loop", "0", BASE + "out/" + out], check=True)
    assert os.path.getsize(BASE + "out/" + out) < 5 * 1024 * 1024, out + " over 5 MB"

def pair(parts, gap=26):
    # shots side by side, each with a caption under it
    ims = [(shot(*p[:3]), p[3]) for p in parts]
    f = ImageFont.truetype(SUBF, 24)
    out = Image.new("RGB", (sum(i.width for i, _ in ims) + gap * (len(ims) - 1), max(i.height for i, _ in ims) + 44), (16, 19, 28))
    x, d = 0, ImageDraw.Draw(out)
    for im, text in ims:
        out.paste(im, (x, 0))
        d.text((x + (im.width - d.textlength(text, font=f)) / 2, im.height + 8), text, font=f, fill=WHITE)
        x += im.width + gap
    return out

# filled in from the owner's shots of 15 Dec 2026 (English client, Temple of the Moon and Elwynn Forest):
# name: (source, crop box, scale); "combat": two shots with captions; GIFS: (video, start, length, box, width)
SHOTS = {
    "ready": ("120424", (660, 40, 1110, 420), 1.25),
    "tooltip": ("120804", (790, 70, 1250, 350), 1.45),
    "chat": ("121005", (30, 913, 470, 1052), 2.0),
    "moved": ("121025", (690, 40, 1110, 420), 1.25),
    "combat": [("fight_before", (250, 220, 1060, 620), 0.62, "Before the fight"), ("fight_during", (250, 220, 1060, 620), 0.62, "In the fight: out of the way")],
    "social": ("120424", (672, 140, 1170, 360), 1.15),
}
GIFS = {
    "mooncloth-ready.gif": ("ready.mp4", 5.6, 6.4, (620, 206, 1030, 545), 440),
    "mooncloth-made.gif": ("made.mp4", 10.4, 3.6, (780, 560, 1150, 800), 440),
}
os.makedirs(BASE + "out", exist_ok=True)
def have(k): return k in SHOTS and all(source(p[0]) for p in (SHOTS[k] if isinstance(SHOTS[k], list) else [SHOTS[k]]))
if have("ready"):
    make("01_mooncloth_ready.png", "Mooncloth is ready", "The icon shows on whichever character you play, with the tailor's name.", shot(*SHOTS["ready"]), feature=True)
if have("tooltip"):
    make("02_mooncloth_timer.png", "A timer for every tailor", "Hover the icon: \"Ready\" or the time each one still has to wait.", shot(*SHOTS["tooltip"]))
if have("chat"):
    make("03_list_in_chat.png", "/mcf: all your tailors", "Log in once on each tailor; every character of the account knows.", shot(*SHOTS["chat"]))
if have("combat"):
    make("04_hides_in_combat.png", "Out of the way in a fight", "The icon hides when a fight starts and comes back after it.", pair(SHOTS["combat"]))
if have("moved"):
    make("05_move_and_size.png", "Put it where you want", "Drag it, size it from 50 to 200 %, lock it.", shot(*SHOTS["moved"]))
if have("social"):
    social(shot(*SHOTS["social"]))
for out, (video, start, length, box, width) in GIFS.items():
    if os.path.exists(BASE + "video/" + video):
        gif(video, start, length, box, width, out)
