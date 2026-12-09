"""Build every icon and launch image from the brand artwork.

Usage: app_icon.py artwork.png  (square, logo on white)
"""
import json, sys
from pathlib import Path
import cv2
import numpy as np
from PIL import Image

root = Path(__file__).resolve().parents[1]
src = np.array(Image.open(sys.argv[1]).convert('RGB'))
# White that connects to the border, gaps between the panels included.
white = (src.min(2) >= 247).astype('uint8')
n, lab = cv2.connectedComponents(white, connectivity=4)
bg = np.isin(lab, [lab[0, 0], lab[0, -1], lab[-1, 0], lab[-1, -1]]) & (white > 0)
# Specks of artwork noise are background too.
fg = (~bg).astype('uint8')
n, lab, st, _ = cv2.connectedComponentsWithStats(fg)
fg = np.isin(lab, [i for i in range(1, n) if st[i, 4] > 2000]).astype('uint8')
# Bright highlights on panel edges read as white; close those nicks.
disc = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (9, 9))
fg = cv2.morphologyEx(fg, cv2.MORPH_CLOSE, disc)
fg = (cv2.GaussianBlur(fg.astype('f4'), (0, 0), 2) > .5).astype('uint8')
inner = cv2.erode(fg, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (3, 3)))
alpha = np.clip(cv2.GaussianBlur(inner.astype('f4'), (0, 0), 1.0), 0, 1)
# Remove the white the artwork was blended with along the edge.
a = np.maximum(alpha, .5)[..., None]
near = np.clip((src - 255. * (1 - a)) / a, 0, 255).astype('uint8')
ys, xs = np.where(fg)
box = (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)
logo = Image.fromarray(np.dstack([near, (alpha * 255).astype('uint8')]), 'RGBA').crop(box)


square = Image.fromarray(src).convert('RGBA')


def canvas(size, share, colour=None):
    im = Image.new('RGBA', (size, size), colour or (255, 255, 255, 0))
    w = round(size * share)
    if colour == (255, 255, 255, 255):
        # On white the untouched artwork is cleanest.
        part = square.crop(box)
    else:
        part = logo
    part = part.resize((w, round(w * logo.height / logo.width)), Image.LANCZOS)
    im.alpha_composite(part, ((size - w) // 2, (size - part.height) // 2))
    return im


WHITE = (255, 255, 255, 255)
res = root / 'android/app/src/main/res'


def put(im, path, rgb=False):
    path.parent.mkdir(parents=True, exist_ok=True)
    (im.convert('RGB') if rgb else im).save(path, optimize=True)


for d, k in [('mdpi', 1), ('hdpi', 1.5), ('xhdpi', 2), ('xxhdpi', 3), ('xxxhdpi', 4)]:
    put(canvas(round(48 * k), .84, WHITE), res / f'mipmap-{d}/ic_launcher.png')
    # Adaptive: 108dp, artwork inside the 66dp safe circle.
    put(canvas(round(108 * k), .56, WHITE), res / f'mipmap-{d}/ic_launcher_foreground.png')
put(canvas(864, .58), res / 'drawable-xxhdpi/splash_icon.png')  # 288dp, 192dp circle
w = 570
put(logo.resize((w, round(w * logo.height / logo.width)), Image.LANCZOS), res / 'drawable-xxhdpi/launch_logo.png')
put(logo.resize((720, round(720 * logo.height / logo.width)), Image.LANCZOS), root / 'assets/images/logo.png')
put(canvas(512, .84, WHITE), root / 'assets/images/app-icon.png', True)
ios = root / 'ios/Runner/Assets.xcassets'
for item in json.loads((ios / 'AppIcon.appiconset/Contents.json').read_text())['images']:
    if 'filename' in item:
        size = round(float(item['size'].split('x')[0]) * float(item['scale'].rstrip('x')))
        put(canvas(size, .84, WHITE), ios / 'AppIcon.appiconset' / item['filename'], True)
for s in ('', '@2x', '@3x'):
    w = 190 * int(s[1] if s else 1)
    put(logo.resize((w, round(w * logo.height / logo.width)), Image.LANCZOS), ios / f'LaunchImage.imageset/LaunchImage{s}.png')
for name, size, share in [('icons/Icon-192', 192, .84), ('icons/Icon-512', 512, .84), ('icons/Icon-maskable-192', 192, .66), ('icons/Icon-maskable-512', 512, .66), ('favicon', 32, .9)]:
    put(canvas(size, share, WHITE), root / f'web/{name}.png')
