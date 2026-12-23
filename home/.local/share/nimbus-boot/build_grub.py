#!/usr/bin/env python3
"""Nimbus GRUB theme generator — matches hyprlock / tide-island (dark glass, JetBrains Mono,
wallpaper-derived pink→violet→periwinkle accents).

usage: build_grub.py <wallpaper> <outdir> [accent accent2 accent3]
Everything static (title, glass panel, hints) is baked into background.png so it is
anti-aliased; only the menu items and the countdown use GRUB's 1-bit PF2 fonts.
"""
import json, os, subprocess, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageEnhance

W, H = 1920, 1080
FONTS = "/usr/share/fonts/TTF"
F_REG = f"{FONTS}/JetBrainsMono-Medium.ttf"
F_BOLD = f"{FONTS}/JetBrainsMono-Bold.ttf"
F_XB = f"{FONTS}/JetBrainsMono-ExtraBold.ttf"
F_NERD = f"{FONTS}/JetBrainsMonoNerdFont-Regular.ttf"

TEXT = (245, 245, 247)

# layout (shared with theme.txt)
PANEL_W, ITEM_H, ITEM_GAP, ITEMS, PAD = 720, 56, 10, 3, 26
PANEL_X = (W - PANEL_W) // 2
PANEL_Y = 432
PANEL_H = PAD * 2 + ITEMS * ITEM_H + (ITEMS - 1) * ITEM_GAP
CAP = ITEM_H // 2                       # pill end-cap radius
MENU_X = PANEL_X + PAD + CAP            # caps of the selection pill sit outside the item box
MENU_W = PANEL_W - 2 * (PAD + CAP)


def hexrgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def font(path, size):
    return ImageFont.truetype(path, size)


def rounded_mask(size, box, r, scale=4):
    """Anti-aliased rounded-rect mask (supersampled)."""
    w, h = size
    m = Image.new("L", (w * scale, h * scale), 0)
    x0, y0, x1, y1 = (v * scale for v in box)
    ImageDraw.Draw(m).rounded_rectangle((x0, y0, x1 - 1, y1 - 1), r * scale, fill=255)
    return m.resize(size, Image.LANCZOS)


def centered_text(img, y, text, fnt, fill, shadow=True, x=None):
    d = ImageDraw.Draw(img)
    l, t, r, b = d.textbbox((0, 0), text, font=fnt)
    tx = (W - (r - l)) // 2 - l if x is None else x
    if shadow:
        sh = Image.new("RGBA", img.size, (0, 0, 0, 0))
        ImageDraw.Draw(sh).text((tx, y), text, font=fnt, fill=(0, 0, 0, 150))
        img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(6)))
    ImageDraw.Draw(img).text((tx, y), text, font=fnt, fill=fill)


def gradient_h(size, stops):
    """Horizontal multi-stop gradient, stops = list of rgb tuples."""
    w, h = size
    g = Image.new("RGB", (w, 1))
    n = len(stops) - 1
    for x in range(w):
        t = x / max(1, w - 1) * n
        i = min(int(t), n - 1)
        f = t - i
        a, b = stops[i], stops[i + 1]
        g.putpixel((x, 0), tuple(round(a[k] + (b[k] - a[k]) * f) for k in range(3)))
    return g.resize((w, h))


