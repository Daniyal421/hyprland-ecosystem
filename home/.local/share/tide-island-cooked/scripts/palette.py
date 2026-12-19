#!/usr/bin/env python3
"""cooked tide-island: pick island colours that contrast with the wallpaper.

Usage: palette.py <wallpaper-path>   -> prints one JSON object.
Looks at the strip of wallpaper directly behind the island (top centre), then
chooses accents from the wallpaper whose hue sits far from that backdrop, plus a
surface style (dark/light backdrop) so the island never melts into it.
Results are cached by path + mtime in ~/.cache/tide-island-cooked/.
"""
import colorsys, json, os, sys

FALLBACK = {"accent": "#0a84ff", "accent2": "#bf5af2", "accent3": "#64d2ff",
            "backdrop": "#000000", "luma": 0.0, "mode": "dark", "path": ""}

def hexc(rgb):
    return "#%02x%02x%02x" % tuple(max(0, min(255, round(v * 255))) for v in rgb)

def hue_gap(a, b):
    d = abs(a - b) % 1.0
    return min(d, 1 - d)

def vivid(h, s, light):
    return hexc(colorsys.hls_to_rgb(h % 1.0, light, max(0.6, min(0.92, s * 1.4))))

def analyse(path):
    from PIL import Image
    im = Image.open(path).convert("RGB")
    im.thumbnail((320, 320))
    w, h = im.size
    strip = im.crop((int(w * 0.25), 0, int(w * 0.75), max(1, int(h * 0.14))))
    sw, sh = strip.size
    r, g, b = [sum(c) / (sw * sh) / 255 for c in zip(*strip.get_flattened_data())] \
        if hasattr(strip, "get_flattened_data") else [sum(c) / (sw * sh) / 255 for c in zip(*strip.getdata())]
    luma = 0.2126 * r + 0.7152 * g + 0.0722 * b
    bh, bl, bs = colorsys.rgb_to_hls(r, g, b)

    q = im.quantize(12, method=Image.Quantize.MEDIANCUT)
    pal = q.getpalette()
    total = w * h
    cands = []
    for count, idx in q.getcolors():
        c = [v / 255 for v in pal[idx * 3: idx * 3 + 3]]
        ch, cl, cs = colorsys.rgb_to_hls(*c)
        if cs < 0.08 or cl < 0.07 or cl > 0.95:
            continue
        gap = hue_gap(ch, bh) if bs > 0.06 else 0.5
        score = (count / total) ** 0.5 * cs * (0.3 + 2.0 * gap)
        cands.append((score, ch, cs))
    cands.sort(reverse=True)

    if cands:
        _, h1, s1 = cands[0]
    else:  # grey wallpaper: go complementary to the backdrop, or classic blue
        h1, s1 = ((bh + 0.5) % 1.0, 0.7) if bs > 0.06 else (0.59, 0.8)
    # keep the main accent clearly away from the backdrop hue
    if bs > 0.06 and hue_gap(h1, bh) < 0.12:
        step = 0.12 - hue_gap(h1, bh)
        h1 = h1 + step if ((h1 - bh) % 1.0) < 0.5 else h1 - step

    second = next(((ch, cs) for _, ch, cs in cands[1:] if hue_gap(ch, h1) > 0.06), None)
    h2, s2 = second if second else (h1 + 0.09, s1)
    third = next(((ch, cs) for _, ch, cs in cands[1:]
                  if hue_gap(ch, h1) > 0.06 and hue_gap(ch, h2) > 0.06), None)
    h3, s3 = third if third else (h1 - 0.11, s1)

    return {"accent": vivid(h1, s1, 0.62), "accent2": vivid(h2, s2, 0.66), "accent3": vivid(h3, s3, 0.70),
            "backdrop": hexc((r, g, b)), "luma": round(luma, 3),
            "mode": "light" if luma > 0.5 else "dark", "path": path}

def main():
    path = sys.argv[1] if len(sys.argv) > 1 else ""
    if not path or not os.path.isfile(path):
        print(json.dumps(FALLBACK)); return
    cache_dir = os.path.join(os.path.expanduser("~"), ".cache", "tide-island-cooked")
    key = "%s|%d" % (path, int(os.path.getmtime(path)))
    cache = os.path.join(cache_dir, "palette.json")
    try:
        with open(cache) as f:
            data = json.load(f)
        if data.get("key") == key:
            print(json.dumps(data["value"])); return
    except Exception:
        pass
    try:
        value = analyse(path)
    except Exception as e:
        value = dict(FALLBACK, error=str(e))
    os.makedirs(cache_dir, exist_ok=True)
    with open(cache, "w") as f:
        json.dump({"key": key, "value": value}, f)
    print(json.dumps(value))

if __name__ == "__main__":
    main()
