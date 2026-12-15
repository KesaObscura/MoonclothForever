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

# name: (source, crop box, scale, blur boxes) -- filled in from the owner's shots
SHOTS = {}
os.makedirs(BASE + "out", exist_ok=True)
def have(k): return k in SHOTS and source(SHOTS[k][0])
if have("ready"):
    make("01_mooncloth_ready.png", "Mooncloth is ready", "The icon shows on whichever character you play, with the tailor's name.", shot(*SHOTS["ready"]), feature=True)
if have("tooltip"):
    make("02_mooncloth_timer.png", "A timer for every tailor", "Hover the icon: \"Ready\" or the time each one still has to wait.", shot(*SHOTS["tooltip"]))
if have("chat"):
    make("03_list_in_chat.png", "/mcf: all your tailors", "Log in once on each tailor; every character of the account knows.", shot(*SHOTS["chat"]))
if have("moved"):
    make("04_move_and_size.png", "Put it where you want", "Drag it, size it from 50 to 200 %, lock it. It hides in combat.", shot(*SHOTS["moved"]))
if have("addons"):
    make("05_addon_list.png", "Part of the Forever series", "Small addons made for WoW Forever, in 9 languages.", shot(*SHOTS["addons"]))
if have("social"):
    social(shot(*SHOTS["social"]))
for out, (video, start, length, box, width) in (("mooncloth-ready.gif", SHOTS["gif"]),) if "gif" in SHOTS else ():
    if os.path.exists(BASE + "video/" + video):
        gif(video, start, length, box, width, out)