def build_background(wall, accents):
    bg = Image.open(wall).convert("RGB")
    # cover-fit to 1920x1080
    s = max(W / bg.width, H / bg.height)
    bg = bg.resize((round(bg.width * s), round(bg.height * s)), Image.LANCZOS)
    l, t = (bg.width - W) // 2, (bg.height - H) // 2
    bg = bg.crop((l, t, l + W, t + H))

    sharp = ImageEnhance.Brightness(bg).enhance(0.62)
    sharp = ImageEnhance.Color(sharp).enhance(1.12)
    img = sharp.convert("RGBA")

    # soft vignette, darker at top (title) and bottom (hints)
    vig = Image.new("L", (W, H), 0)
    vd = ImageDraw.Draw(vig)
    for y in range(H):
        e = max(0.0, 1 - y / 360) * 120 + max(0.0, (y - H + 260) / 260) * 140
        vd.line((0, y, W, y), fill=int(min(200, e)))
    img = Image.composite(Image.new("RGBA", (W, H), (8, 8, 14, 255)), img, vig)

    # ── frosted glass panel (real blur of what's behind it) ──
    glass = bg.filter(ImageFilter.GaussianBlur(28))
    glass = ImageEnhance.Brightness(glass).enhance(0.42).convert("RGBA")
    glass.alpha_composite(Image.new("RGBA", (W, H), (28, 28, 30, 120)))
    box = (PANEL_X, PANEL_Y, PANEL_X + PANEL_W, PANEL_Y + PANEL_H)
    # halo in the accent colour behind the panel
    halo = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    hm = rounded_mask((W, H), (box[0] - 10, box[1] - 10, box[2] + 10, box[3] + 10), 40)
    halo_col = gradient_h((W, H), [accents[0], accents[1], accents[2]]).convert("RGBA")
    halo_col.putalpha(hm.point(lambda v: v * 0.32))
    img.alpha_composite(halo_col.filter(ImageFilter.GaussianBlur(46)))
    # drop shadow
    sh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sh.putalpha(rounded_mask((W, H), (box[0], box[1] + 14, box[2], box[3] + 14), 30).point(lambda v: v * 0.55))
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(26)))
    img = Image.composite(glass, img, rounded_mask((W, H), box, 30))
    # rim: bright 1.5px outline, a touch brighter on top
    rim = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    outer = rounded_mask((W, H), box, 30)
    inner = rounded_mask((W, H), (box[0] + 1.5, box[1] + 1.5, box[2] - 1.5, box[3] - 1.5), 28.5)
    ring = Image.composite(Image.new("L", (W, H), 0), outer, inner)
    topfade = Image.linear_gradient("L").resize((W, PANEL_H)).transpose(Image.FLIP_TOP_BOTTOM)
    fade = Image.new("L", (W, H), 0)
    fade.paste(topfade.point(lambda v: 60 + v * 0.75), (0, PANEL_Y))
    rim.paste((245, 245, 247, 255), (0, 0), Image.composite(ring, Image.new("L", (W, H), 0), fade).point(lambda v: v * 0.30))
    img.alpha_composite(rim)

    # ── title block (mirrors hyprlock: small line, huge ExtraBold word) ──
    host = open("/etc/hostname").read().strip() or "arch"
    centered_text(img, 120, "choose a system to boot", font(F_REG, 26), TEXT + (158,))
    big = font(F_XB, 132)
    # gradient-filled wordmark
    d = ImageDraw.Draw(img)
    l, t, r, b = d.textbbox((0, 0), host, font=big)
    tx, ty = (W - (r - l)) // 2 - l, 168
    m = Image.new("L", (W, H), 0)
    ImageDraw.Draw(m).text((tx, ty), host, font=big, fill=255)
    sh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sh.putalpha(m.point(lambda v: v * 0.6))
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(10)))
    wtxt = Image.new("RGBA", (W, H), TEXT + (255,))
    grad = gradient_h((r - l + 40, 1), [TEXT, TEXT, accents[1], accents[0]]).resize((r - l + 40, H))
    wtxt.paste(grad, (tx + l - 20, 0))
    wtxt.putalpha(m)
    img.alpha_composite(wtxt)
    arch_line = "\uf303  Arch Linux"
    centered_text(img, ty + 178, arch_line, font(F_NERD, 22), TEXT + (110,), shadow=True)

    # ── key hints, bottom ──
    hints = "↑ ↓  select      ⏎  boot      e  edit      c  console"
    centered_text(img, H - 72, hints, font(F_REG, 19), TEXT + (96,))
    return img.convert("RGB")


