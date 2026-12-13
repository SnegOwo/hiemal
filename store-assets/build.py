"""Build Hiemal store assets from real app captures.

Run: python store-assets/build.py
Reads captures from %TEMP%\\opencode\\*.png (1080x2400). Writes into this folder.
"""
import os
import sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
SHOTS = os.path.join(os.environ.get("TEMP", ""), "opencode")
FONTS = os.path.join(HERE, "..", "assets", "fonts")
POPPINS = os.path.join(FONTS, "Poppins-Bold.ttf")
GEIST = os.path.join(FONTS, "Geist-Variable.ttf")

BG = (17, 17, 17)
INK = (255, 255, 255)
MUTED = (140, 140, 140)
RIME = (72, 72, 72)

W, H = 1080, 1920


def geist(size, weight="Medium"):
    f = ImageFont.truetype(GEIST, size)
    f.set_variation_by_name(weight)
    return f


def grain(img, sigma=16, alpha=0.05):
    noise = Image.effect_noise(img.size, sigma).convert("L")
    tone = Image.new("RGB", img.size, (255, 255, 255))
    return Image.composite(tone, img, noise.point(lambda v: int(v * alpha)))


def shot_path(base):
    return base if os.path.isabs(base) else os.path.join(SHOTS, base)


def make_phone(path, inner_w, tilt=0.0):
    """Real screenshot in a black bezel, soft shadow, optional rotation."""
    im = Image.open(path).convert("RGB")
    wi = inner_w
    hi = round(wi * im.height / im.width)
    im = im.resize((wi, hi), Image.LANCZOS)
    bezel = max(12, round(wi * 0.05))
    radius = round(wi * 0.085)
    fw, fh = wi + 2 * bezel, hi + 2 * bezel

    frame = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
    d = ImageDraw.Draw(frame)
    d.rounded_rectangle([1, 1, fw - 2, fh - 2], radius=radius + bezel,
                        fill=(0, 0, 0, 255), outline=RIME + (255,), width=2)
    mask = Image.new("L", (wi, hi), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, wi - 1, hi - 1], radius=radius, fill=255)
    frame.paste(im, (bezel, bezel), mask)

    pad = 80
    canvas = Image.new("RGBA", (fw + 2 * pad, fh + 2 * pad), (0, 0, 0, 0))
    shadow = Image.new("L", canvas.size, 0)
    ImageDraw.Draw(shadow).rounded_rectangle(
        [pad, pad + 26, pad + fw, pad + fh + 26], radius=radius + bezel, fill=190)
    shadow = shadow.filter(ImageFilter.GaussianBlur(32))
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    layer.putalpha(shadow)
    canvas.alpha_composite(layer)
    canvas.alpha_composite(frame, (pad, pad))
    if tilt:
        canvas = canvas.rotate(tilt, expand=True, resample=Image.BICUBIC)
    return canvas


def fit_size(lines, path, max_w, start, minimum=44):
    size = start
    while size > minimum:
        f = ImageFont.truetype(path, size)
        if max(f.getlength(t) for t in lines) <= max_w:
            return size
        size -= 2
    return minimum


