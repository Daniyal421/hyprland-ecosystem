#!/usr/bin/env python3
"""Render Nimbus SDDM backgrounds + theme.conf from a wallpaper.
usage: build_sddm.py <wallpaper> <theme_dir> [accent accent2 accent3]"""
import sys
from PIL import Image, ImageEnhance, ImageFilter

wall, out = sys.argv[1], sys.argv[2]
acc = sys.argv[3:6] if len(sys.argv) >= 6 else ["#d864b0", "#c274dc", "#8585e0"]
W, H = 1920, 1080
im = Image.open(wall).convert("RGB")
s = max(W / im.width, H / im.height)
im = im.resize((round(im.width * s), round(im.height * s)), Image.LANCZOS)
l, t = (im.width - W) // 2, (im.height - H) // 2
im = im.crop((l, t, l + W, t + H))
ImageEnhance.Brightness(im).enhance(0.85).save(f"{out}/background.png", optimize=True)
# hyprlock: blur 3 passes x 8, brightness 0.55, contrast 0.95, vibrancy 0.18, noise
b = im.filter(ImageFilter.GaussianBlur(22))
b = ImageEnhance.Brightness(b).enhance(0.55)
b = ImageEnhance.Contrast(b).enhance(0.95)
b = ImageEnhance.Color(b).enhance(1.18)
noise = Image.effect_noise((W, H), 18).convert("RGB")
b = Image.blend(b, noise, 0.025)
b.save(f"{out}/background-blur.png", optimize=True)
with open(f"{out}/theme.conf", "w") as f:
    f.write(f"""[General]
background=background.png
backgroundBlur=background-blur.png
accent={acc[0]}
accent2={acc[1]}
accent3={acc[2]}
font=JetBrainsMono Nerd Font
clockFormat=HH:mm
dateFormat=dddd, d MMMM
subtitle=welcome back
""")
print("sddm theme ->", out)