def build_pixmaps(out, accents):
    # selected item pill: w / c / e slices, height = ITEM_H, vertical gradient → stretches cleanly
    S = 4
    full_w = 2 * CAP + 8
    big = Image.new("RGBA", (full_w * S, ITEM_H * S), (0, 0, 0, 0))
    mask = rounded_mask((full_w * S, ITEM_H * S), (0, 0, full_w * S, ITEM_H * S), CAP * S, scale=1)
    a0, a1 = accents[0], accents[1]
    fill = Image.new("RGBA", big.size)
    fd = ImageDraw.Draw(fill)
    for y in range(big.height):
        f = y / (big.height - 1)
        c = tuple(round(a0[k] * (1 - f) + a1[k] * f) for k in range(3))
        fd.line((0, y, big.width, y), fill=c + (235,))
    big = Image.composite(fill, big, mask)
    # glossy top highlight + rim
    inner = rounded_mask(big.size, (S * 1.5, S * 1.5, big.width - S * 1.5, big.height - S * 1.5), (CAP - 1.5) * S, scale=1)
    ring = Image.composite(Image.new("L", big.size, 0), mask, inner)
    rim = Image.new("RGBA", big.size, (255, 255, 255, 0))
    rim.putalpha(ring.point(lambda v: v * 0.45))
    big.alpha_composite(rim)
    gloss = Image.new("RGBA", big.size, (255, 255, 255, 0))
    gm = Image.linear_gradient("L").resize(big.size).transpose(Image.FLIP_TOP_BOTTOM).point(lambda v: max(0, v - 150) * 0.35)
    gloss.putalpha(Image.composite(gm, Image.new("L", big.size, 0), inner))
    big.alpha_composite(gloss)
    pill = big.resize((full_w, ITEM_H), Image.LANCZOS)
    pill.crop((0, 0, CAP, ITEM_H)).save(f"{out}/select_w.png")
    pill.crop((CAP + 2, 0, CAP + 6, ITEM_H)).save(f"{out}/select_c.png")
    pill.crop((CAP + 8, 0, full_w, ITEM_H)).save(f"{out}/select_e.png")

    # countdown bar: track + highlight, 8px tall rounded
    def bar(name, col, alpha):
        bh = 8
        b = Image.new("RGBA", (bh * 4 * 3, bh * 4), (0, 0, 0, 0))
        m = rounded_mask(b.size, (0, 0, b.width, b.height), bh * 2, scale=1)
        b = Image.composite(Image.new("RGBA", b.size, col + (alpha,)), b, m).resize((bh * 3, bh), Image.LANCZOS)
        b.crop((0, 0, bh // 2, bh)).save(f"{out}/{name}_w.png")
        b.crop((bh, 0, bh * 2, bh)).save(f"{out}/{name}_c.png")
        b.crop((bh * 3 - bh // 2, 0, bh * 3, bh)).save(f"{out}/{name}_e.png")
    bar("progress_bar", TEXT, 34)
    bar("progress_highlight", accents[0], 255)


def build_icons(out):
    os.makedirs(f"{out}/icons", exist_ok=True)
    glyphs = {"arch": "\uf303", "uki": "\uf303", "linux": "\uf17c", "gnu-linux": "\uf17c",
              "windows": "\uf17a", "efi": "\U000f0493", "uefi": "\U000f0493",
              "settings": "\U000f0493", "recovery": "\U000f0453", "memtest": "\U000f035b"}
    f = font(F_NERD, 104)
    for name, g in glyphs.items():
        im = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        l, t, r, b = d.textbbox((0, 0), g, font=f)
        d.text(((128 - (r - l)) / 2 - l, (128 - (b - t)) / 2 - t), g, font=f, fill=TEXT + (255,))
        im.resize((32, 32), Image.LANCZOS).save(f"{out}/icons/{name}.png")


THEME = """# Nimbus — GRUB theme matching hyprlock / tide-island. Generated by build_grub.py.
desktop-image: "background.png"
desktop-color: "#0e0e14"
title-text: ""
message-font: "Nimbus Regular 20"
message-color: "#f5f5f7"
terminal-font: "Nimbus Regular 20"
terminal-box: "terminal_box_*.png"
terminal-left: "{tl}"
terminal-top: "{tt}"
terminal-width: "{tw}"
terminal-height: "{th}"
terminal-border: "0"

+ boot_menu {{
    left = {mx}
    top = {my}
    width = {mw}
    height = {mh}
    item_font = "Nimbus Regular 22"
    selected_item_font = "Nimbus Bold 22"
    item_color = "#f5f5f79e"
    selected_item_color = "#ffffff"
    icon_width = 32
    icon_height = 32
    item_icon_space = 18
    item_height = {ih}
    item_padding = 0
    item_spacing = {ig}
    selected_item_pixmap_style = "select_*.png"
    scrollbar = false
    scrollbar_width = 0
}}

+ progress_bar {{
    id = "__timeout__"
    left = {px}
    top = {py}
    width = 360
    height = 8
    show_text = false
    bar_style = "progress_bar_*.png"
    highlight_style = "progress_highlight_*.png"
}}

+ label {{
    id = "__timeout__"
    left = 0
    top = {ly}
    width = 100%
    align = "center"
    font = "Nimbus Regular 20"
    color = "#f5f5f79e"
    text = "booting in %d s"
}}
"""


def main():
    wall, out = sys.argv[1], sys.argv[2]
    if len(sys.argv) >= 6:
        accents = [hexrgb(a) for a in sys.argv[3:6]]
    else:
        accents = [hexrgb("#d864b0"), hexrgb("#c274dc"), hexrgb("#8585e0")]
    os.makedirs(out, exist_ok=True)
    build_background(wall, accents).save(f"{out}/background.png", optimize=True)
    build_pixmaps(out, accents)
    build_icons(out)
    # terminal box (console 'c' / editor 'e'): dark glass, 9-slice
    for part in ("nw", "n", "ne", "w", "c", "e", "sw", "s", "se"):
        Image.new("RGBA", (8, 8), (14, 14, 20, 230)).save(f"{out}/terminal_box_{part}.png")
    for name, src, size in (("Regular", F_REG, 20), ("Regular", F_REG, 22), ("Bold", F_BOLD, 22)):
        subprocess.run(["grub-mkfont", "-n", "Nimbus", "-s", str(size),
                        "-r", "0x20-0x7E,0xA0-0x17F,0x2010-0x2027,0x2190-0x21FF,0x2500-0x257F,0x25A0-0x25FF",
                        "-o", f"{out}/nimbus-{name.lower()}-{size}.pf2", src],
                       check=True, stderr=subprocess.DEVNULL)
    with open(f"{out}/theme.txt", "w") as fh:
        fh.write(THEME.format(
            mx=MENU_X, my=PANEL_Y + PAD, mw=MENU_W, mh=PANEL_H - 2 * PAD, ih=ITEM_H, ig=ITEM_GAP,
            px=(W - 360) // 2, py=PANEL_Y + PANEL_H + 46, ly=PANEL_Y + PANEL_H + 70,
            tl=160, tt=120, tw=W - 320, th=H - 240))
    print("grub theme ->", out)


if __name__ == "__main__":
    main()
