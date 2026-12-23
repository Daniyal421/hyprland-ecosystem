#!/usr/bin/env python3
"""wallwidget: colours for the bottom audio bars, taken from the wallpaper.

Usage: colors.py <wallpaper> [screen_w screen_h]  -> one JSON object:
  low, high   gradient for the bars (base -> tips)
  glow        soft colour for the glow under the bars
  mode        "dark" | "light"  (luma of the strip the bars sit on)
Looks at the bottom strip of the wallpaper (as awww crops it to the screen),
picks vivid wallpaper colours that stand apart from that strip.
Cached by path + mtime in ~/.cache/wallwidget/colors.json.
"""
import colorsys, json, os, sys

FALLBACK = {"low": "#0a84ff", "high": "#bf5af2", "glow": "#0a84ff", "mode": "dark"}


def hexc(rgb):
    return "#%02x%02x%02x" % tuple(int(max(0, min(255, round(v * 255)))) for v in rgb)


def hue_gap(a, b):
    d = abs(a - b) % 1.0
    return min(d, 1 - d)


def cover_crop(im, sw, sh):
    w, h = im.size
    if w / h > sw / sh:
        nw = round(h * sw / sh)
        x0 = (w - nw) // 2
        return im.crop((x0, 0, x0 + nw, h))
    nh = round(w * sh / sw)
    y0 = (h - nh) // 2
    return im.crop((0, y0, w, y0 + nh))


def analyse(path, sw, sh):
    from PIL import Image
    im = cover_crop(Image.open(path).convert("RGB"), sw, sh)
    im.thumbnail((320, 320))
    w, h = im.size
    strip = im.crop((0, int(h * 0.72), w, h))
    import numpy as np
    r, g, b = (np.asarray(strip, dtype=np.float64).reshape(-1, 3).mean(0) / 255).tolist()
    luma = 0.2126 * r + 0.7152 * g + 0.0722 * b
    sh_, _, ss = colorsys.rgb_to_hls(r, g, b)
    dark = luma < 0.55

    # candidates from the whole wallpaper, weighted towards the bottom strip
    cands = []
    for src, weight in ((im, 1.0), (strip, 1.4)):
        q = src.quantize(12, method=Image.Quantize.MEDIANCUT)
        pal = q.getpalette()
        total = src.size[0] * src.size[1]
        for count, idx in q.getcolors():
            c = [v / 255 for v in pal[idx * 3: idx * 3 + 3]]
            ch, cl, cs = colorsys.rgb_to_hls(*c)
            if cs < 0.10 or cl < 0.08 or cl > 0.95:
                continue
            gap = hue_gap(ch, sh_) if ss > 0.08 else 0.35
            cands.append((weight * (count / total) ** 0.5 * cs * (0.2 + 3.0 * gap), ch, cs))
    cands.sort(reverse=True)

    if cands:
        h1, s1 = cands[0][1], cands[0][2]
    else:  # greyscale wallpaper: cool blue, or complementary to a faint tint
        h1, s1 = ((sh_ + 0.5) % 1.0, 0.6) if ss > 0.05 else (0.58, 0.65)
    nxt = next(((ch, cs) for _, ch, cs in cands[1:] if 0.06 < hue_gap(ch, h1) < 0.35), None)
    h2, s2 = nxt if nxt else ((h1 + 0.08) % 1.0, s1)

    # keep the main hue well away from the strip's own hue
    if ss > 0.08 and hue_gap(h1, sh_) < 0.15:
        h1 = (sh_ + 0.5) % 1.0
    if ss > 0.08 and hue_gap(h2, sh_) < 0.12:
        h2 = (h1 + 0.08) % 1.0
    # strong saturation, lightness pushed away from the strip's luma
    sat = lambda s: max(0.72, min(0.95, s * 1.8))
    lo_l, hi_l = (0.66, 0.80) if dark else (0.34, 0.44)
    return {
        "low": hexc(colorsys.hls_to_rgb(h1, lo_l, sat(s1))),
        "high": hexc(colorsys.hls_to_rgb(h2, hi_l, sat(s2))),
        "glow": hexc(colorsys.hls_to_rgb(h1, 0.5, sat(s1))),
        "mode": "dark" if dark else "light",
        "luma": round(luma, 3),
    }


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else ""
    sw, sh = (int(sys.argv[2]), int(sys.argv[3])) if len(sys.argv) > 3 else (1920, 1080)
    if not os.path.isfile(path):
        print(json.dumps(FALLBACK))
        return
    key = "%s|%d|%dx%d|v2" % (path, int(os.path.getmtime(path)), sw, sh)
    cache = os.path.expanduser("~/.cache/wallwidget/colors.json")
    try:
        with open(cache) as f:
            store = json.load(f)
    except Exception:
        store = {}
    if key not in store:
        try:
            store[key] = analyse(path, sw, sh)
        except Exception as e:
            store[key] = dict(FALLBACK, error=str(e))
        store = dict(list(store.items())[-30:])
        os.makedirs(os.path.dirname(cache), exist_ok=True)
        with open(cache, "w") as f:
            json.dump(store, f)
    print(json.dumps(store[key]))


if __name__ == "__main__":
    main()