def text_block(lines, sub, size):
    """Render headline + subline as an RGBA strip, centered, returns image."""
    head = ImageFont.truetype(POPPINS, size)
    sub_f = geist(34)
    lead = round(size * 1.12)
    sub_lead = round(34 * 1.35)
    hh = lead * len(lines)
    gap = round(size * 0.34)
    height = hh + gap + sub_lead
    img = Image.new("RGBA", (W, height), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    y = 0
    for line in lines:
        d.text((W // 2, y + lead // 2), line, font=head, fill=INK + (255,), anchor="mm")
        y += lead
    y += gap
    if sub:
        d.text((W // 2, y + sub_lead // 2), sub, font=sub_f, fill=MUTED + (255,), anchor="mm")
    return img


def phone_shot(base, out, lines, sub, tilt=0.0, phone_on_top=False):
    inner = 572 if tilt else 600
    phone = make_phone(shot_path(base), inner, tilt)
    safe = W - 2 * 64
    size = fit_size(lines, POPPINS, safe, 78)
    txt = text_block(lines, sub, size)
    if not sub or txt.width == 0:
        pass
    assert txt.getbbox()[0] >= 64 and txt.getbbox()[2] <= W - 64, "headline out of safe zone"

    gap = 64 if phone_on_top else 60
    total = txt.height + gap + phone.height
    if total > H - 2 * 96:
        scale = (H - 2 * 96 - txt.height - gap) / phone.height
        phone = phone.resize((round(phone.width * scale), round(phone.height * scale)), Image.LANCZOS)
        total = txt.height + gap + phone.height

    canvas = Image.new("RGB", (W, H), BG)
    canvas = grain(canvas)
    y = (H - total) // 2
    assert y >= 96 and y + total <= H - 96, "text or phone inside safe margins"
    if phone_on_top:
        canvas.paste(phone, ((W - phone.width) // 2, y), phone)
        canvas.paste(txt, (0, y + phone.height + gap), txt)
        txt_top = y + phone.height + gap
    else:
        canvas.paste(txt, (0, y), txt)
        canvas.paste(phone, ((W - phone.width) // 2, y + txt.height + gap), phone)
        txt_top = y
    assert txt_top >= 96 and txt_top + txt.height <= H - 96, "text outside safe margins"
    canvas.save(os.path.join(HERE, out), optimize=True)


def snowflake(d, cx, cy, r, color=INK, w=4):
    import math
    for k in range(3):
        a = math.radians(60 * k)
        dx, dy = r * math.cos(a), r * math.sin(a)
        d.line([cx - dx, cy - dy, cx + dx, cy + dy], fill=color, width=w)
    for k in range(6):
        a = math.radians(60 * k)
        tx, ty = cx + r * 0.62 * math.cos(a), cy + r * 0.62 * math.sin(a)
        for s in (-1, 1):
            b = a + s * math.radians(35)
            d.line([tx, ty, tx + r * 0.3 * math.cos(b), ty + r * 0.3 * math.sin(b)],
                   fill=color, width=w)


def feature_graphic():
    w, h = 1024, 500
    canvas = Image.new("RGB", (w, h), BG)
    canvas = grain(canvas)
    phone = make_phone(shot_path("C:/Projects/SnegAL/store-assets/source-detail-erased.png"), 280, tilt=10.0)
    # frame top visible, right and bottom bleed off the canvas on purpose
    canvas.paste(phone, (640, -44), phone)
    d = ImageDraw.Draw(canvas)
    snowflake(d, 78, 136, 16, INK + (255,), 3)
    word = ImageFont.truetype(POPPINS, 92)
    d.text((48, 178), "hiemal", font=word, fill=INK)
    tag = geist(30)
    d.text((50, 296), "anime & manga, without the noise.", font=tag, fill=(190, 190, 190))
    kick = geist(26)
    d.text((50, 346), "seasonal · rankings · lists · forums", font=kick, fill=MUTED)
    canvas.save(os.path.join(HERE, "feature-graphic.png"), optimize=True)


SHOTS_MAP = [
    ("phone-01-home.png", "home_top_black.png",
     ["this season,", "sorted"], "airing now, ranked by score", 0.0, False),
    ("phone-02-detail.png", "C:/Projects/SnegAL/store-assets/source-detail-erased.png",
     ["know before", "you start"], "scores, studios and reviews", -7.0, True),
    ("phone-03-profile.png", "final19_profile.png",
     ["no account", "needed"], "your stats stay on this device", 0.0, False),
    ("phone-04-explore.png", "C:/Projects/SnegAL/ForAgents/redesign-screenshots/after-search.png",
     ["one search,", "every answer"], "anime, manga, people, clubs", 0.0, True),
    ("phone-05-settings.png", "settings_bento_lower.png",
     ["set it once,", "forget it"], "dubs, tabs, themes, storage", 6.5, False),
    ("phone-06-forums.png", "forum_no_line.png",
     ["same show,", "same people"], "forums, clubs, episode threads", 0.0, True),
    ("phone-07-connect.png", "C:/Projects/SnegAL/store-assets/source-mal-connect.png",
     ["your list,", "everywhere"], "connect once, sync stays optional", 0.0, False),
]


def main():
    want = set(sys.argv[1:])
    if not want or "feature-graphic.png" in want:
        feature_graphic()
    for out, base, lines, sub, tilt, top in SHOTS_MAP:
        if not want or out in want:
            phone_shot(base, out, lines, sub, tilt, top)
    for out in ["feature-graphic.png"] + [s[0] for s in SHOTS_MAP]:
        im = Image.open(os.path.join(HERE, out))
        print(out, im.size, im.mode)


if __name__ == "__main__":
    main()
