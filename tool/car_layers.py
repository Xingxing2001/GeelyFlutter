"""Split assets/images/car.png into the layers used by lib/ui/car_view.dart.

Coordinates are in the 720x342 source photo; layers are written at 2x.
"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

root = Path(__file__).resolve().parents[1]
out = root / 'assets/images/car'
out.mkdir(exist_ok=True)
K, S = 2, 4  # output scale, mask supersampling
src = Image.open(root / 'assets/images/car.png').convert('RGBA')
W, H = src.size
# Upscale premultiplied so edges do not pick up a white fringe.
a = np.asarray(src).astype(float) / 255
pre = np.dstack([a[..., :3] * a[..., 3:], a[..., 3:]])
up = np.dstack([
    np.asarray(Image.fromarray(pre[..., i].astype('float32'), 'F').resize((W * K, H * K), Image.LANCZOS))
    for i in range(4)]).clip(0, 1)
alpha = up[..., 3]
# Optional super-resolved photo (raw RGB over grey 110, 2x).
sharp = Path('/tmp/ph/car_x2.rgb')
rgb = np.where(alpha[..., None] > .004, up[..., :3] / np.maximum(alpha[..., None], .004), 0).clip(0, 1)
if sharp.exists():
    hi = np.fromfile(sharp, 'u1').reshape(H * K, W * K, 3) / 255
    solid = np.clip((alpha - .9) / .1, 0, 1)[..., None]
    rgb = rgb * (1 - solid) + hi * solid
lum = rgb @ [.299, .587, .114]


def mask(*polys, blur=0.6, sub=()):
    m = Image.new('L', (W * S, H * S))
    d = ImageDraw.Draw(m)
    for p in polys:
        d.polygon([(x * S, y * S) for x, y in p], fill=255)
    for p in sub:
        d.polygon([(x * S, y * S) for x, y in p], fill=0)
    m = m.resize((W * K, H * K), Image.BOX)
    return np.asarray(m.filter(ImageFilter.GaussianBlur(blur * K))).astype(float) / 255


def save(name, colour, al):
    im = np.dstack([colour, al])
    Image.fromarray((im.clip(0, 1) * 255).round().astype('uint8')).save(out / f'{name}.png', optimize=True)


# ---- silhouette without the photographed shadow
body_outline = [(0, 0), (720, 0), (720, 180), (628, 225), (624, 243), (620, 268), (614, 285), (606, 292), (588, 292),
                (575, 289), (566, 279), (560, 263), (558, 261.5), (470, 261.5), (457, 264), (455, 284), (446, 301),
                (434, 309), (412, 310), (394, 305), (382, 294), (376, 283), (346, 283), (344, 272), (300, 270.5),
                (221, 269), (218, 281), (209, 293), (196, 300), (168, 300), (153, 294), (141, 280), (134, 260),
                (124, 258), (108, 252), (106, 180), (0, 120)]
car = alpha * mask(body_outline, blur=.5)
# ---- side glass
front = [(470, 97), (475, 80), (480, 67), (486, 62.5), (494, 61), (504, 61.5), (517, 107), (520, 120.5), (466, 120.5)]
rear = [(514, 62.5), (531, 66), (547, 72), (561, 120.5), (528, 120.5), (522, 92)]
mirror = [(468, 121), (469, 113), (471, 103), (475, 99.5), (484, 96.5), (505, 97), (515, 100), (519, 106),
          (516, 115), (511, 120), (505, 121)]
front_m, rear_m = mask(front, sub=[mirror], blur=.35), mask(rear, blur=.35)
hole = np.maximum(front_m, rear_m)
save('body', rgb, car * (1 - hole))
save('glass', rgb * .92, np.maximum(mask(front, blur=.35), rear_m) * .93)
# The mirror hides part of the glass; continue the glass tone behind it.
g = np.asarray(Image.open(out / 'glass.png')).astype(float) / 255
m = mask(mirror, blur=1)
tone = np.array([.60, .60, .60])
g[..., :3] = g[..., :3] * (1 - m[..., None]) + tone * m[..., None]
Image.fromarray((g * 255).round().astype('uint8')).save(out / 'glass.png', optimize=True)
# ---- cabin seen through open windows
cab = Image.new('RGB', (W * K, H * K), (17, 18, 22))
d = ImageDraw.Draw(cab)
P = lambda *p: [(x * K, y * K) for x, y in p]
d.polygon(P((460, 60), (565, 60), (565, 74), (460, 70)), fill=(38, 40, 46))  # headliner
for x in (490, 538):  # seats
    d.rounded_rectangle(P((x, 72), (x + 15, 88)), radius=9, fill=(60, 62, 70))
    d.rounded_rectangle(P((x - 4, 88), (x + 21, 130)), radius=14, fill=(48, 50, 57))
d.line(P((466, 112), (478, 96)), fill=(70, 72, 80), width=6)  # wheel rim
cab = cab.filter(ImageFilter.GaussianBlur(2))
save('cabin', np.asarray(cab).astype(float) / 255, np.maximum(mask(front, blur=.35), rear_m))
# ---- paint
paint = [
    # hood, fender, doors
    [(146, 143), (149, 132), (165, 124), (218, 118), (235, 117), (300, 114), (434, 112), (448, 112), (460, 122),
     (598, 126), (619, 140), (622, 165), (620, 180), (590, 180), (582, 205), (576, 229), (562, 231), (470, 243),
     (464, 186), (400, 186), (394, 146), (304, 149), (290, 141), (220, 139), (160, 140.5)],
    # right and left bumper
    [(301, 176), (312, 173), (386, 171), (397, 148), (412, 160), (407, 182), (398, 204), (388, 262), (384, 262),
     (374, 256), (379, 238), (373, 205), (362, 189), (330, 187.5), (318, 192), (300, 210), (256, 211), (246, 205),
     (288, 199), (299, 188)],
    [(127, 173), (143, 173), (146, 191), (158, 202), (176, 205), (174, 210), (146, 211), (140, 195), (133, 187), (113, 187)],
    # pillars and roof rail side
    [(446, 111), (456, 84), (463, 57), (478, 58), (470, 74), (461, 112)],
    [(478, 56), (466, 51), (505, 52), (560, 70), (580, 77), (598, 103), (619, 139), (600, 125), (594, 106), (580, 79),
     (560, 70), (520, 61), (500, 56.5)],
    [(472, 110), (475, 100), (486, 97), (508, 98), (517, 105), (512, 111)],
    [(217, 112), (219, 108), (235, 101), (237, 104), (228, 114)],
]
trim = [
    [(404, 182), (411, 166), (424, 156), (437, 153), (450, 157), (460, 168), (467, 184), (472, 262), (388, 264), (394, 220)],
    [(577, 229), (586, 187), (592, 173), (603, 166), (615, 170), (628, 190), (628, 262), (570, 262)],
    [(452, 142), (464, 142), (467, 152), (460, 152), (455, 147)],
    [(517, 143), (523, 141), (533, 142), (536, 147), (530, 153), (523, 152), (517, 148)],
    [(574, 144), (581, 143), (590, 148), (585, 154), (580, 152), (574, 149)],
    [(443, 120), (456, 108), (468, 122), (472, 124), (444, 124)],
]
pm = mask(*paint, sub=trim, blur=.7) * car * (1 - hole)
# Black shut lines and plastics inside the polygons stay unpainted.
pm *= ((lum - .10) / .12).clip(0, 1)
L = lum ** .72
save('paint', np.dstack([L, L, L]), pm)
# ---- ground shadow
def blurred(polys, r, strength):
    m = Image.new('L', (W * K, H * K))
    dd = ImageDraw.Draw(m)
    for p in polys:
        dd.polygon(P(*p), fill=255)
    return np.asarray(m.filter(ImageFilter.GaussianBlur(r * K))).astype(float) / 255 * strength


foot = [(128, 268), (150, 290), (190, 301), (425, 312), (470, 308), (622, 290), (626, 278), (560, 264), (380, 262), (200, 258)]
tyres = [[(150, 293), (166, 302), (200, 303), (216, 294)], [(384, 302), (402, 312), (434, 312), (452, 301)],
         [(568, 286), (584, 294), (610, 294), (620, 284)]]
sh = 1 - (1 - blurred([foot], 22, .42)) * (1 - blurred([foot], 7, .62)) * (1 - blurred(tyres, 2.6, 1)) \
    * (1 - blurred([[(225, 273), (350, 284), (460, 290), (560, 284), (556, 264), (230, 266)]], 5, .6))
yy, xx = np.mgrid[0:H * K, 0:W * K] / K
sh *= ((H - 2 - yy) / 22).clip(0, 1) * (xx / 40).clip(0, 1) * ((W - xx) / 40).clip(0, 1)
save('shadow', np.zeros((H * K, W * K, 3)), sh)
