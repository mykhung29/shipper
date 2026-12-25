"""Nhà cửa, cây, đồ vật đường phố và vật liệu mặt đất."""
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from iso import *

M = 24            # lề ảnh công trình (px); neo = góc nam-đông của chân đế
WOOD, GLASS, CONC = (122, 82, 56), (74, 102, 118), (150, 146, 138)
FONT = "C:/Windows/Fonts/arialbd.ttf"
EAST = [False]    # đang vẽ công trình có mặt tiền quay về phía +x (xem east())


def leaf_cols(base): return [tuple(v * k for v in base) for k in (.38, .52, .68, .86, 1.05, 1.24)]
GREEN, LIME, RED_F = leaf_cols((112, 142, 62)), leaf_cols((140, 158, 66)), leaf_cols((214, 74, 48))


# ---------- vân bề mặt (q = tọa độ cục bộ, n = pháp tuyến cục bộ) ----------
def face_uv(q, n):
    side = np.abs(n[:, 0]) > .5
    return np.where(side, q[:, 1], q[:, 0]), np.where(np.abs(n[:, 2]) > .5, q[:, 1], q[:, 2])


def plaster(seed=0, dirt=.22):
    def f(q, n, c):
        u, v = face_uv(q, n)
        k = 1 + (noise(u, v, 7, seed) - .5) * .13 + (noise(u, v, 1.6, seed + 3) - .5) * .08
        k -= dirt * np.clip(noise(u, v * .12, 2.2, seed + 9) - .55, 0, 1) * 1.3   # vệt nước mưa chảy dọc
        k -= .12 * (noise(u, v, 12, seed + 5) > .72)
        return np.array(c) * k[:, None]
    return f


def tiles_tex(su=3.2, sv=2.2, line=.72):
    def f(q, n, c):
        u, v = face_uv(q, n)
        row = np.floor(v / sv); a = np.mod(u / su + row * .5, 1); b = np.mod(v / sv, 1)
        k = np.where((a < .16) | (b < .24), line, 1.) * (1 + (hash2(np.floor(u / su + row * .5), row, 4) - .5) * .22)
        return np.array(c) * k[:, None]
    return f


def stripes(step=2.4, k0=.72, axis=0):
    def f(q, n, c):
        u, v = face_uv(q, n)
        return np.array(c) * np.where(np.mod(v if axis else u, step) < step * .34, k0, 1.)[:, None] * (1 + (noise(u, v, 5, 2) - .5) * .16)[:, None]
    return f


def awning_tex(c2=(236, 228, 208), step=6):
    def f(q, n, c):
        return np.where((np.mod(q[:, 0], step * 2) < step)[:, None], np.array(c, float), np.array(c2, float))
    return f


def sign_tex(text, w, h, bg, fg):
    """Bảng hiệu có chữ thật, nằm trên mặt +y."""
    sx, sy = 1.5, KZ
    W, H = int(w * 2 * sx), int(h * 2 * sy)
    size = H + 2
    while True:
        font = ImageFont.truetype(FONT, size); b = font.getbbox(text)
        if (b[2] - b[0] <= W - 5 and b[3] - b[1] <= H - 3) or size < 7: break
        size -= 1
    im = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(im); d.fontmode = "1"
    d.text(((W - b[2] - b[0]) / 2, (H - b[3] - b[1]) / 2), text, 255, font)
    a = np.array(im) > 100
    if EAST[0]: a = a[:, ::-1]   # mặt +x bị lật gương nên lật chữ lại

    def f(q, n, c):
        X = np.clip(((q[:, 0] + w) * sx).astype(int), 0, W - 1); Y = np.clip(((h - q[:, 2]) * sy).astype(int), 0, H - 1)
        hit = a[Y, X] & (n[:, 1] > .5)
        rim = (n[:, 1] > .5) & ((Y < 1) | (Y >= H - 1))
        return np.where((hit | rim)[:, None], np.array(fg, float), np.array(bg, float))
    return f


# ---------- chi tiết gắn lên mặt tiền; (x, z) trên tường phía nam y = Y ----------
def window(x, z, Y, w=4, h=5, frame=(226, 218, 198), bars=False, shutter=None):
    def tex(q, n, c):
        k = np.mod(q[:, 0] * .8 + q[:, 2], 7) < 1.8
        out = np.where(k[:, None], np.array((126, 156, 168.)), np.array(GLASS, float))
        if bars: out[np.mod(q[:, 0], 1.7) < .6] = (204, 200, 190)
        return out
    o = [box((x, Y + .2, z), (w + .8, .45, h + .8), frame), box((x, Y + .55, z), (w, .35, h), GLASS, tex=tex),
         box((x, Y + .9, z), (.35, .25, h), frame), box((x, Y + 1.3, z - h - 1), (w + 1.4, 1.3, .5), [v * .85 for v in frame])]
    if shutter:
        for s in (-1, 1): o.append(box((x + s * (w + 2.6), Y + .6, z), (1.8, .5, h + .4), shutter, tex=stripes(1.5, .74, 1)))
    return o


def side_window(y, z, X, w=3.4, h=4.4, frame=(226, 218, 198)):
    return [box((X + .2, y, z), (.45, w + .8, h + .8), frame), box((X + .55, y, z), (.35, w, h), GLASS), box((X + 1.2, y, z - h - 1), (1.2, w + 1.2, .5), [v * .8 for v in frame])]


def ac(x, z, Y):
    return [box((x, Y + 2, z), (3.2, 1.8, 2.3), (206, 206, 198)), cyl((x - .6, Y + 3.9, z), 1.7, .2, (92, 96, 100), rot(roll=math.pi / 2)), rod((x + 2.6, Y + .6, z - 2), (x + 2.6, Y + .6, z - 11), .3, (196, 192, 180))]


def tank(x, y, z): return [cyl((x, y, z + 5.4), 4, 4, (196, 202, 208), tex=stripes(2, .82, 1)), ell((x, y, z + 9.4), (4, 4, 1.3), (214, 220, 224)), box((x, y, z + .8), (3.4, 3.4, .8), (92, 88, 86))]


def pot(c, x, y, z, rng, cols=GREEN, r=2.6, col=(158, 88, 62)):
    c.add([cyl((x, y, z + 1.3), 1.3, 1.3, col, r1=1.7)]); c.leaves((x, y, z + 3.4 + r * .5), (r, r, r * 1.05), 60, cols, rng)


def canvas_for(w, d, tall):
    """w x d ô, cao tall đơn vị. Gốc 3D = góc tây-bắc của chân đế."""
    X, Y = w * 16, d * 16
    if EAST[0]:
        EAST[0] = False; c, _, _ = canvas_for(d, w, tall); EAST[0] = True
        c.swap = True; return c, X, Y
    H = int((X + Y) * .75 + tall * KZ + 14); sx, sy = project((X, Y, 0))
    ox = M + d * 24
    return Canvas((w + d) * 24 + 2 * M, H, ox, H - 12 - sy), X, Y


def east(fn, *a):
    """Vẽ công trình với mặt tiền ở phía +x thay vì +y. Chân đế trên bản đồ là (d x w) ô."""
    EAST[0] = True
    try: return globals()[fn](*a)
    finally: EAST[0] = False


def fin(c): return c.finish(edge=.58)[0]


def parapet(X, Y, z, col, h=3, t=1.3):
    return [box((X / 2, Y - t, z + h), (X / 2, t, h), col), box((X - t, Y / 2, z + h), (t, Y / 2, h), col), box((X / 2, t, z + h), (X / 2, t, h), col), box((t, Y / 2, z + h), (t, Y / 2, h), col)]


# ---------- nhà ống 3 x 5 ô ----------
def tube(seed, wall, trim, roof, shop=None):
    rng = np.random.default_rng(seed); c, X, Y = canvas_for(3, 5, 92)
    F1, F2 = 27, 53
    y0 = Y - 3
    back = [box((X / 2, y0 / 2, F2 / 2), (X / 2, y0 / 2, F2 / 2), wall, tex=plaster(seed)), box((X / 2, Y / 2, F2 + .5), (X / 2, Y / 2, .8), trim)]
    c.add(back)
    c.add([box((X / 2, Y / 2, F1), (X / 2 + .3, Y / 2 + .2, 1), trim), box((X / 2, y0 / 2 - 1, F2 + 1.4), (X / 2 - 2, y0 / 2 - 2, .3), (150, 104, 86), tex=tiles_tex(4, 4))])
    # tường hông: cửa sổ nhỏ, ống nước
    c.add(side_window(22, 40, X) + side_window(54, 40, X) + [rod((X + .7, 70, 2), (X + .7, 70, F2), .6, (172, 168, 156)), box((X + 1.6, 38, 38), (1.8, 3, 2.3), (206, 206, 198))])
    # tầng lầu
    kind = seed % 3
    c.add(window(13, 41, y0, 4.2, 6.5, bars=kind == 1, shutter=trim if kind == 2 else None) + window(35, 41, y0, 4.2, 6.5, bars=kind == 1, shutter=trim if kind == 2 else None))
    if kind != 1 and not shop:   # ban công
        c.add([box((X / 2, Y + 1.5, F1 + 1.6), (X / 2 - 2, 4.4, .8), CONC), box((X / 2, Y + 5.6, F1 + 7.4), (X / 2 - 2, .35, .4), trim)])
        c.add([rod((x, Y + 5.6, F1 + 2), (x, Y + 5.6, F1 + 7.4), .28, trim) for x in np.arange(3, X - 2, 2.6)])
        for x in rng.choice(np.arange(6, X - 5, 5.), 4, False): pot(c, x, Y + 3.6, F1 + 2.4, rng, [GREEN, LIME, RED_F][rng.integers(3)] if rng.random() < .8 else GREEN, 2.5)
    else: c.add(ac(24, 41, y0)); c.leaves((6, Y - 1, 34), (5, 2.5, 7), 170, GREEN, rng)
    # sân thượng
    c.add(parapet(X, Y, F2 + 1, wall, 2.4))
    if roof == 0: c.add(tank(33, 22, F2 + 1) + [box((14, 26, F2 + 7), (9, 12, 6), wall, tex=plaster(seed + 5)), box((14, 26, F2 + 13.5), (10, 13, .6), (142, 152, 156), tex=stripes(2.6, .8))])
    elif roof == 1:
        for x in (4, X - 4): c.add([rod((x, y, F2), (x, y, F2 + 14), .6, (120, 116, 112)) for y in (8, Y - 5)])
        c.add([box((X / 2, Y / 2, F2 + 15), (X / 2 + 1, Y / 2 + 1, .6), (136, 158, 166), rot(roll=-.05), tex=stripes(3, .8))])
    else:
        for x, y in ((7, 70), (16, 73), (26, 71), (36, 73), (42, 66), (41, 52), (8, 54), (30, 52)): pot(c, x, y, F2 + 1.6, rng, [GREEN, LIME][rng.integers(2)], 3.4)
        c.add(tank(14, 22, F2 + 1))
    # tầng trệt
    if shop: shopfront(c, X, Y, y0, F1, shop, trim, rng)
    else:
        c.add([box((X / 2, y0 + .4, 12), (17.5, .6, 11.8), (124, 142, 146), tex=stripes(2.5, .7)), box((X / 2, y0 + .8, 23.6), (18.6, 1, 1), trim), box((X / 2 + 2, y0 + 1.2, 10), (5, .4, 9.8), [v * .7 for v in trim]), box((X / 2 + 5.4, y0 + 1.7, 10), (.4, .3, .8), (230, 200, 110)),
               box((X - 3, y0 + .8, 17), (1.6, .8, 2.2), (190, 190, 182)), box((X / 2, Y + .5, .5), (18, 3.4, .5), CONC)])
        pot(c, 5, Y + 1.5, 0, rng, GREEN, 3)
        if seed % 2: pot(c, 43, Y + 1.5, 0, rng, LIME, 2.6)
    return fin(c)


GOODS = {
    "food": [(214, 132, 66), (232, 196, 92), (186, 66, 48)], "drink": [(226, 160, 74), (150, 98, 66), (120, 170, 90)], "goods": [(206, 72, 62), (88, 130, 186), (240, 200, 80)],
    "flower": [(232, 92, 110), (246, 204, 80), (240, 236, 226)], "parcel": [(186, 140, 92), (170, 124, 80), (200, 154, 104)], "tech": [(60, 66, 82), (180, 186, 196), (90, 160, 200)],
    "garage": [(70, 72, 80), (176, 60, 52), (150, 154, 160)], "station": [(206, 60, 50), (238, 238, 232), (60, 160, 120)], "cake": [(250, 226, 214), (236, 150, 164), (252, 246, 236)], "wood": [(150, 100, 64), (176, 124, 80), (120, 78, 50)],
}


def shopfront(c, X, Y, y0, F1, shop, trim, rng):
    text, bg, fg, goods = shop
    lit = (246, 214, 150)

    def inside(q, n, col):  # kệ hàng bên trong, ánh đèn vàng
        out = np.tile(np.array(lit) * .78, (len(q), 1))
        cols = np.array(GOODS[goods], float); cell = hash2(np.floor(q[:, 0] / 2.4), np.floor(q[:, 2] / 5), 3)
        item = (np.mod(q[:, 2], 5) < 3.4) & (np.mod(q[:, 0], 2.4) < 1.9) & (q[:, 2] < 5)
        out[item] = cols[(cell[item] * 2.99).astype(int)] * .9
        out[(np.mod(q[:, 2], 5) >= 3.4) & (np.mod(q[:, 2], 5) < 4.2)] = np.array((116, 82, 58))
        return out
    c.add([box((X / 2, y0 + .3, 10.5), (20, .5, 10.4), lit, tex=inside), box((2.4, y0 + 1, 11), (1.8, 1.2, 11), trim), box((X - 2.4, y0 + 1, 11), (1.8, 1.2, 11), trim), box((X / 2, Y - .5, .4), (22, 2.6, .4), CONC)])
    c.add([box((X / 2, Y + 1, F1 + .5), (X / 2 - .5, 1.6, 5.4), bg, tex=sign_tex(text, X / 2 - .5, 5.4, bg, fg))])
    c.add([box((X / 2, Y + 2.6, 20.6), (X / 2 - 1.5, 6.2, .5), trim, rot(roll=-.38), tex=awning_tex())])
    cols = GOODS[goods]
    if goods in ("food", "drink", "cake"):   # tủ kính + ghế nhựa
        c.add([box((10, Y - 1, 4), (6.5, 2.6, 4), (178, 182, 184)), box((10, Y - 1, 10.4), (6.3, 2.4, 2.4), (150, 186, 190)), box((10, Y - 1, 13.1), (6.8, 2.9, .4), (196, 200, 200))])
        c.add([ell((5.5 + i * 2.3, Y + 1, 9.4), (1, .9, 1), cols[i % 3]) for i in range(5)])
        for x in (36, 42): c.add([box((x, Y + 1, 4.2), (1.9, 1.9, .5), (206, 58, 48)), box((x, Y + 1, 2), (1.5, 1.5, 1.9), (150, 38, 34))])
    elif goods == "flower":
        for i, x in enumerate((6, 13, 35, 42)):
            c.add([cyl((x, Y, 3), 2, 3, (92, 108, 118))]); c.leaves((x, Y, 8), (3.4, 2.8, 3), 80, leaf_cols(cols[i % 3]), rng); c.leaves((x, Y, 5.6), (3, 2.6, 1.6), 40, GREEN, rng)
    elif goods == "garage":
        for x, z in ((6, 2), (6, 5.4), (7, 8.8)): c.add([cyl((x, Y, z), 4, 1.5, (40, 40, 46), r1=3.8), cyl((x, Y, z + 1.4), 1.8, .3, (20, 20, 24))])
        c.add([box((40, Y - .5, 5), (4, 2, 5), (178, 52, 44)), box((40, Y + 1.7, 7), (3.4, .2, .3), DARKM), box((40, Y + 1.7, 4), (3.4, .2, .3), DARKM)])
    elif goods == "station":
        for x in (9, 39): c.add([box((x, Y, 8), (3.4, 2, 8), (232, 230, 222)), box((x, Y + 2.1, 12), (2.4, .2, 2.4), (70, 110, 120)), box((x, Y + 2.1, 6.4), (2.8, .2, 1.4), (206, 60, 50)), rod((x + 3.6, Y + 1, 12), (x + 4.4, Y + 2, 4), .5, (30, 30, 36))])
    else:
        for i, (x, z) in enumerate(((6, 2.6), (12.6, 2.6), (8, 7.6), (41, 2.6))):
            c.add([box((x, Y - .4, z), (2.9, 2.3, 2.4), cols[i % 3], tex=stripes(2.4, .86, 1))])


DARKM = (44, 44, 52)


def wide(name, seed, wall, trim, floors, glassy=False):
    """Chung cư / cao ốc 8 x 5 ô."""
    rng = np.random.default_rng(seed); f = 21 if not glassy else 13
    top = 26 + floors * f
    c, X, Y = canvas_for(8, 5, top + 22)

    def curtain(q, n, col):
        u, v = face_uv(q, n); v = v + 200; u = u + 200
        k = hash2(np.floor(u / 6.4), np.floor(v / 6.5), seed)
        out = np.array(col) * (.72 + .5 * k)[:, None]
        out[(k > .5) & (np.mod(u + v, 13) < 2.4)] = np.array(col) * 1.5
        out[(np.mod(u, 6.4) < .8) | (np.mod(v, 6.5) < 1)] = np.array(wall) * .82
        return np.where((np.abs(n[:, 2]) > .5)[:, None], np.array((126, 124, 120.)), out)
    if glassy:
        c.add([box((X / 2, Y / 2, 12), (X / 2, Y / 2, 12), wall, tex=plaster(seed, .1)), box((X / 2, Y / 2 - 2, 12 + top / 2), (X / 2 - 4, Y / 2 - 5, top / 2 - 12 + 12), trim, tex=curtain), box((X / 2, Y / 2, 24.6), (X / 2 + .6, Y / 2 + .6, .9), [v * .8 for v in wall])])
        for x in (18, 40, 88, 110): c.add([box((x, Y + .3, 11), (8.6, .5, 8), trim, tex=curtain)])
        c.add([box((X / 2, Y + 3, 20.5), (17, 5, .9), (228, 184, 60)), rod((X / 2 - 15, Y + 6, 0), (X / 2 - 15, Y + 6, 20), .8, (190, 190, 186)), rod((X / 2 + 15, Y + 6, 0), (X / 2 + 15, Y + 6, 20), .8, (190, 190, 186))])
        z = 24 + top - 12
        c.add([box((X / 2 - 14, Y / 2 - 4, z + 4), (16, 14, 5), [v * .86 for v in wall], tex=plaster(seed)), box((X / 2 + 26, Y / 2, z + 2.5), (8, 7, 3.5), (176, 176, 170), tex=stripes(2, .7)), rod((X / 2 - 14, Y / 2 - 4, z + 8), (X / 2 - 14, Y / 2 - 4, z + 17), .5, (180, 60, 52))])
        c.add([box((X / 2, Y + .4, 9), (9, .5, 9), GLASS), box((X / 2, Y + 1, 9), (.4, .3, 9), (200, 200, 196))])
        for x in (6, 28, 100, 122): pot(c, x, Y + 2, 0, rng, GREEN, 3.6, (120, 118, 112))
    else:
        c.add([box((X / 2, Y / 2, top / 2), (X / 2, Y / 2, top / 2), wall, tex=plaster(seed, .4))])
        for fl in range(floors):
            z = 26 + fl * f
            c.add([box((X / 2, Y / 2, z), (X / 2 + .5, Y / 2 + .5, .9), trim)])
            for i in range(6):
                x = 12 + i * 20.8
                c.add(window(x, z + 11, Y, 3.4, 5.6, bars=rng.random() < .3))
                c.add([box((x, Y + 3, z + 1.6), (8, 3.6, .6), CONC), box((x, Y + 6.4, z + 4.6), (8, .4, 3), trim, tex=stripes(2, .6)), box((x + 7.8, Y + 3, z + 4.6), (.4, 3.5, 3), trim)])
                r = rng.random()
                if r < .4:   # dây phơi đồ
                    c.add([rod((x - 7, Y + 5, z + 13), (x + 7, Y + 5, z + 13), .25, (200, 200, 196))] + [box((x - 5 + k * 3.4, Y + 5, z + 10.2), (1.4, .3, 2.5), [(214, 96, 90), (236, 234, 224), (96, 140, 190), (236, 196, 90)][rng.integers(4)]) for k in range(4)])
                elif r < .7: pot(c, x + 4, Y + 4, z + 2.4, rng, GREEN, 2.8); pot(c, x - 3, Y + 4, z + 2.4, rng, LIME, 2.4)
                else: c.add(ac(x + 5, z + 15, Y))
            for y in (18, 42, 64): c.add(side_window(y, z + 11, X))
        c.add(parapet(X, Y, top, trim, 2.4) + [box((X / 2, Y / 2, top + .3), (X / 2 - 3, Y / 2 - 3, .3), (142, 134, 126), tex=tiles_tex(8, 8, .88))])
        for x in (22, 38, 96): c.add(tank(x, 24, top))
        c.add([box((66, 26, top + 7), (12, 10, 7), wall, tex=plaster(seed + 1)), box((66, 26, top + 14.5), (13, 11, .7), trim)])
        c.add([box((X / 2, Y + .4, 9.5), (10, .5, 9.5), (62, 74, 80)), box((X / 2, Y + 3, 21), (15, 4.6, .8), trim)])
        for x in (14, 34, 94, 114): c.add([box((x, Y + .3, 9), (7.4, .5, 9), (118, 134, 140), tex=stripes(2.3, .7))])
        for x in (4, 46, 82, 124): pot(c, x, Y + 2, 0, rng, GREEN, 3.2)
    return fin(c)


def gable(c, X, Y, z, col, rise=15, over=4):
    """Mái ngói hai dốc, sống mái chạy theo x."""
    a = math.atan2(rise, Y / 2); ln = math.hypot(rise, Y / 2) / 2 + over / 2
    for s in (1, -1):
        c.add([box((X / 2, Y / 2 + s * (Y / 4 + over / 2 * math.cos(a)), z + rise / 2 - over / 2 * math.sin(a)), (X / 2 + over, ln, .8), col, rot(roll=-s * a), tex=tiles_tex(3, 2.4))])
    c.add([rod((-over, Y / 2, z + rise + .6), (X + over, Y / 2, z + rise + .6), 1.1, [v * .85 for v in col])])


def gable_wall(X, Y, z, rise, wall):
    n = 12
    return [box((X - 1, Y / 2, z + (i + .5) * rise / n), (1, Y / 2 * (1 - (i + .5) / n), rise / n / 2 + .1), wall) for i in range(n)]


def suburb(seed, wall, roof, trim, farm=False):
    rng = np.random.default_rng(seed); c, X, Y = canvas_for(5, 5, 62)
    c.add([box((X / 2, Y / 2 - 3, 13), (X / 2 - 3, Y / 2 - 7, 13), wall, tex=plaster(seed) if not farm else stripes(4, .84))])
    y0 = Y - 10
    c.add([p.moved(np.eye(3), np.array([-3., -3, 0])) for p in gable_wall(X, Y - 7, 26, 15, wall)])
    gable(c, X - 4, Y - 6, 26, roof)
    c.add(window(18, 14, y0, 5, 5.6, shutter=trim) + window(62, 14, y0, 5, 5.6, shutter=trim) + side_window(24, 14, X - 3) + side_window(50, 14, X - 3))
    c.add([box((40, y0 + .5, 9.5), (6, .6, 9.5), trim), box((40, y0 + 5, 21), (13, 6, .7), roof, rot(roll=-.2), tex=tiles_tex(3, 2.4)), box((40, y0 + 5, .7), (13, 6, .7), CONC)])
    for x in (28.5, 51.5): c.add([rod((x, y0 + 9.5, 0), (x, y0 + 9.5, 20), .9, (224, 214, 196))])
    for x in (8, 18, 60, 70): pot(c, x, y0 + 4, 0, rng, [GREEN, RED_F, LIME][rng.integers(3)], 3.4)
    if farm: c.add([cyl((72, y0 + 5, 5), 4.4, 5, (150, 96, 70), r1=3.6)])   # lu nước
    return fin(c)


def layers(c, cx, cy, hx, hy, z, h, ix, iy, col, tex=None, step=1.):
    """Khối thu nhỏ dần lên trên (mái dốc bốn phía): từ hx, hy ở độ cao z tới hx - ix, hy - iy ở z + h."""
    n = max(2, int(h / step))
    c.add([box((cx, cy, z + (k + .5) * h / n), (max(.5, hx - ix * k / (n - 1)), max(.5, hy - iy * k / (n - 1)), h / n / 2 + .05), col, tex=tex) for k in range(n)])


def ridge(c, cx, cy, hw, hd, z, rise, col, along="y", wall=None, tex=None):
    """Mái hai dốc đặt tự do; along = hướng của sống mái."""
    a = math.atan2(rise, hw); l = math.hypot(rise, hw) / 2 + .6; tex = tex or stripes(3.2, .84, 1)
    for s in (1, -1):
        if along == "y": c.add([box((cx + s * hw / 2, cy, z + rise / 2), (l, hd, .7), col, rot(pitch=s * a), tex=stripes(3.2, .84, 1))])
        else: c.add([box((cx, cy + s * hw / 2, z + rise / 2), (hd, l, .7), col, rot(roll=-s * a), tex=stripes(3.2, .84, 0))])
    n = max(3, int(rise / 1.5))
    for k in range(n):
        w = hw * (1 - (k + .8) / n)
        if w > .5: c.add([box((cx, cy, z + (k + .5) * rise / n), (w, hd - 1.5, rise / n / 2 + .05) if along == "y" else (hd - 1.5, w, rise / n / 2 + .05), wall or (222, 208, 184))])


def arch_y(x, z, y, w, h, col, t=.5):   # ô vòm trên mặt +y: thân cao 2h, đỉnh tròn
    return [box((x, y, z), (w, t, h), col), cyl((x, y, z + h), w, t, col, rot(roll=math.pi / 2))]


def arch_x(y, z, x, w, h, col, t=.5):   # ô vòm trên mặt +x
    return [box((x, y, z), (t, w, h), col), cyl((x, y, z + h), w, t, col, rot(pitch=math.pi / 2))]


def market():
    """Chợ Bến Thành theo example/chobenthanh1.png: 22 x 18 ô, hành lang vòm quanh chợ, nhiều nếp mái đỏ, tháp đồng hồ mái cam."""
    c, X, Y = canvas_for(22, 18, 128); W, W2, RD, OR = (242, 236, 220), (252, 248, 236), (172, 78, 88), (232, 130, 56); cx = X / 2; DK = (62, 48, 46)
    def arcade(q, n, col):
        u, v = face_uv(q, n); du = np.mod(u, 13.) - 6.5; top = 1.5 + np.sqrt(np.maximum(0, 4.6 ** 2 - du ** 2))
        hole = (np.abs(du) < 4.6) & (v < top) & (v > -7) & (np.abs(n[:, 2]) < .5)
        shut = hole & (v < 1.6)   # cửa cuốn xanh ngọc trong mỗi ô vòm
        blue = np.array((74, 182, 200), float) * np.where(np.mod(v, 1.6) < .5, .82, 1.)[:, None]
        return np.where(shut[:, None], blue, np.where(hole[:, None], np.array(DK, float), np.array(col, float)))
    c.add([box((cx, Y / 2, .8), (X / 2, Y / 2, .8), CONC), box((cx, Y / 2, 9), (X / 2 - 5, Y / 2 - 5, 8), W, tex=arcade), box((cx, Y / 2, 17.8), (X / 2 - 2.5, Y / 2 - 2.5, 1.1), (122, 66, 58)), box((cx, Y / 2, 19.6), (X / 2 - 4, Y / 2 - 4, .8), W2)])
    layers(c, cx, Y / 2, X / 2 - 5, Y / 2 - 5, 20, 7, 26, 26, (202, 128, 94), stripes(3.2, .86))
    for k in range(11):      # ô thông gió trên mái thấp
        x = 26 + k * (X - 52) / 10
        if abs(x - cx) > 40: c.add([box((x, Y - 19, 25), (5, 3.6, 2.4), (112, 104, 96), tex=stripes(2, .7)), box((x, Y - 19, 27.8), (6, 4.6, .6), (188, 176, 160))])
        if k < 9: c.add([box((X - 19, 30 + k * (Y - 60) / 8, 25), (3.6, 5, 2.4), (112, 104, 96), tex=stripes(2, .7)), box((X - 19, 30 + k * (Y - 60) / 8, 27.8), (4.6, 6, .6), (188, 176, 160))])
    c.add([box((cx, Y / 2, 27), (X / 2 - 30, Y / 2 - 30, 3.4), W)])
    ym = Y / 2 - 14
    for a, b in ((ym + 24, Y - 28), (28, ym - 24)):   # các nếp mái song song, trước và sau
        for s in (-1, 1):
            for k in range(3):
                x = cx + s * (50 + k * 38); col = [RD, (174, 101, 98), (156, 83, 83)][k]
                ridge(c, x, (a + b) / 2, 19, (b - a) / 2, 30, 13, col, wall=(206, 190, 170))
                ridge(c, x, (a + b) / 2, 6.5, (b - a) / 2 - 12, 43, 4, (148, 76, 77), wall=(116, 92, 88))
    for y in (ym - 12, ym + 12):                       # hai nếp mái ngang giữa chợ
        ridge(c, cx, y, 12, X / 2 - 34, 33, 11, (177, 105, 101), "x")
    ridge(c, cx, Y / 2, 30, Y / 2 - 26, 32, 25, (172, 98, 95), wall=W)      # nếp mái chính chạy từ cửa Nam ra sau
    ridge(c, cx, Y / 2 - 20, 9, Y / 2 - 66, 56, 6, (154, 82, 82), wall=(116, 92, 88))
    # cửa Nam và tháp đồng hồ
    yf = Y - 4
    c.add([box((cx, yf - 14, 17), (40, 14, 17), W, tex=plaster(8, .1)), box((cx, yf - 13, 34.8), (42, 15.4, 1.2), W2), box((cx, yf - 14, 37), (40, 13, 1.4), W)])
    c.add([box((cx, yf - 12, 46), (18, 14, 46), W, tex=plaster(9, .1)), box((cx, yf - 12, 60), (19.4, 15.4, 1), W2), box((cx, yf - 12, 84), (19.4, 15.4, 1), W2), box((cx, yf - 12, 92.4), (20, 16, 1.2), W2)])
    for k in range(4): c.add([box((cx - 13.5 + k * 9, yf + 2.2, 88), (3, .4, 2.8), DK), box((cx + 18.2, yf - 21.5 + k * 6.4, 88), (.4, 2.1, 2.8), DK)])
    layers(c, cx, yf - 12, 25, 21, 93.6, 15, 24, 20, OR, tiles_tex(3, 2.2))
    for s in (-1, 1): c.add([box((cx + s * 16.5, yf + 2.2, 46), (1.6, .8, 46), W2)])
    BL = (62, 128, 190)
    c.add([cyl((cx, yf + 2.4, 73), 8.4, .5, W2, rot(roll=math.pi / 2)), cyl((cx, yf + 2.9, 73), 7.2, .5, BL, rot(roll=math.pi / 2)), cyl((cx, yf + 3.3, 73), 4.6, .4, (244, 246, 242), rot(roll=math.pi / 2)), box((cx, yf + 3.9, 75), (.5, .3, 2.6), DK), box((cx + 1.6, yf + 3.9, 73), (2, .3, .5), DK)])
    c.add([cyl((cx + 18.4, yf - 12, 73), 8, .5, W2, rot(pitch=math.pi / 2)), cyl((cx + 18.9, yf - 12, 73), 6.8, .5, BL, rot(pitch=math.pi / 2)), cyl((cx + 19.3, yf - 12, 73), 4.4, .4, (244, 246, 242), rot(pitch=math.pi / 2))])
    c.add([box((cx, yf + 3, 48), (28, .8, 5.6), W2, tex=sign_tex("CHỢ BẾN THÀNH", 28, 5.6, (250, 242, 220), (112, 52, 40)))])
    c.add(arch_y(cx, 12, yf + 2.6, 13.4, 12, W2) + arch_y(cx, 12, yf + 3.2, 11, 12, DK) + [box((cx, yf + 3.8, 9), (6, .3, 8), (238, 196, 122))])
    for s in (-1, 1):
        c.add(arch_y(cx + s * 29, 9, yf + .4, 6.4, 8, W2) + arch_y(cx + s * 29, 9, yf + .9, 5, 8, DK) + [box((cx + s * 29, yf + .4, 28.6), (6, .5, 2.4), (120, 128, 128))])
    # băng rôn đỏ hai bên cửa, dây cờ màu dọc mép mái, cửa hông (example/benthanh.png)
    for s in (-1, 1): c.add([box((cx + s * 20, yf + 3.4, 32), (2.4, .3, 15), (206, 44, 38), tex=lambda q, n, col: np.where((np.hypot(q[:, 0], np.mod(q[:, 2], 6) - 3) < 1.5)[:, None], np.array((250, 214, 84.)), np.array(col, float)))])
    PC = [(214, 60, 60), (240, 196, 60), (70, 150, 96), (84, 110, 190), (196, 90, 160)]
    for k in range(24):
        x = 12 + k * (X - 24) / 23
        if abs(x - cx) > 48: c.add([rod((x, Y - 8, 20), (x, Y - 8, 32), .3, (210, 206, 196)), box((x + 2.2, Y - 8, 29.6), (2.1, .2, 1.9), PC[k % 5])])
    for sy in (-1, 1): c.add([box((X - 7, Y / 2 + sy * 17, 17), (7, 5, 17), W, tex=plaster(3, .1)), box((X - 7, Y / 2 + sy * 17, 35), (7.8, 6, 1.1), W2)])
    c.add([box((X - 8, Y / 2, 15), (6, 13, 15), W, tex=plaster(4, .1)), box((X - 8, Y / 2, 31), (7, 13, 1.1), W2)] + arch_x(Y / 2, 9, X - 1.8, 8, 9, W2) + arch_x(Y / 2, 9, X - 1.2, 6.4, 9, DK))
    rng = np.random.default_rng(5)
    for x in (-34, -24, 24, 34): pot(c, cx + x, Y - 1.6, 0, rng, GREEN, 3.4, CONC)
    return fin(c)


def cathedral():
    """Nhà thờ Đức Bà theo example/nhathoducba1.png và nhatho2.png: 9 x 15 ô, gạch cam, mái ngói, cánh ngang,
    hậu cung có dãy nhà nguyện tròn, hai tháp chuông với chóp nhọn trắng bạc."""
    c, X, Y = canvas_for(9, 15, 176); B, T, O, SV = (198, 108, 76), (230, 210, 178), (216, 116, 60), (208, 214, 222); DK = (58, 44, 48)
    br, tl = tiles_tex(3.4, 1.9, .86), tiles_tex(4.4, 2.8, .78); cx = X / 2; R, P = rot(roll=math.pi / 2), rot(pitch=math.pi / 2)

    def groof(x, y, hw, hd, z, rise, along):
        a = math.atan2(rise, hw); l = math.hypot(rise, hw) / 2 + .8
        for s in (1, -1):
            c.add([box((x + s * hw / 2, y, z + rise / 2), (l, hd, .8), O, rot(pitch=s * a), tex=tl) if along == "y" else box((x, y + s * hw / 2, z + rise / 2), (hd, l, .8), O, rot(roll=-s * a), tex=tl)])
        n = int(rise / 1.4)
        for k in range(n):
            w = hw * (1 - (k + .8) / n)
            if w > .5: c.add([box((x, y, z + (k + .5) * rise / n), (w, hd - 1.2, rise / n / 2 + .05) if along == "y" else (hd - 1.2, w, rise / n / 2 + .05), B, tex=br)])
        c.add([box((x, y, z + rise + .8), (1, hd, .9) if along == "y" else (hd, 1, .9), (92, 62, 52))])
    c.add([box((cx, Y / 2, .5), (X / 2, Y / 2, .5), (176, 122, 98), tex=br)])
    # hậu cung: vành thấp, năm nhà nguyện, chóp tám cạnh
    ay = 58
    for a in (-10, 30, 90, 150, 190):
        t = math.radians(a + 180); x, y = cx + math.cos(t) * 38, ay + math.sin(t) * 38
        c.add([cyl((x, y, 11), 12, 11, B, tex=br), cyl((x, y, 22.4), 12.8, .8, T), cyl((x, y, 28.5), 13, 5.5, (150, 82, 60), r1=.8, tex=tl)])
    c.add([cyl((cx, ay, 15), 39, 15, B, tex=br), cyl((cx, ay, 30.6), 40, .8, T), cyl((cx, ay, 36), 40, 5, O, r1=26, tex=tl), cyl((cx, ay, 27), 25, 27, B, tex=br), cyl((cx, ay, 54.6), 26, .9, T), cyl((cx, ay, 66), 26, 11, O, r1=.8, tex=tl)])
    # lòng chính và hai gian bên
    c.add([box((cx, 142, 27), (24, 84, 27), B, tex=br), box((cx, 142, 54.4), (25.4, 84, .9), T), box((cx, 146, 15), (37, 78, 15), B, tex=br), box((cx, 146, 30.6), (38, 78, .8), T)])
    for s in (1, -1): c.add([box((cx + s * 31, 146, 35), (8, 78, .8), O, rot(pitch=s * .6), tex=tl)])
    for y in range(140, 214, 15):
        c.add(arch_x(y, 13, cx + 37.3, 3.6, 7, T) + arch_x(y, 13, cx + 37.7, 2.6, 7, DK) + arch_x(y, 44, cx + 24.3, 3, 4, T) + arch_x(y, 44, cx + 24.7, 2.1, 4, DK) + [box((cx + 38.6, y + 7.5, 14), (1.8, 1.5, 14), T)])
    groof(cx, 134, 26, 78, 55, 25, "y")
    # cánh ngang
    c.add([box((cx, 104, 27), (56, 20, 27), B, tex=br), box((cx, 104, 54.4), (57, 21.2, .9), T), box((cx, 104, 29), (56.6, 20.6, 1), T)])
    groof(cx, 104, 21, 57, 55, 23, "x")
    for y in (91, 104, 117): c.add(arch_x(y, 40, cx + 56.3, 3.8, 6, T) + arch_x(y, 40, cx + 56.7, 2.7, 6, DK) + arch_x(y, 12, cx + 56.3, 3.8, 7, T) + arch_x(y, 12, cx + 56.7, 2.7, 7, DK))
    for x in (cx + 32, cx + 45): c.add(arch_y(x, 40, 124.3, 3.4, 6, T) + arch_y(x, 40, 124.7, 2.4, 6, DK))
    # hai tháp chuông
    ty = Y - 20
    for s in (-1, 1):
        x = cx + s * 38
        c.add([box((x, ty, 48), (14, 14, 48), B, tex=br)])
        for ex in (-1, 1):
            for ey in (-1, 1): c.add([box((x + ex * 12.8, ty + ey * 12.8, 48), (2.2, 2.2, 48), (208, 130, 96), tex=br)])
        for z in (3, 27, 57, 66, 94): c.add([box((x, ty, z), (15.8, 15.8, 1.2), T)])
        for k in (-5, 5):
            c.add(arch_y(x + k, 76, ty + 14.4, 3.6, 8, T) + arch_y(x + k, 76, ty + 14.9, 2.5, 8, (226, 224, 218)) + [box((x + k, ty + 15.5, 69 + i * 2.6), (2.5, .2, .5), (112, 104, 104)) for i in range(7)])
            c.add(arch_x(ty + k, 76, x + 14.4, 3.6, 8, T) + arch_x(ty + k, 76, x + 14.9, 2.5, 8, (226, 224, 218)) + [box((x + 15.5, ty + k, 69 + i * 2.6), (.2, 2.5, .5), (112, 104, 104)) for i in range(7)])
            for z, h in ((37, 6), (12, 5)): c.add(arch_y(x + k * .84, z, ty + 14.8, 2.6, h, DK) + arch_x(ty + k * .84, z, x + 14.8, 2.6, h, DK))
        c.add([cyl((x, ty + 14.2, 45), 11, .5, T, R), cyl((x, ty + 14.6, 45), 8.8, .4, B, R), cyl((x, ty + 15.2, 49), 2.6, .4, DK, R), cyl((x + 14.2, ty, 45), 11, .5, T, P), cyl((x + 14.6, ty, 45), 8.8, .4, B, P), cyl((x + 15.2, ty, 49), 2.6, .4, DK, P)])
        # chóp nhọn: bệ, bốn đầu hồi nhỏ, tháp con ở góc, chóp chính, thánh giá
        st = stripes(3.4, .88, 1)
        c.add([box((x, ty, 99), (13, 13, 4.4), SV, tex=st), cyl((x, ty, 132), 13.4, 30, SV, r1=.7, tex=st), rod((x, ty, 160), (x, ty, 173), .6, (92, 90, 96)), rod((x - 3, ty, 169), (x + 3, ty, 169), .6, (92, 90, 96)), rod((x, ty - 3, 169), (x, ty + 3, 169), .6, (92, 90, 96))])
        for ex in (-1, 1):
            for ey in (-1, 1): c.add([box((x + ex * 12, ty + ey * 12, 102), (2, 2, 7), SV), cyl((x + ex * 12, ty + ey * 12, 112), 2.4, 3.4, SV, r1=.2)])
        for k in range(9):
            w = 6.4 * (1 - k / 9); c.add([box((x, ty + 11.6 - k * .35, 104 + k * 1.9), (w, 2.4, 1), SV), box((x + 11.6 - k * .35, ty, 104 + k * 1.9), (2.4, w, 1), SV)])
        c.add(arch_y(x, 104, ty + 14.3, 2, 3.4, DK) + arch_x(ty, 104, x + 14.3, 2, 3.4, DK))
    # mặt tiền giữa hai tháp: ba cửa, vòm lớn, đồng hồ, đầu hồi
    yf = Y - 11
    c.add([box((cx, yf - 6, 31), (24.5, 6, 31), B, tex=br), box((cx, yf - 5.6, 27), (24.5, 6.2, 1.1), T)])
    for k in range(15): c.add([box((cx, yf - 6, 62.8 + k * 1.6), (24 * (1 - k / 15), 6, .85), B, tex=br)])
    a = math.atan2(24, 24)
    for s in (1, -1): c.add([box((cx + s * 12, yf - 5.6, 75.4), (17.4, 6.4, .9), T, rot(pitch=s * a))])
    c.add([rod((cx, yf - 6, 86), (cx, yf - 6, 96), .7, T), rod((cx - 3, yf - 6, 93), (cx + 3, yf - 6, 93), .7, T)])
    c.add([cyl((cx, yf + .3, 40), 18.6, .5, T, R), cyl((cx, yf + .7, 40), 16.4, .5, (182, 94, 68), R), box((cx, yf + 1, 33.5), (19, 1, 5.6), B, tex=br), cyl((cx, yf + 1.3, 44), 7, .4, T, R), cyl((cx, yf + 1.7, 44), 5.6, .4, (86, 128, 164), R), box((cx, yf + 2.2, 44), (.5, .2, 5.6), T), box((cx, yf + 2.2, 44), (5.6, .2, .5), T)])
    c.add([cyl((cx, yf + .6, 67.6), 6, .5, T, R), cyl((cx, yf + 1.1, 67.6), 4.8, .4, (248, 248, 244), R), box((cx, yf + 1.6, 69), (.45, .2, 2.6), DARKM), box((cx + 1.4, yf + 1.6, 67.6), (1.8, .2, .45), DARKM)])
    for x, w, h in ((cx, 6.4, 8), (cx - 16, 4.4, 6.4), (cx + 16, 4.4, 6.4)): c.add(arch_y(x, h, yf + .8, w + 1.4, h, T) + arch_y(x, h, yf + 1.3, w, h, (104, 62, 44)) + [box((x, yf + 2, h), (.3, .2, h), (66, 40, 32))])
    c.add([box((cx, yf + 5, 1.2), (24, 5, 1.2), CONC), box((cx, yf + 3, 2.2), (22, 3, 1), CONC)])
    return fin(c)


def buu_dien():
    """Bưu điện Thành phố theo example/buudien.png: 15 x 7 ô, tường vàng, hai cánh cửa vòm xanh lá, khối giữa cao có vòm đồng hồ."""
    c, X, Y = canvas_for(15, 7, 118); W, T, G = (242, 190, 84), (252, 242, 216), (42, 92, 68); R = rot(roll=math.pi / 2); cx = X / 2
    pl = plaster(2, .1); yw = Y - 12; yc = Y - 3

    def body(x, y, hx, hy, z0, z1): c.add([box((x, y, (z0 + z1) / 2), (hx, hy, (z1 - z0) / 2), W, tex=pl)])
    body(cx, yw / 2, X / 2, yw / 2, 0, 46)
    c.add([box((cx, yw / 2, 2), (X / 2 + .5, yw / 2 + .5, 2), (188, 128, 66)), box((cx, yw / 2, 23), (X / 2 + .8, yw / 2 + .8, .9), T), box((cx, yw / 2, 21), (X / 2 + .5, yw / 2 + .5, .7), G), box((cx, yw / 2, 44), (X / 2 + .5, yw / 2 + .5, .9), G), box((cx, yw / 2, 47), (X / 2 + 1.8, yw / 2 + 1.8, 1.4), T)])
    # mái ngói thấp sau lan can, cột phát sóng
    c.add([box((cx, yw / 2, 49.4), (X / 2 - 4, yw / 2 - 4, 1.2), (170, 96, 70), tex=tiles_tex())]); layers(c, cx, yw / 2 - 4, X / 2 - 12, yw / 2 - 12, 50, 8, 26, 26, (178, 92, 66), tiles_tex())
    for k in range(20):
        x = 6 + k * (X - 12) / 19
        if abs(x - cx) > 38: c.add([box((x, yw - 1, 50), (1.2, 1.2, 2), T)])
    c.add([box((cx, yw - 1, 52.4), (X / 2, 1.3, .6), T)] + [box((X - 1, y, 50), (1.2, 1.2, 2), T) for y in range(6, int(yw), 11)] + [box((X - 1, yw / 2, 52.4), (1.3, yw / 2, .6), T)])
    c.add([cyl((cx - 34, 22, 84), 1.7, 32, (226, 226, 226), r1=.6, tex=lambda q, n, col: np.where((np.mod(q[:, 2], 13) < 6.5)[:, None], np.array((206, 62, 50.)), np.array((236, 236, 232.))))])
    # cửa sổ hai cánh
    for s in (-1, 1):
        for k in range(5):
            x = cx + s * (47 + k * 16)
            c.add(arch_y(x, 31, yw + .3, 5.6, 6, T) + arch_y(x, 31, yw + .8, 4.3, 6, G) + [box((x, yw + 1.4, 27 + i * 2.2), (4, .15, .35), (30, 68, 50)) for i in range(6)] + [box((x, yw + 1.2, 24.6), (6, 1.2, .6), T), box((x, yw + 1, 42), (1.4, .6, 1.2), T)])
            c.add([box((x, yw + .3, 11.4), (5.2, .5, 6.6), T), box((x, yw + .9, 11.4), (3.9, .4, 6), G, tex=stripes(1.8, .74, 1)), box((x, yw + 1, 19), (3, .7, 1.1), T)])
            if k < 5: c.add([box((x + s * 8, yw + .6, 34), (1.1, .7, 9.6), T)])
    for y in (16, 34, 52, 70, 88): c.add(arch_x(y, 31, X + .3, 5.4, 6, T) + arch_x(y, 31, X + .8, 4.1, 6, G) + [box((X + .4, y, 11.4), (.5, 5, 6.6), T), box((X + 1, y, 11.4), (.4, 3.8, 6), G, tex=stripes(1.8, .74, 1))])
    # khối giữa
    h = 38; body(cx, yc - 20, h, 20, 0, 74)
    for z, g, o in ((23, .9, T), (55, 1.2, T), (57, .8, G), (73, .8, G), (76, 1.5, T)): c.add([box((cx, yc - 20, z), (h + 1.4, 21.4, g), o)])
    for k in range(7): c.add([box((cx - 27 + k * 9, yc + .3, 65), (3.2, .5, 5.4), T), box((cx - 27 + k * 9, yc + .9, 65), (2.2, .4, 4.6), G, tex=stripes(1.8, .74, 1))])
    for y in (-34, -24, -14, -6): c.add([box((cx + h + .4, yc + y, 65), (.5, 3, 5.4), T), box((cx + h + 1, yc + y, 65), (.4, 2, 4.6), G)])
    for k, (w, z) in enumerate(((h, 79), (28, 82), (18, 85), (8, 88))): c.add([box((cx, yc - 6, z), (w, 5, 1.6), T if k % 2 else W)])
    c.add([ell((cx + s * x, yc - 2, z), (1.6, 1.6, 2.2), T) for s in (-1, 1) for x, z in ((h - 1, 82), (27, 85), (17, 88))]); flag(c, cx, yc - 6, 89, 20)
    for s in (-1, 1): c.add([box((cx + s * 28, yc + .4, 40), (4.2, .5, 7.4), T), box((cx + s * 28, yc + 1, 40), (3, .4, 6.4), G, tex=stripes(1.8, .74, 1)), box((cx + s * 36, yc + .7, 38), (1.8, 1, 16), T), box((cx + s * 28, yc + .4, 11), (3.6, .5, 7), T), box((cx + s * 28, yc + 1, 11), (2.6, .4, 6), G)])
    # vòm lớn: song sắt, đồng hồ, chữ, mái che
    c.add([cyl((cx, yc + .4, 34), 20, .6, T, R), box((cx, yc + .4, 17), (20, .6, 17), T), cyl((cx, yc + 1, 34), 17, .5, (70, 78, 82), R), box((cx, yc + 1, 17), (17, .5, 17), (52, 44, 42))])
    c.add([box((cx - 15 + k * 3, yc + 1.7, 36), (.35, .2, 11 - abs(k - 5) * .8), (196, 202, 200)) for k in range(11)] + [box((cx, yc + 1.8, 27), (17, .3, .7), (196, 202, 200))])
    c.add([cyl((cx, yc + 2, 36), 6.6, .5, (206, 214, 200), R), cyl((cx, yc + 2.5, 36), 5.3, .4, (108, 146, 126), R), box((cx, yc + 3, 37.8), (.45, .2, 2.6), T), box((cx + 1.4, yc + 3, 36), (1.8, .2, .45), T)])
    c.add([box((cx, yc + 2.2, 47.4), (15, .5, 3.2), (36, 84, 148), tex=sign_tex("BƯU ĐIỆN", 15, 3.2, (36, 84, 148), (252, 244, 220)))])
    c.add([box((cx, yc + 7, 22), (23, 8, .8), (120, 126, 124), rot(roll=.1), tex=stripes(4, .8)), box((cx, yc + 14.6, 20.8), (23, .4, 1.1), T)] + [rod((cx + s * 21, yc + 13, 0), (cx + s * 21, yc + 13, 21), .6, G) for s in (-1, 1)])
    c.add([box((cx, yc + 5, 1), (25, 6, 1), CONC), box((cx, yc + 2.4, 9), (12, .3, 8), (238, 196, 122))])
    # tường rào vàng, đèn chùm và cây tỉa tròn
    rng = np.random.default_rng(3)
    for s in (-1, 1):
        c.add([box((cx + s * 78, Y - 1.6, 3), (40, 1.4, 3), W), box((cx + s * 78, Y - 1.6, 6.4), (41, 1.9, .6), T), rod((cx + s * 32, Y - 1, 0), (cx + s * 32, Y - 1, 22), .7, G)] + [ell((cx + s * 32 + d, Y - 1, 23), 1.7, (250, 246, 224), glow=True) for d in (-3, 0, 3)])
        for d in (52, 84, 112): pot(c, cx + s * d, Y - 7, 0, rng, GREEN, 4, CONC)
    return fin(c)


def post_office(text="BƯU ĐIỆN", W=(226, 178, 92), G=(74, 116, 92)):
    c, X, Y = canvas_for(8, 5, 84); T = (244, 230, 194)
    c.add([box((X / 2, Y / 2, 23), (X / 2, Y / 2, 23), W, tex=plaster(2)), box((X / 2, Y / 2, 47), (X / 2 + 1.4, Y / 2 + 1.4, 1.6), T), box((X / 2, Y / 2, 23), (X / 2 + .6, Y / 2 + .6, 1), T)])
    c.add([box((X / 2, Y / 2, 50), (X / 2 - 5, Y / 2 - 5, 2), (142, 92, 74), tex=tiles_tex())])
    R = rot(roll=math.pi / 2); y = Y + 1
    c.add([box((X / 2, Y - 8, 27), (21, 9, 27), W, tex=plaster(4)), cyl((X / 2, Y - 8, 54), 21, 9, T, R), cyl((X / 2, y + .4, 55), 9, .6, (70, 56, 50), R), cyl((X / 2, y + 1, 55), 7.6, .5, (246, 242, 226), R), box((X / 2, y + 1.6, 58), (.6, .4, 3), DARKM), box((X / 2 + 2, y + 1.6, 55), (2.2, .4, .6), DARKM)])
    c.add([box((X / 2, y + .3, 14), (13, .5, 14), G), cyl((X / 2, y + .3, 28), 13, .5, G, R, tex=lambda q, n, col: np.array(col) * np.where(np.abs(np.sin(np.arctan2(q[:, 1], q[:, 0]) * 6)) < .3, 1.5, 1.)[:, None]), box((X / 2, y + .9, 11), (8, .4, 11), (244, 206, 136))])
    for x in (9, 26, 102, 119):
        for z in (11, 35):
            c.add([box((x, Y + .4, z), (4.6, .6, 7), G, tex=stripes(1.8, .74, 1)), cyl((x, Y + .4, z + 7), 4.6, .6, G, R), box((x, Y + 1, z - 8), (6, 1.2, .7), T)])
    for yy in (14, 38, 62):
        for z in (11, 35): c.add(side_window(yy, z, X, 4, 6, T))
    c.add([box((X / 2, y + .8, 41.5), (19, .8, 3.8), T, tex=sign_tex(text, 19, 3.8, T, (120, 60, 40)))])
    c.add([box((X / 2, Y + 4, .8), (24, 4, .8), CONC)])
    return fin(c)


def flag(c, x, y, z, h=22):
    c.add([rod((x, y, z), (x, y, z + h), .55, (206, 204, 196)), box((x + 6, y, z + h - 4.4), (5.6, .3, 3.9), (206, 40, 36)), ell((x + 6, y + .4, z + h - 4.4), (1.7, .3, 1.7), (248, 212, 70))])


def palace():
    """Dinh Độc Lập theo example/dinhdoclap*.png: 20 x 7 ô, tường kem, rèm hoa đá đốt trúc, chân đá ong, cọ trên sân thượng."""
    c, X, Y = canvas_for(20, 7, 108); W, W2, DK, RED = (242, 236, 218), (222, 212, 188), (62, 74, 78), (196, 92, 62); cx = X / 2; rng = np.random.default_rng(3); yf = Y - 14

    def stone(q, n, col):   # rèm hoa đá: từng đốt trúc phình giữa, thắt hai đầu, phía sau tối
        u, v = face_uv(q, n); a = np.abs(np.mod(u, 5.) - 2.5); b = np.abs(np.mod(v + 6, 6.) - 3) / 3
        on = (a < 1.75 - .95 * b) | (np.mod(u, 20.) < 1.5)
        return np.where((on & (np.abs(n[:, 2]) < .5))[:, None], np.array(W) * 1.0, np.array(DK, float))
    rough = tiles_tex(5, 2.6, .74)
    c.add([box((cx, Y / 2, 1.8), (X / 2, Y / 2, 1.8), (206, 162, 104), tex=rough), box((cx, Y / 2, 3.8), (X / 2 - .6, Y / 2 - .6, .4), CONC)])
    c.add([box((cx, yf / 2 + 2, 11), (X / 2 - 14, yf / 2 - 6, 7), (52, 66, 70), tex=stripes(8, 1.5)), box((cx, yf / 2 + 2, 19), (X / 2 - 4, yf / 2 + 1, 1.7), W)])       # tầng trệt lùi sâu
    c.add([box((x, yf + .6, 11), (1.2, 1.2, 7), W) for x in np.arange(44, X - 40, 11.6)] + [box((X - 7, y, 11), (1.2, 1.2, 7), W) for y in (14, 36, 58)])
    for s_ in (-1, 1): c.add([box((cx + s_ * (X / 2 - 24), yf / 2 + 2, 11), (18, yf / 2, 7), (126, 136, 122), tex=rough)] + [box((cx + s_ * (X / 2 - 24) + k, yf + 2.4, 11), (3, .5, 3.4), GLASS) for k in (-8, 8)])
    c.add([box((cx, yf / 2 + 1, 35), (X / 2 - 7, yf / 2 - 2, 14.6), W2, tex=plaster(2, .06))])
    c.add([box((cx, yf - .8, 34.6), (X / 2 - 48, .7, 13), DK, tex=stone), box((cx, yf, 47.2), (X / 2 - 10, 1, .9), W)])
    for x in np.arange(52, X - 46, 21.6):          # trụ đứng chia nhịp
        if abs(x - cx) > 26: c.add([box((x, yf + .8, 34.6), (1, 1.3, 14.4), W)])
    for s_ in (-1, 1):                              # hai đầu nhà: tường đặc, cửa sổ hai tầng
        for k in (-26, -13, 0, 13):
            x = cx + s_ * (X / 2 - 22) - s_ * 4 + k * .8
            c.add([box((x + 5, yf + .2, 34.6), (.9, 1, 14.2), W)] + [box((x, yf - .6, z), (2.6, .5, 3.6), GLASS) for z in (28, 40)] + [box((x, yf + .4, z - 4.4), (3.2, 1, .7), W) for z in (28, 40)])
    c.add([box((X - 7, yf / 2 + 1, 34.6), (.8, yf / 2 - 8, 12.6), DK, tex=stone)] + [box((X - 6.4, y, 34.6), (1, 1, 14.4), W) for y in (6, 26, 46, 66, 86) if y < yf])
    c.add([box((cx, yf / 2 + 1, 50.6), (X / 2 - 2, yf / 2 + 3, 1.7), W), box((cx, yf / 2 + 1, 52.6), (X / 2 - 5, yf / 2, .4), (204, 198, 182))])       # mái phẳng
    # khối giữa nhô ra: ba tầng ban công, bậc thềm
    c.add([box((cx, yf + 4, 24), (27, 6, 1.4), W), box((cx, yf + 4, 36), (25, 6, 1.3), W), box((cx, yf + 4, 50.4), (29, 9, 1.9), W), box((cx, yf - .2, 31), (24, 1, 17), (74, 88, 92), tex=stripes(6, 1.5)), box((cx, yf + 9.6, 27), (26, .4, 1.8), W2, tex=stripes(2.4, .8)), box((cx, yf + 9.6, 39), (24, .4, 1.8), W2, tex=stripes(2.4, .8))])
    c.add([box((cx + k * 13.4, yf + 8.6, 27), (1.3, 1.3, 23), W) for k in (-1.5, -.5, .5, 1.5)] + [box((cx, yf + 1.6, 10.6), (10, .5, 6.6), (128, 84, 54), tex=stripes(4, .8))])
    c.add([box((cx, yf + 9 + i, 3.6 - i * .7), (22 + i, 4, .5), W2) for i in range(5)])
    # sân thượng: mảng gạch đỏ, lầu tứ phương, hàng cọ
    c.add([box((cx + s_ * 104, 40, 53.2), (34, 20, .3), RED, tex=tiles_tex(4, 4)) for s_ in (-1, 1)] + [box((cx, 74, 53.2), (40, 10, .3), RED, tex=tiles_tex(4, 4))])
    c.add([box((cx, 38, 58), (42, 22, 5), (58, 72, 76), tex=stripes(7, 1.7)), box((cx, 38, 64), (52, 30, 1.6), W), box((cx, 34, 68), (24, 14, 2.6), W2, tex=stripes(5, .7)), box((cx, 34, 71.4), (30, 19, 1.1), W)])
    c.add([box((cx + sx * 40, 38 + sy * 20, 58), (1.4, 1.4, 5), W) for sx in (-1, -.33, .33, 1) for sy in (-1, 1)])
    c.add([cyl((58, 40, 53.7), 13, .3, (168, 164, 150)), cyl((58, 40, 54.1), 10, .2, (206, 60, 50)), cyl((58, 40, 54.4), 8.6, .2, (168, 164, 150))])
    for x in list(np.arange(20, cx - 50, 20)) + list(np.arange(cx + 54, X - 12, 20)):
        c.add([rod((x, yf - 5, 52.6), (x, yf - 5, 61), .5, (150, 124, 92))] + [ell((x + math.cos(a) * 2.4, yf - 5 + math.sin(a) * 2.4, 61.2), (2.7, .8, .7), (92, 134, 62), rot(yaw=a, pitch=.4)) for a in np.arange(0, 6.2, 1.05)])
    flag(c, cx, 34, 72, 26)
    for x in (20, 48, 76, 104, 216, 244, 272, 300):  # cây kiểng cắt tầng trước hiên
        c.add([rod((x, Y - 7, 4), (x, Y - 7, 9), .7, (110, 84, 60)), ell((x, Y - 7, 8.4), (4, 4, 2.3), (70, 112, 58)), ell((x, Y - 7, 12), (2.8, 2.8, 1.8), (82, 126, 64)), ell((x, Y - 7, 14.6), (1.6, 1.6, 1.3), (92, 138, 70))])
    return fin(c)


def gate():
    """Cổng sắt Dinh (example/dinhdoclap3.png): 6 x 1 ô, hai trụ có đèn, vòm uốn ở giữa, cánh cổng mở vào trong."""
    c, X, Y = canvas_for(6, 1, 66); G, L = (82, 90, 92), (128, 138, 138); y = 8; R = rot(roll=math.pi / 2)
    lace = lambda q, n, col: np.array(col) * np.where(np.abs(np.sin(q[:, 2] * 1.1) * 1.9 - (q[:, 0] + q[:, 1])) < .8, 1.7, .8)[:, None]
    for x in (5, X - 5):
        c.add([box((x, y, 1.6), (4, 4, 1.6), CONC), box((x, y, 21), (2.8, 2.8, 18), G, tex=lace), box((x, y, 39.6), (3.8, 3.8, .8), L), rod((x, y, 40), (x, y, 48), .6, G), cyl((x, y, 50), 1.8, 2.2, (232, 232, 220), r1=2.4), cyl((x, y, 52.6), 3.6, .5, G)])
        c.add([rod((x, y, 41), (x + k * 2.6, y, 45), .4, G) for k in (-1, 1)])
    c.add([rod((7, y, 37), (X - 7, y, 37), .7, G), cyl((X / 2, y, 42.4), 4.6, .5, G, R), cyl((X / 2, y + .5, 42.4), 3.4, .3, (150, 170, 178), R), rod((X / 2, y, 46), (X / 2, y, 51), .5, G)])
    for s in (-1, 1): c.add([rod((X / 2 + s * 5, y, 42), (X / 2 + s * 18, y, 38.4), .5, G), cyl((X / 2 + s * 14, y, 40), 2, .4, G, R), cyl((X / 2 + s * 24, y, 38.8), 1.5, .4, G, R)])
    for x in (9, X - 9):
        c.add([rod((x, y - k, 3), (x, y - k, 31 - k * .5), .35, G) for k in np.arange(0, 7.6, 1.8)] + [rod((x, y, z), (x, y - 7.4, z - 1), .45, G) for z in (5, 18, 31)])
    return fin(c)


def red_flag(c, rng):
    c.add([cyl((0, 0, .6), 1.6, .6, CONC), rod((0, 0, 0), (0, 0, 42), .5, (206, 204, 196)), box((4.6, 0, 34), (4.4, .25, 6.4), (208, 44, 38), rot(pitch=.12), tex=stripes(3, .88))])


def shelter(back=False):
    """Trạm xe buýt theo example/tramxebus.png: 6 x 1 ô. back = nhìn từ phía sau lưng trạm."""
    c, X, Y = canvas_for(6, 1, 46); F, BL = (62, 66, 74), (44, 104, 156); yb, yo = (2.6, 1) if not back else (13.4, -1)
    c.add([box((X / 2, 8, .5), (X / 2, 8, .5), (72, 128, 104))])
    n = 8; w = (X - 6) / n
    for k in range(n + 1): c.add([box((3 + k * w, yb, 15), (.8, 1.1, 14.6), F)])
    c.add([box((X / 2, yb, 28), (X / 2 - 3, .9, 1.6), F), box((X / 2, yb, 5), (X / 2 - 3, .7, .6), F)])
    for k in range(n):
        x = 3 + (k + .5) * w
        if k in (0, 3, 4, 7):   # bảng lộ trình
            base = (92, 190, 74) if k in (3, 7) else (236, 240, 238)
            def poster(q, m, col, k=k):
                z, u = q[:, 2], q[:, 0]; out = np.tile(np.array(col, float), (len(q), 1)); out[z > 7] = (240, 206, 60) if k in (0, 4) else (60, 140, 200)
                line = (np.mod(z, 2.4) < .7) & (z < 4) & (np.abs(u) < w * .3); out[line] = (120, 170, 190) if k in (0, 4) else (240, 246, 236); return out
            c.add([box((x, yb + yo * .8, 16), (w / 2 - 1.2, .4, 10), base, tex=poster if not back else None), box((x, yb - yo * .5, 16), (w / 2 - 1.1, .3, 10.2), (96, 102, 110))])
        else: c.add([box((x, yb, 24), (w / 2 - .9, .3, 2.6), (150, 184, 196)), box((x, yb, 8), (w / 2 - .9, .3, 2.4), (92, 98, 106))])
    for x in (X * .32, X * .72): c.add([box((x, yb + yo * 5, 5.4), (11, 1.7, .5), (150, 104, 70), tex=stripes(1.2, .8, 1))] + [box((x + k, yb + yo * 5, 2.8), (.5, 1.2, 2.4), F) for k in (-9, 9)])
    c.add([box((X / 2, 8 + yo * .6, 32), (X / 2 + .6, 8.4, .6), BL, rot(roll=.13 * yo), tex=stripes(w, .78)), box((X / 2, 8 + yo * 8.4, 32.6), (X / 2 + .8, .4, 1.2), (30, 66, 108))])
    for k in range(1, n, 2): c.add([rod((3 + k * w, yb, 29), (3 + k * w, 8 + yo * 7, 32), .5, F)])
    if not back: c.add([box((X / 2, 8 + yo * 8.9, 32.6), (22, .3, 2.4), (30, 84, 142), tex=sign_tex("TRẠM XE BUÝT", 22, 2.4, (30, 84, 142), (250, 250, 244)))])
    return fin(c)


def opera():
    """Nhà hát Thành phố theo example/nhahat1.png, nhahat2.png: 12 x 16 ô, vòm lớn mặt tiền, mái đá xám chạy dài phía sau."""
    c, X, Y = canvas_for(12, 16, 112); P, T, BASE, SL = (222, 168, 134), (248, 236, 214), (182, 112, 84), (92, 94, 104); cx = X / 2; R = rot(roll=math.pi / 2); DK, GLS = (46, 44, 52), (58, 68, 80)
    slate = tiles_tex(3.2, 1.8, .8)
    # khán phòng dài phía sau
    yh = 80; hh = 76
    c.add([box((cx, yh, 22), (72, hh, 22), P, tex=plaster(2, .08)), box((cx, yh, 5), (73.4, hh + 1, 5), BASE), box((cx, yh, 11), (73.6, hh + 1.2, 1), T), box((cx, yh, 26), (73, hh + .8, .8), T), box((cx, yh, 45), (75, hh + 2, 1.6), T)])
    layers(c, cx, yh, 72, hh - 1, 46.6, 15, 17, 14, SL, slate); layers(c, cx, yh, 55, hh - 15, 61.6, 10, 50, 22, (78, 80, 90), slate, .4)
    c.add([box((cx, yh, 62), (56, hh - 14, .7), (128, 130, 138))])
    for k in range(6):
        y = 16 + k * 23
        c.add(arch_x(y, 15, cx + 72.6, 4.4, 5, T) + arch_x(y, 15, cx + 73.1, 3.2, 4.6, GLS) + arch_x(y, 32, cx + 72.6, 4.4, 5, T) + arch_x(y, 32, cx + 73.1, 3.2, 4.6, GLS) + [box((cx + 73, y + 11.5, 28), (1.4, 2, 17), T)])
        c.add([box((cx + 66, y, 52), (4, 3.6, 4), T), cyl((cx + 66, y, 56), 3.6, 4, SL, rot(pitch=math.pi / 2)), cyl((cx + 70.2, y, 53), 2.3, .3, DK, rot(pitch=math.pi / 2))])
    # khối mặt tiền
    yp = Y - 52; hp = 28; y1 = yp + hp; hx = X / 2 - 8
    c.add([box((cx, yp, 25), (hx, hp, 25), P, tex=plaster(5, .08)), box((cx, yp, 6), (hx + 1.6, hp + 1.6, 6), BASE), box((cx, yp, 12.6), (hx + 2, hp + 2, 1), T), box((cx, yp, 50), (hx + 2.6, hp + 2.6, 1.8), T), box((cx, yp, 43.6), (hx + 1, hp + 1, .8), T)])
    for x, y, a, b in ((cx, y1 - 1, hx, 1.2), (cx + hx - 1, yp, 1.2, hp)):     # lan can con tiện trên nóc
        c.add([box((x, y, 54.6), (a, b, 2.6), T, tex=stripes(2.6, .66)), box((x, y, 57.6), (a + .6, b + .6, .7), T)])
    for x, y in ((8.6, y1 - .6), (cx - 46, y1 - .6), (cx + 46, y1 - .6), (X - 8.6, y1 - .6), (X - 8.6, yp - hp + 1)): c.add([box((x, y, 55.4), (2.6, 2.6, 4), T)])
    for s in (-1, 1): layers(c, cx + s * 48, yp - 3, 34, 21, 52, 20, 20, 14, SL, slate)                       # hai mái vuông hai bên
    for s in (-1, 1): c.add([rod((cx + s * 48, yp - 3, 72), (cx + s * 48, yp - 3, 88), .4, (70, 70, 78)), cyl((cx + s * 48, yp + 14.4, 60), 4, 1, (62, 62, 70), R)])
    def pil(x, y, face):   # trụ bổ tường
        c.add([box((x, y, 29), (2.6, 1, 14.6) if face == "y" else (1, 2.6, 14.6), P), box((x, y, 41.6), (3.4, 1.6, 1.6) if face == "y" else (1.6, 3.4, 1.6), T), box((x, y, 14.6), (3.4, 1.5, 1.2) if face == "y" else (1.5, 3.4, 1.2), T)])
    for s in (-1, 1):
        x = cx + s * 65
        c.add(arch_y(x, 26, y1 + .5, 7.6, 8, T) + arch_y(x, 26, y1 + 1, 5.6, 8, GLS) + [box((x, y1 + 1.4, 27), (.5, .3, 12), DK), box((x, y1 + 1.4, 28), (5.4, .3, .5), DK), box((x, y1 + 1.6, 17), (8, 1.6, .8), T)])
        for k in (-14, 14): pil(x + k, y1 + .8, "y")
        c.add([ell((cx + s * 44, y1 + .8, 33), (2.6, .8, 5), T), ell((cx + s * 44, y1 + .8, 19), (3, .8, 3), T)])   # phù điêu
    for y in (yp - 14, yp + 12):
        c.add(arch_x(y, 26, X - 7.5, 6, 8, T) + arch_x(y, 26, X - 7, 4.4, 8, GLS) + [box((X - 6.6, y, 17), (1.4, 6.6, .8), T)])
    for y in (yp - 26, yp - 1, yp + 25): pil(X - 7.2, y, "x")
    # vòm chính nhô ra, hốc sâu có ban công
    yv = y1 + 5; RV = 37; zc = 41
    c.add([box((cx, yv - 3, zc / 2), (RV, 8, zc / 2), P), cyl((cx, yv - 3, zc), RV, 8, T, R), box((cx, yv - 3, 6), (RV + 1.4, 9.2, 6), BASE), box((cx, yv - 3, 12.6), (RV + 1.8, 9.6, 1), T)])
    beads = lambda q, n, col: np.array(col) * np.where((np.mod(np.arctan2(q[:, 1], q[:, 0]) * 16, 2) < .8), .8, 1.)[:, None]
    c.add([cyl((cx, yv + 5.3, zc), RV - 2.6, .4, (232, 214, 184), R, tex=beads), cyl((cx, yv + 5.8, zc), RV - 7, .4, P, R), cyl((cx, yv + 6.2, zc), RV - 10, .4, T, R)])
    for s in (-1, 1):     # cột đôi hai bên vòm
        for k in (30.5, 36): c.add([rod((cx + s * k, yv + 6.6, 13), (cx + s * k, yv + 6.6, 38), 2.1, P, r1=1.8), box((cx + s * k, yv + 6.4, 39.6), (2.9, 2.6, 1.6), T)])
        c.add([box((cx + s * 33, yv + 6, 42), (7, 3, 1), T)])
    r = RV - 12.5
    def niche(q, n, col):   # hốc tối dần vào trong, nan hoa trang trí phía trên
        a = np.arctan2(q[:, 1], q[:, 0]); d = np.hypot(q[:, 0], q[:, 1]) / r
        ribs = (np.abs(np.sin(a * 6)) < .2) | (np.abs(d - .74) < .05)
        return np.where(ribs[:, None], np.array((228, 206, 172.)), np.array((150, 104, 84.)) * (.62 + .5 * np.clip(d, 0, 1))[:, None])
    c.add([cyl((cx, yv + 6.7, zc), r, .4, P, R, tex=niche), box((cx, yv + 6.7, 25), (r, .4, 17), (128, 86, 70))])
    for x in (-14.6, 0, 14.6):
        c.add(arch_y(cx + x, 33, yv + 7.2, 4.6, 7, T, .4) + arch_y(cx + x, 33, yv + 7.6, 3.6, 7, DK, .4) + [box((cx + x, yv + 7.2, 11.4), (5, .4, 9.6), T), box((cx + x, yv + 7.6, 11), (4, .4, 9), DK), box((cx + x, yv + 8, 10), (2.6, .3, 7.4), (236, 190, 116))])
    c.add([box((cx, yv + 10, 22.6), (r + 2, 3.8, 1.2), T), box((cx, yv + 13, 26), (r + 1, .4, 2.4), (52, 48, 52), tex=stripes(1.8, .5)), box((cx, yv + 13, 28.6), (r + 1.4, .7, .5), (60, 56, 58))])
    for x in (-8, 8):     # hai tượng nữ thần đỡ ban công
        c.add([box((cx + x, yv + 11.4, 4.6), (2.6, 2.6, 4.6), BASE), rod((cx + x, yv + 11.4, 9), (cx + x, yv + 11.4, 18), 1.9, (246, 244, 236), r1=1.4), ell((cx + x, yv + 11.4, 19.8), 1.6, (246, 244, 236))])
    # nhóm tượng trên đỉnh vòm
    zt = zc + RV
    c.add([box((cx, yv - 2, zt + .6), (11, 5, 2), T), ell((cx, yv - 1, zt + 6), (3, 2.4, 5), T), ell((cx, yv - 1, zt + 12), 1.8, T)])
    for s in (-1, 1): c.add([ell((cx + s * 6, yv - 1, zt + 5), (3, 2.2, 3.6), T), ell((cx + s * 6, yv - 1, zt + 9.4), 1.5, T), ell((cx + s * 5, yv - 3, zt + 11), (5.4, .8, 1.9), T, rot(pitch=-s * .7)), ell((cx + s * 11, yv - 1, zt + 2.6), (4, 2, 2), T, rot(pitch=s * .5))])
    # bậc tam cấp rộng
    for k in range(6): c.add([box((cx, y1 + 9 + k * 1.1, .7 + (5 - k) * 1.15), (46 + k * 1.5, 8 + k * 1.1, .7), (196, 188, 176))])
    for s in (-1, 1): pot(c, cx + s * 80, y1 + 4, 0, np.random.default_rng(7), GREEN, 5, T)
    return fin(c)


def city_hall():
    """Trụ sở UBND Thành phố: 20 x 6 ô, tháp đồng hồ giữa, hai chái hai bên."""
    c, X, Y = canvas_for(20, 6, 112); W, T, RF = (236, 200, 132), (250, 240, 214), (158, 78, 58); cx = X / 2; R = rot(roll=math.pi / 2); DK = (70, 76, 84); y0 = Y - 12
    c.add([box((cx, y0 / 2 + 2, 20), (X / 2 - 6, y0 / 2 - 4, 20), W, tex=plaster(4, .12)), box((cx, y0 / 2 + 2, 20.5), (X / 2 - 5, y0 / 2 - 3, .9), T), box((cx, y0 / 2 + 2, 41), (X / 2 - 4, y0 / 2 - 2, 1.4), T)])
    c.add([box((cx, y0 / 2 + 2, 46), (X / 2 - 9, y0 / 2 - 8, 4.4), RF, tex=tiles_tex(3, 2.2)), box((cx, y0 / 2 + 2, 51), (X / 2 - 14, y0 / 2 - 14, 1), (120, 60, 46))])
    for x in np.arange(18, X - 10, 13):
        if abs(x - cx) < 34: continue
        c.add([box((x, y0 - 1.6, 9), (4, .5, 7.4), T), box((x, y0 - 1.1, 9), (3, .5, 6.6), DK), cyl((x, y0 - 1.1, 15.6), 3, .5, DK, R), box((x, y0 - 1.6, 30), (4, .5, 7.4), T), box((x, y0 - 1.1, 30), (3, .5, 6.4), (88, 120, 132)), rod((x + 6.5, y0 - 1, 1), (x + 6.5, y0 - 1, 40), 1.1, T)])
    for yy in (16, 34, 52, 70): c.add(side_window(yy, 30, X - 6, 3.4, 6, T) + side_window(yy, 10, X - 6, 3.4, 6, T))
    for x in (30, X - 30):    # hai chái
        c.add([box((x, y0 - 2, 23), (19, 8, 23), W, tex=plaster(6, .1)), box((x, y0 - 2, 47), (20.6, 9.6, 1.5), T), box((x, y0 + 6.4, 31), (9, .5, 9), T), box((x, y0 + 6.9, 31), (7, .5, 8), (88, 120, 132)), cyl((x, y0 + 6.9, 39), 7, .5, (88, 120, 132), R), box((x, y0 + 6.9, 9), (6, .5, 8.6), DK), cyl((x, y0 + 6.9, 17.6), 6, .5, DK, R)])
        c.add([cyl((x, y0 - 6, 55), 21, 7, RF, r1=9, tex=tiles_tex(3, 2.2)), box((x, y0 - 6, 62.6), (6.6, 6.6, .8), T)] + [rod((x + k, y0 + 7, 1), (x + k, y0 + 7, 46), 1.3, T) for k in (-14, 14)])
    # khối giữa + tháp
    c.add([box((cx, y0, 26), (32, 10, 26), W, tex=plaster(7, .1)), box((cx, y0, 53), (34, 12, 1.6), T), box((cx, y0 + 1, 58), (22, 8, 4), W), box((cx, y0 + 1, 62.6), (24, 10, 1.1), T)])
    for x in (-20, 0, 20): c.add([box((cx + x, y0 + 10.4, 10), (6.4, .5, 9.4), DK), cyl((cx + x, y0 + 10.4, 19.4), 6.4, .5, DK, R), box((cx + x, y0 + 10.4, 34), (6.4, .5, 9), T), box((cx + x, y0 + 10.9, 34), (5, .5, 8), (88, 120, 132)), cyl((cx + x, y0 + 10.9, 42), 5, .5, (88, 120, 132), R)])
    c.add([rod((cx + x, y0 + 11.6, 1), (cx + x, y0 + 11.6, 52), 1.6, T) for x in (-30, -10, 10, 30)] + [box((cx, y0 + 13, 24), (31, 3.4, .9), T)])
    c.add([box((cx, y0 - 4, 72), (10, 9, 12), W, tex=plaster(8, .1)), box((cx, y0 - 4, 84.6), (12, 11, 1.1), T), cyl((cx, y0 + 5.2, 74), 6.4, .5, DK, R), cyl((cx, y0 + 5.7, 74), 5.4, .5, (250, 248, 236), R), box((cx, y0 + 6.3, 76), (.5, .3, 2.2), DK), box((cx + 1.4, y0 + 6.3, 74), (1.6, .3, .5), DK), cyl((cx, y0 - 4, 90), 9, 5, RF, r1=2)])
    c.add([cyl((cx + 10.2, y0 - 4, 74), 5.4, .5, (250, 248, 236), rot(pitch=math.pi / 2))]); flag(c, cx, y0 - 4, 94, 17)
    c.add([box((cx, y0 + 14 + i * 2, 2.4 - i * .8), (26, 2.6, .5), CONC) for i in range(2)])
    return fin(c)


def bitexco():
    """Tháp Bitexco theo example/bitexco.png: 6 x 6 ô. Thân cong vuốt lên lệch về bên phải màn hình, sân trực thăng nhô ra bên trái."""
    c, X, Y = canvas_for(6, 6, 280); GL = (84, 106, 130); cx = 48; Z0, HT, n = 10, 250, 66; rt = 2 ** -.5
    at = lambda off: (cx + off * rt, cx - off * rt)      # dời theo phương ngang màn hình
    def skin(q, n_, col):
        a = np.arctan2(q[:, 1], q[:, 0]); fl = np.floor((q[:, 2] + 500) / 3.8)
        k = .84 + .26 * hash2(np.floor(a * 7), fl, 5) + .16 * np.cos(a * 2 - .6)
        return np.array(col) * (np.where(np.mod(q[:, 2] + 500, 3.8) < .9, 1.32, k) * np.where(np.mod(a * 14, 1) < .1, .86, 1.))[:, None]
    main = lambda t: float(np.interp(t, [0, .18, .36, .52, .68, .84, .96, 1], [35, 34, 31, 27, 21, 14, 8.6, 5.4]))
    side = lambda t: float(np.interp(t, [0, .3, .66], [23, 21, 15.5]))
    c.add([box((cx, cx, 5), (46, 46, 5), (190, 194, 196), tex=stripes(6, .62)), box((cx, cx, 10.4), (47, 47, .7), (222, 224, 222))])
    c.add([box((76, 66, 26), (15, 22, 17), (104, 138, 150), tex=stripes(5, .74)), box((76, 66, 43.6), (16, 23, .8), (208, 212, 212))])     # khối phụ thấp dưới chân tháp
    h = HT / n
    for k in range(n):
        t0, t1 = k / n, (k + 1) / n; z = Z0 + (k + .5) * h
        r0, r1 = main(t0), main(t1); x, y = at(36 - 4 * t0 - r0)
        c.add([cyl((x, y, z), r0, h / 2 + .05, (134, 132, 128) if .345 < t0 < .385 else GL, r1=r1, tex=None if .345 < t0 < .385 else skin)])
        if t0 < .67:
            r = side(t0); x, y = at(-37 + 10 * t0 + r)
            c.add([cyl((x, y, z), r, h / 2 + .05, (70, 88, 110), r1=side(t1), tex=skin)])
    # sân bay trực thăng: đĩa mỏng nhô hẳn ra ngoài
    z = Z0 + .68 * HT; x, y = at(-31)
    c.add([cyl((x, y, z - 3.4), 10, 3, (120, 128, 134), r1=20), cyl((x, y, z), 21.5, 1.1, (176, 182, 184)), cyl((x, y, z + 1.3), 20, .3, (84, 92, 98)), cyl((x, y, z + 1.6), 14, .2, (236, 200, 70)), cyl((x, y, z + 1.9), 12.2, .2, (84, 92, 98))])
    W = (240, 238, 226); c.add([box((x - 3, y, z + 2.3), (1, 6, .2), W), box((x + 3, y, z + 2.3), (1, 6, .2), W), box((x, y, z + 2.3), (3, 1, .2), W)])
    x, y = at(36 - 4 - main(1)); c.add([rod((x, y, Z0 + HT), (x, y, Z0 + HT + 9), .5, (180, 186, 190))])
    return fin(c)


def statue(c, rng):   # tượng Đức Mẹ Hòa Bình trước nhà thờ
    W, SH = (240, 240, 236), (222, 222, 220); d = .7071   # mặt hướng về phía camera
    c.add([cyl((0, 0, 1.2), 11, 1.2, CONC), cyl((0, 0, 3), 8.4, .8, (150, 88, 72)), cyl((0, 0, 7), 5.4, 3.6, (128, 70, 60)), cyl((0, 0, 11), 6.4, .7, (166, 104, 86))])
    c.add([cyl((0, 0, 18.5), 4.4, 7, W, r1=2.7, tex=stripes(1.5, .9)), ell((0, 0, 27), (2.9, 2.9, 3.4), W), ell((-.5, -.5, 32.4), 2.3, SH), ell((.6, .6, 32), 1.6, W), ell((-.9, -.9, 27), (2.9, 2.9, 5), SH)])
    for s in (-1, 1): c.add(limb((s * 2.4 * d, -s * 2.4 * d, 28), (2.6 * d + s * .5, 2.6 * d - s * .5, 26.4), 1, W))
    c.add([ell((2.4, 2.4, 26.6), 1.1, (212, 210, 204))])


def book_stall(c, rng):   # quầy đường sách
    pal = [(188, 62, 52), (58, 104, 160), (226, 178, 66), (92, 142, 88), (236, 230, 214)]
    c.add([box((0, 0, 4), (13, 6, 4), WOOD, tex=stripes(5, .8))])
    for i in range(24): c.add([box((-11 + (i % 12) * 2, 2.6 - (i // 12) * 4.4, 9.6), (.8, 1.7, 1.7), pal[rng.integers(5)])])
    for x in (-12.4, 12.4): c.add([rod((x, y, 8), (x, y, 25), .45, WOOD) for y in (-5, 5)])
    c.add([box((0, 0, 26), (15, 8.4, .7), (188, 62, 52), rot(roll=-.14), tex=awning_tex(step=3.6))])


def fountain(c, rng):   # đài phun nước hoa sen
    c.add([cyl((0, 0, 2.2), 21, 2.2, CONC), cyl((0, 0, 4.3), 18.4, .3, (92, 150, 160)), cyl((0, 0, 7), 2.4, 3, CONC)], t=(-8, -8, 0))
    for i in range(10):
        a = i * .628; c.add([ell((math.cos(a) * 5, math.sin(a) * 5, 11.6), (3.4, 1.7, 1.2), (226, 142, 160), rot(yaw=a, pitch=-.6))], t=(-8, -8, 0))
    c.add([ell((0, 0, 12.6), 2.4, (240, 206, 96))], t=(-8, -8, 0))
    c.add([rod((math.cos(a) * 11, math.sin(a) * 11, 4), (math.cos(a) * 9.4, math.sin(a) * 9.4, 13), .5, (206, 230, 234), r1=.25) for a in np.arange(0, 6.2, .785)], t=(-8, -8, 0))


def fence(axis):
    """Hàng rào sắt chân tường, dài 1 ô."""
    c, X, Y = canvas_for(1, 1, 30); W = (214, 206, 186); G = (74, 92, 84)
    def P(u, z, hu, hz, w, col): return box((8 + u, 8, z) if axis == 0 else (8, 8 + u, z), (hu, w, hz) if axis == 0 else (w, hu, hz), col)
    c.add([P(0, 2.4, 8, 2.4, 1.6, W), P(0, 5, 8, .4, 2, CONC), P(-6.6, 9, 1.4, 9, 1.7, W), P(-6.6, 18.4, 2, .6, 2.2, CONC), P(0, 15.6, 8, .4, .4, G), P(0, 7.4, 8, .4, .4, G)] + [P(u, 11.4, .35, 5.8, .35, G) for u in np.arange(-3.6, 8, 2.3)])
    return fin(c)


def alley_wall():
    c, X, Y = canvas_for(1, 3, 34); rng = np.random.default_rng(1)
    c.add([box((8, Y / 2, 10), (4, Y / 2, 10), (150, 88, 70), tex=tiles_tex(4.4, 2.2, .78)), box((8, Y / 2, 20.6), (5, Y / 2, .8), CONC)])
    c.leaves((10, 14, 19), (6, 13, 6), 420, GREEN, rng); c.leaves((13, 16, 12), (3, 9, 8), 240, GREEN, rng)
    return fin(c)


# ---------- đồ vật nhỏ; neo ở giữa cạnh dưới + 12px ----------
def prop(w, h, fn, seed=0):
    c = Canvas(w, h, w // 2, h - 12); fn(c, np.random.default_rng(seed)); return fin(c)


def bark(q, n, c):
    a = np.arctan2(q[:, 1], q[:, 0])
    return np.array(c) * (.8 + .42 * noise(a * 5 + 20, q[:, 2] * .16, 1, 3) - .2 * (noise(a * 9 + 40, q[:, 2] * .2, 1, 6) > .66))[:, None]


def roots(c, r, col):
    for a in np.arange(0, 6.2, 1.05): c.add([rod((math.cos(a) * r * .3, math.sin(a) * r * .3, r * 1.4), (math.cos(a) * r * 1.9, math.sin(a) * r * 1.9, 0), r * .42, col, r1=r * .2)])


def tree(kind):
    def f(c, rng):
        B = (128, 108, 86)
        if kind == 4:   # dừa
            pts = [(0, 0, 0), (1.5, 0, 16), (4, 0, 32), (8, -1, 46)]
            for a, b in zip(pts, pts[1:]): c.add([rod(a, b, 2, (142, 118, 90), r1=1.6, tex=stripes(3, .72, 1))])
            for i in range(13):
                a = i * 2.4; ln = 17 + (i % 3) * 3; lift = [7, 3, -1][i % 3]
                for t in np.linspace(.12, 1, 13):
                    p = np.array([8 + math.cos(a) * ln * t, -1 + math.sin(a) * ln * t, 47 + lift * t * 2.4 - 17 * t * t])
                    c.leaves(p, (1.6 + 1.7 * (1 - t), 1.6 + 1.7 * (1 - t), 1), 9, GREEN, rng)
            c.add([ell((8 + math.cos(a) * 2.6, -1 + math.sin(a) * 2.6, 44.5), 2, (112, 128, 56)) for a in (0, 1.6, 3.4)])
            return
        cols, tall, r = {0: (GREEN, 26, 20), 1: (LIME, 56, 17), 2: (leaf_cols((222, 128, 160)), 24, 18), 3: (RED_F, 25, 20)}[kind]
        c.add([rod((0, 0, 0), (0, 0, tall + 8), 3.6 if kind != 1 else 4.6, B, r1=2.4 if kind != 1 else 3.4, tex=bark)]); roots(c, 3.6, B)
        for a, z in ((.6, .6), (2.8, .7), (4.6, .55)): c.add([rod((0, 0, tall * z + 4), (math.cos(a) * r * .6, math.sin(a) * r * .6, tall + 9), 1.4, B, r1=.8, tex=bark)])
        blobs = [(0, 0, 14, 1.)] + [(math.cos(a) * .62, math.sin(a) * .62, 6 + (i % 2) * 5, .66) for i, a in enumerate(np.arange(0, 6.1, .9))]
        for x, y, z, k in blobs: c.leaves((x * r, y * r, tall + z), (r * k, r * k, r * k * .72), int(720 * k), cols, rng, 3)
        if kind == 3: c.leaves((0, 0, tall + 7), (r, r, 8), 420, GREEN, rng, 3)
    return prop(*{4: (110, 150), 1: (110, 210)}.get(kind, (120, 150)), f, kind + 3)


def lamp(c, rng):
    G = (108, 116, 124)
    c.add([cyl((0, 0, 2), 1.8, 2, G), rod((0, 0, 3), (0, 0, 50), .9, G, r1=.65), rod((0, 0, 50), (2, 2, 54), .65, G), rod((2, 2, 54), (9, 9, 55), .6, G), ell((10.5, 10.5, 54.4), (3.6, 3.6, .9), (176, 184, 190)), ell((10.5, 10.5, 53.7), (2.8, 2.8, .7), (255, 238, 180), glow=True)])


def pole(c, rng):
    c.add([rod((0, 0, 0), (0, 0, 72), 1.9, (164, 158, 148), r1=1.4, tex=plaster(2, .3)), box((0, 0, 68), (.8, 9, .8), (92, 84, 78)), box((0, 0, 60), (.8, 8, .8), (92, 84, 78)), cyl((3.6, 1, 48), 3, 5.6, (122, 132, 138)), box((0, 1.9, 17), (1.5, .3, 3), YELM), box((0, 2, 27), (3, 1.4, 4), (150, 154, 156))])
    c.add([rod((0, x, 60.8), (0, x, 63), .6, (150, 74, 56)) for x in (-7, -3.5, 3.5, 7)])
    c.add([rod((-2, 1.4, 58), (2.4, 1.8, 52), .5, DARKM), rod((-1.6, 1.6, 55), (2, 1.8, 44), .4, DARKM)])


YELM = (232, 188, 54)


def cart(k):
    def f(c, rng):   # tủ kính bán hàng rong
        a = [(188, 60, 48), (58, 104, 150)][k]
        for x in (-7, 7): c.add([cyl((x, 5, 2.6), 2.6, .5, (36, 36, 42), rot(roll=math.pi / 2)), cyl((x, -5, 2.6), 2.6, .5, (36, 36, 42), rot(roll=math.pi / 2))])
        c.add([box((0, 0, 8), (11, 5.6, 4.6), (184, 188, 188), tex=plaster(4, .3)), box((0, 5.7, 8), (10, .2, 3.4), a, tex=sign_tex(["MÌ", "MÍA"][k], 10, 3.4, a, (250, 236, 190)))])
        c.add([box((0, -2, 17), (10.4, 3, 4.4), (120, 154, 160))])
        pal = [(214, 150, 74), (150, 170, 70), (196, 70, 54), (236, 206, 110)]
        for i in range(14): c.add([ell((-9 + (i % 7) * 3, 1.8 + (i // 7) * 1.8, 13.8), (1.6, 1, 1), pal[(i + k) % 4])])
        for x in (-10.6, 10.6): c.add([rod((x, 5, 12), (x, 5, 29), .4, (190, 194, 194)), rod((x, -5, 12), (x, -5, 29), .4, (190, 194, 194))])
        c.add([box((0, 1, 30), (13, 9, .6), a, rot(roll=-.12), tex=awning_tex(step=3))])
    return f


def stools(c, rng):
    c.add([box((0, 0, 7), (4.4, 4.4, .5), (66, 108, 158)), box((0, 0, 3.4), (3.4, 3.4, 3.2), (44, 78, 122)), cyl((-1, 1, 8.6), .8, 1.2, (150, 96, 60)), cyl((1.6, -1, 8.4), .7, .9, (236, 230, 214))])
    for x, y in ((-9, 1), (8, -3), (1, 9.4)): c.add([box((x, y, 4.6), (2.2, 2.2, .5), (200, 56, 46)), box((x, y, 2.1), (1.7, 1.7, 2.1), (150, 38, 34))])


def bench(c, rng):
    c.add([box((x, 0, 2.4), (.9, 3.2, 2.4), CONC) for x in (-9, 9)] + [box((0, y, 5.2), (12, .9, .5), WOOD) for y in (-2.4, 0, 2.4)] + [box((0, -3.4, z), (12, .4, .9), WOOD) for z in (8, 10.6)] + [rod((x, -3.6, 4), (x, -3.8, 11.6), .5, DARKM) for x in (-9, 9)])


def boat(c, rng):
    W = (124, 80, 54)
    c.add([ell((0, 0, 3), (32, 8.4, 5), W, tex=stripes(2.4, .8, 1)), box((0, 0, 6.6), (24, 6, .5), (160, 112, 74), tex=stripes(5, .8)), rod((27, 0, 5), (36, 0, 11), 2.4, W, r1=.8), rod((-27, 0, 5), (-34, 0, 9), 2.4, W, r1=1), cyl((-4, 0, 9.4), 7.4, 13, (176, 144, 92), rot(pitch=math.pi / 2), tex=stripes(3, .78, 1)), ell((31, 3, 8), (1, .5, 1), (236, 230, 214)), box((14, 0, 9), (3, 3, 2), (168, 60, 50))])
    c.add([rod((-14, 0, 14), (-14, 0, 26), .4, WOOD), box((-18, 0, 23.4), (4, .2, 2.4), (206, 44, 40)), ell((-18, .4, 23.4), (1.1, .2, 1.1), (246, 208, 70))])


def bush(c, rng):
    for x, r in ((-10, 7), (0, 8.4), (10, 7)): c.leaves((x, 0, r * .6), (r, r * .9, r * .8), 330, [GREEN, LIME, GREEN][int(x / 10) + 1], rng)
    for i in range(9): c.leaves((rng.uniform(-14, 14), rng.uniform(2, 7), rng.uniform(5, 9)), (.8, .8, .8), 5, leaf_cols((236, 170, 190)), rng)


def crates(c, rng):
    def tex(q, n, col): return np.array(col) * np.where((np.mod(face_uv(q, n)[0], 2.4) < .9) & (np.mod(face_uv(q, n)[1] + 9, 2.6) < 1.4), .45, 1.)[:, None]
    c.add([box((0, 0, 3), (5, 4, 3), (178, 48, 44), tex=tex), box((.4, 0, 9), (5, 4, 3), (52, 78, 160), tex=tex), box((-9, 5, 2.6), (4, 3.4, 2.6), (176, 134, 90)), box((-9, 5, 5.3), (.9, 3.5, .1), (226, 206, 160))])


def planter(c, rng):
    for i, x in enumerate((-9, 0, 9)):
        c.add([cyl((x, 0, 3), 3, 3, (156, 90, 64), r1=3.8)]); c.leaves((x, 0, 9), (4.6, 4.4, 4.4), 190, [GREEN, LIME, GREEN][i], rng)
        if i != 1: c.leaves((x, 1.4, 11), (3.6, 3, 2.4), 34, RED_F, rng)


def flags(c, rng):
    for i, col in enumerate(((198, 46, 44), (196, 70, 130), (92, 156, 74), (232, 186, 60))):
        x = i * 8 - 12
        c.add([rod((x, 0, 0), (x, 0, 40), .45, (196, 196, 190)), box((x + 3, 0, 32), (2.8, .25, 6.6), col, rot(pitch=.1), tex=stripes(2.6, .86))])


def flowerbed(c, rng):   # bồn hoa tròn hai bên Nhà hát
    c.add([cyl((-4, -4, 1), 15, 1, CONC), cyl((-4, -4, 2), 13.4, .5, (104, 130, 62))])
    for r, col, n in ((11, (206, 66, 70), 26), (7, (238, 190, 74), 16), (3, (222, 120, 160), 8)):
        for i in range(n): c.add([ell((-4 + math.cos(i * 6.283 / n) * r, -4 + math.sin(i * 6.283 / n) * r, 3.2), 1.3, col)])


# ---------- vật liệu mặt đất: ảnh 384x192 lặp liền mạch (chu kỳ 8 ô) ----------
def ground():
    W, H, N, Q = 384, 192, 128, 3
    yy, xx = np.mgrid[0:H * Q, 0:W * Q]; sx, sy = (xx + .5) / Q, (yy + .5) / Q
    x, y = (sx / 1.5 + sy / .75) / 2, (sy / .75 - sx / 1.5) / 2
    n = lambda s, seed: noise(x, y, s, seed, N)

    def shade(c, k): return np.array(c, float) * k[..., None]
    def lines(d, w): return d < w
    big = .86 + .2 * n(32, 1) + .1 * n(8, 2)
    out = {}
    grass = .55 + .55 * n(2, 3) + .3 * n(16, 4) - .25 * (n(1, 5) > .7)
    out["grass"] = shade((84, 108, 48), grass)
    # gạch con sâu hình quạt: các vòng tròn đồng tâm xếp vảy cá
    R = 16.; low = np.full(x.shape, 1e9); best = np.zeros(x.shape); ang = np.zeros(x.shape); cell = np.zeros(x.shape)
    for j in range(16):
        for i in range(4):
            dx = np.mod(x - i * 32 - (j % 2) * 16 + 64, N) - 64; dy = np.mod(y - j * 8 + 64, N) - 64
            d = np.hypot(dx, dy); m = (d < R) & (dy < low)   # vòng có tâm thấp nhất nằm trên cùng
            low = np.where(m, dy, low); best = np.where(m, d, best); ang = np.where(m, np.arctan2(dy, dx), ang); cell = np.where(m, i * 31 + j, cell)
    ring = np.floor(best / 2.7); joint = np.mod(best, 2.7) < .55
    seg = np.maximum(3, np.round(2 * np.pi * (ring + .5) * 2.7 / 4.6)); a = (ang / (2 * np.pi) + .5) * seg + ring * .5
    joint |= (np.mod(a, 1) * (2 * np.pi * (ring + .5) * 2.7 / seg)) < .5
    stone = hash2(np.floor(a) + ring * 97, np.mod(cell, 97), 8)
    out["cobble"] = np.where(joint[..., None], shade((66, 64, 60), big), shade((140, 134, 120), big * (.88 + .22 * stone)))
    asp = .9 + .12 * n(1, 6) + .18 * n(16, 7)
    out["asphalt"] = shade((56, 57, 66), asp) * np.where((n(32, 9) > .68)[..., None], .84, 1)
    slab = (np.mod(x, 16) < .6) | (np.mod(y, 16) < .6)
    out["alley"] = shade((138, 130, 114), (.8 + .24 * n(8, 10) + .14 * n(1, 11)) * np.where(slab, .68, 1) * np.where(n(16, 12) > .7, .84, 1))
    wav = np.sin((x + y) * 2 * np.pi / 16 + n(16, 13) * 7) * .5 + .5
    out["water"] = shade((52, 84, 88), .82 + .3 * n(16, 14) + .3 * (wav > .93))
    pl = np.floor(x / 8) + np.floor(y / 8); pj = (np.mod(x, 8) < .5) | (np.mod(y, 8) < .5)
    out["plaza"] = shade((166, 154, 134), np.where(np.mod(pl, 2) == 0, 1, .87) * (.86 + .2 * n(8, 15) + .1 * hash2(np.mod(np.floor(x / 8), 16), np.mod(np.floor(y / 8), 16), 16)) * np.where(pj, .68, 1))
    rows = np.mod(y, 8); dirt = shade((104, 74, 52), .75 + .4 * n(2, 17)) * np.where((rows < 2)[..., None], .7, 1)
    crop = (rows > 3) & (rows < 7) & (n(2, 18) > .36)
    out["field"] = np.where(crop[..., None], shade((92, 132, 54), .6 + .7 * n(1, 19)), dirt)
    T = N / 20; bu, bv = np.mod(x, T), np.mod(y, T)
    out["brick"] = shade((142, 72, 54), np.where((bu < .8) | (bv < .8), .55, 1) * (.78 + .24 * n(8, 20) + .2 * hash2(np.mod(np.floor(x / T), 20), np.mod(np.floor(y / T), 20), 21) * 1))
    out["curb"] = shade((156, 152, 140), (.82 + .2 * n(4, 22)) * np.where((np.mod(x, 16) < .7) | (np.mod(y, 16) < .7), .6, 1))
    fl = out["grass"].copy()
    for s, col in ((31, (226, 88, 92)), (32, (240, 200, 84)), (33, (232, 224, 214))): fl = np.where((n(2, s) > .9)[..., None], np.array(col) * (.8 + .3 * n(1, s))[..., None], fl)
    out["flower"] = fl
    order = ["grass", "cobble", "asphalt", "alley", "water", "plaza", "field", "brick", "curb", "flower"]
    ims = [np.clip(out[k].reshape(H, Q, W, Q, 3).mean((1, 3)), 0, 255) for k in order]
    return Image.fromarray((np.round(np.concatenate(ims) / 3) * 3).clip(0, 255).astype(np.uint8), "RGB")


# ---------- phố xá đa dạng: nhà to nhỏ cao thấp, hàng quán, cây xăng ----------
WALL_COLS = [(232, 216, 170), (168, 200, 190), (236, 232, 222), (222, 178, 164), (170, 190, 212), (188, 184, 176), (214, 150, 118), (226, 196, 108), (150, 178, 150), (204, 186, 206)]
TRIM_COLS = [(120, 78, 60), (70, 104, 108), (92, 96, 104), (150, 66, 56), (52, 84, 128), (108, 124, 84)]
# chữ, màu nền, màu chữ, loại hàng; None = nhà ở không bảng hiệu
SIGNS = [None, ("HỚT TÓC", (40, 82, 140), (250, 246, 236), "goods"), ("VÀNG BẠC", (176, 40, 40), (250, 214, 90), "cake"), None, ("NHA KHOA", (236, 240, 240), (30, 110, 160), "goods"), ("PHOTO", (240, 200, 50), (30, 50, 110), "goods"),
         ("KARAOKE", (120, 40, 120), (255, 220, 110), "drink"), None, ("MAY ĐỒ", (206, 110, 130), (255, 250, 240), "goods"), ("GIẶT ỦI", (60, 150, 190), (255, 255, 250), "goods"), ("KHÁCH SẠN", (34, 60, 110), (250, 214, 90), "cake"),
         ("KÍNH MẮT", (30, 110, 90), (250, 246, 230), "tech"), None, ("ĐIỆN THOẠI", (230, 120, 30), (255, 255, 250), "tech"), ("BIDA", (28, 92, 64), (250, 240, 200), "wood"), ("NAIL", (220, 90, 130), (255, 250, 246), "cake"), ("TRÁI CÂY", (70, 140, 60), (255, 240, 130), "food"), None]


def vsign_tex(text, w, h, bg, fg):
    """Bảng hiệu dọc: mỗi chữ cái một dòng."""
    W, H = int(w * 3), int(h * 2 * KZ); t = text.replace(" ", ""); step = H / (len(t) + .3); im = Image.new("L", (W, H), 0); d = ImageDraw.Draw(im); d.fontmode = "1"
    font = ImageFont.truetype(FONT, max(7, int(min(step * 1.05, W * 1.05))))
    for i, ch in enumerate(t):
        b = font.getbbox(ch); d.text(((W - b[2] - b[0]) / 2, step * (i + .65) - (b[1] + b[3]) / 2), ch, 255, font)
    a = np.array(im) > 100

    def f(q, n, c):
        x = np.clip(((q[:, 0] + w) * 1.5).astype(int), 0, W - 1); y = np.clip(((h - q[:, 2]) * KZ).astype(int), 0, H - 1)
        return np.where((a[y, x] & (n[:, 1] > .5))[:, None], np.array(fg, float), np.array(bg, float))
    return f


def ground_floor(c, X, Y, y0, F1, sign, trim, rng):
    if sign and X >= 48: return shopfront(c, X, Y, y0, F1, sign, trim, rng)
    if sign:
        c.add([box((X / 2, y0 + .3, 10.5), (X / 2 - 3, .5, 10.4), (238, 206, 144)), box((X / 2, Y + 1, F1), (X / 2 - .5, 1.6, 4.8), sign[1], tex=sign_tex(sign[0], X / 2 - .5, 4.8, sign[1], sign[2])), box((X / 2, Y + 2.4, 19.4), (X / 2 - 1, 5.4, .5), trim, rot(roll=-.38), tex=awning_tex())])
        cols = GOODS[sign[3]]; c.add([box((7 + i * 6.5, Y - 1.6, 3), (2.7, 2.2, 3), cols[i % 3], tex=stripes(2, .85, 1)) for i in range(3)]); return
    kind = rng.integers(3); g = [(124, 142, 146), (150, 112, 84), (92, 120, 128)][kind]
    c.add([box((X / 2, y0 + .4, 11.6), (X / 2 - 4, .6, 11.4), g, tex=stripes([2.5, 7, 3.2][kind], .7)), box((X / 2, y0 + .8, 23.2), (X / 2 - 3, 1, 1), trim), box((X / 2, Y - .5, .5), (X / 2 - 2, 2.6, .5), CONC)])
    if kind == 1: c.add([box((X / 2 + s * 6, y0 + 1.2, 10), (.4, .4, 1.4), (232, 204, 110)) for s in (-1, 1)])
    if kind == 2: c.add([box((X / 2, Y - 1, 21), (X / 2 - 3, 4, .5), trim, rot(roll=-.2), tex=stripes(3, .8))])
    pot(c, 4, Y - 1, 0, rng, GREEN, 2.8); pot(c, X - 5, Y - 1, 0, rng, [LIME, RED_F][rng.integers(2)], 2.6)


def nha(seed, w, f):
    """Nhà phố w x 5 ô, f tầng. Màu, kiểu mặt tiền, mái và bảng hiệu bốc theo seed."""
    rng = np.random.default_rng(seed * 7 + 3); F1, S = 25, 21; top = F1 + (f - 1) * S; c, X, Y = canvas_for(w, 5, top + 42); y0 = Y - 3
    wall, trim = WALL_COLS[seed % len(WALL_COLS)], TRIM_COLS[(seed * 5 + f) % len(TRIM_COLS)]; sign = SIGNS[(seed * 5) % len(SIGNS)]
    if f == 1:   # nhà cấp 4: mái tôn hoặc mái ngói
        c.add([box((X / 2, y0 / 2, 12), (X / 2 - .5, y0 / 2, 12), wall, tex=plaster(seed, .35))] + side_window(26, 13, X - .5) + side_window(54, 13, X - .5))
        if seed % 2: c.add([box((X / 2, Y / 2, 26), (X / 2 + 1, Y / 2 + 2, .7), (150, 162, 164) if seed % 4 == 1 else (92, 130, 152), rot(roll=-.07), tex=stripes(2.8, .76))])
        else: layers(c, X / 2, Y / 2 - 1, X / 2 + 1, Y / 2 + 1, 24, 13, X * .3, Y / 2 - 3, (176, 84, 58), tiles_tex(3, 2, .74), .8)
        if sign: c.add([box((X / 2, Y + 2.4, 21), (X / 2 - 3, .7, 4.4), sign[1], tex=sign_tex(sign[0], X / 2 - 3, 4.4, sign[1], sign[2])), box((X / 2, y0 + .4, 8.5), (X / 2 - 4, .5, 8.3), (238, 206, 144))] + [box((8 + i * 8, Y - 1, 3), (3, 2.2, 3), GOODS[sign[3]][i % 3]) for i in range(int(X / 11))])
        else: c.add(window(X * .26, 13, y0, 4, 5, bars=True) + [box((X * .66, y0 + .5, 9.5), (5, .6, 9.5), trim, tex=stripes(5, .8))]); pot(c, 4, Y - 1, 0, rng, GREEN, 3); pot(c, X - 4, Y - 1, 0, rng, RED_F, 2.8)
        return fin(c)
    c.add([box((X / 2, y0 / 2, top / 2), (X / 2, y0 / 2, top / 2), wall, tex=plaster(seed)), box((X / 2, Y / 2, F1), (X / 2 + .3, Y / 2 + .2, .9), trim)])
    ground_floor(c, X, Y, y0, F1, sign, trim, rng)
    n = max(1, round(X / 22)); style = seed % 4
    for fl in range(1, f):
        z = F1 + (fl - 1) * S
        if fl < f - 1 or f > 2: c.add([box((X / 2, y0 / 2 + .4, z + S), (X / 2 + .3, y0 / 2 + .4, .7), trim)])
        for y in (22, 54): c.add(side_window(y, z + 12, X))
        xs = [X * (i + .5) / n for i in range(n)]
        if style == 0:
            for x in xs: c.add(window(x, z + 12, y0, 4.2, 5.6, bars=bool(rng.integers(2)), shutter=trim if X / n > 17 else None))
        elif style == 1:   # ban công cây xanh
            for x in xs: c.add([box((x, y0 + .4, z + 10), (5, .5, 8.4), GLASS), box((x, y0 + .9, z + 10), (.4, .3, 8.4), (226, 218, 198))])
            c.add([box((X / 2, Y + 1, z + 1.4), (X / 2 - 1.5, 4, .7), CONC), box((X / 2, Y + 4.8, z + 7), (X / 2 - 1.5, .35, .4), trim)] + [rod((x, Y + 4.8, z + 2), (x, Y + 4.8, z + 7), .28, trim) for x in np.arange(3, X - 2, 2.7)])
            for x in rng.choice(np.arange(5, X - 4, 4.6), max(2, int(X / 14)), False): pot(c, x, Y + 2.6, z + 2.1, rng, [GREEN, LIME, RED_F][rng.integers(3)], 2.6)
        elif style == 2:   # mặt kính hiện đại
            c.add([box((X / 2, y0 + .5, z + 11), (X / 2 - 3, .6, 7.6), (86, 128, 148), tex=stripes(7, .66)), box((X / 2, y0 + 1.1, z + 3), (X / 2 - 2, 1, .7), (226, 226, 222))])
        else:              # gạch bông gió + cửa sổ
            c.add([box((X * .24, y0 + .5, z + 11), (X * .16, .6, 7.4), wall, tex=tiles_tex(3, 3, .45))] + window(X * .68, z + 11.5, y0, 5, 5.8) + ac(X * .68, z + 4, y0 - .5))
    if sign and f > 2:   # biển dọc bên mép nhà
        hh = min((top - F1) / 2 + 3, 24) if f > 2 else 9; c.add([box((X - 4.4, y0 + 2.6, F1 + 8 + hh), (4, 1.2, hh), sign[1], tex=vsign_tex(sign[0], 4, hh, sign[1], sign[2]))])
    c.add(parapet(X, Y - 3, top, wall, 2.2) + [box((X / 2, y0 / 2, top + .3), (X / 2 - 2, y0 / 2 - 2, .3), (150, 142, 132), tex=tiles_tex(6, 6, .88))])
    r = (seed // 2) % 5
    if r == 0: c.add(tank(X - 10, 20, top) + [box((X * .34, 24, top + 6), (X * .22, 11, 6), wall, tex=plaster(seed + 5)), box((X * .34, 24, top + 12.4), (X * .22 + 1, 12, .6), trim)])
    elif r == 1: c.add([rod((x, y, top), (x, y, top + 13), .6, (120, 116, 112)) for x in (3, X - 3) for y in (8, Y - 8)] + [box((X / 2, Y / 2 - 1, top + 14), (X / 2 + 1, Y / 2 - 1, .6), [(136, 158, 166), (172, 92, 76), (88, 132, 116)][seed % 3], rot(roll=-.05), tex=stripes(3, .8))])
    elif r == 2:
        for i in range(w * 3): pot(c, rng.uniform(5, X - 5), rng.uniform(46, Y - 8), top, rng, [GREEN, LIME, RED_F][rng.integers(3)], rng.uniform(2.6, 4))
        c.add(tank(10, 18, top))
    elif r == 3 and w > 2:   # bảng quảng cáo trên nóc
        ad = [("GIAO LẸ", (38, 66, 128), (246, 196, 48)), ("TRÀ LÀI", (40, 116, 76), (250, 246, 220)), ("SƠN ĐẸP", (204, 66, 48), (255, 250, 236)), ("MÌ CAY", (232, 150, 34), (120, 24, 20))][seed % 4]
        c.add([rod((x, Y - 8, top), (x, Y - 8, top + 10), .6, (96, 98, 104)) for x in (6, X - 6)] + [box((X / 2, Y - 7, top + 14), (X / 2 - 2, .8, 9), ad[1], tex=sign_tex(ad[0], X / 2 - 2, 9, ad[1], ad[2]))])
    else: c.add([rod((5, 30, top + 9), (X - 5, 30, top + 9), .25, (190, 190, 186)), rod((5, 30, top), (5, 30, top + 9), .4, (120, 116, 112)), rod((X - 5, 30, top), (X - 5, 30, top + 9), .4, (120, 116, 112))] + [box((8 + i * 5, 30, top + 6), (1.8, .3, 2.8), [(214, 96, 90), (236, 234, 224), (96, 140, 190), (236, 196, 90)][(i + seed) % 4]) for i in range(int((X - 12) / 5))] + tank(X - 9, 14, top))
    return fin(c)


def lantern(x, y, z, col=(214, 48, 40)): return [ell((x, y, z), (1.9, 1.9, 2.3), col, glow=True), rod((x, y, z + 2), (x, y, z + 4.4), .2, DARKM)]


def table_set(x, y, z=0, top=(200, 56, 46), seat=(52, 96, 168)):
    return [box((x, y, z + 6), (4, 4, .5), top), box((x, y, z + 3), (2.6, 2.6, 2.8), [v * .7 for v in top])] + [box((x + a, y + b, z + 3.6), (1.8, 1.8, .5), seat) for a, b in ((7, 0), (-7, 0), (0, 7), (0, -7))] + [box((x + a, y + b, z + 1.7), (1.4, 1.4, 1.7), [v * .7 for v in seat]) for a, b in ((7, 0), (-7, 0), (0, 7), (0, -7))] + [cyl((x - 1.4, y + 1, z + 7.6), .7, 1.2, (70, 150, 80)), cyl((x + 1.4, y - 1, z + 7), 1.5, .5, (238, 232, 214))]


def nha_hang(text="SEN VÀNG", wall=(236, 214, 170), roof=(170, 62, 46)):
    """Nhà hàng 6 x 5 ô: hai tầng, mái ngói xếp lớp, đèn lồng, cột gỗ."""
    c, X, Y = canvas_for(6, 5, 78); rng = np.random.default_rng(5); y0 = Y - 12; W = (118, 66, 44); T = tiles_tex(3, 2, .74)
    c.add([box((X / 2, Y / 2, 1), (X / 2, Y / 2, 1), CONC), box((X / 2, y0 / 2, 24), (X / 2 - 3, y0 / 2 - 1, 23), wall, tex=plaster(4, .1))])
    warm = (250, 212, 140)
    for i in range(5):
        x = 13 + i * 17.6; c.add([box((x, y0 - .4, 11), (6.6, .6, 9), W if i == 2 else warm, tex=stripes(3.4, .72)), box((x, y0 - .4, 36), (6.4, .6, 7), warm, tex=stripes(3.2, .6))])
    for y in (18, 40): c.add(side_window(y, 13, X - 3, 5, 6) + side_window(y, 36, X - 3, 5, 5.6))
    c.add([box((X / 2, y0 + 4.5, 24.6), (X / 2 + .5, 9, .8), roof, rot(roll=-.24), tex=T), box((X / 2, y0 + 2, 28.4), (X / 2 - 3, 2.4, .7), W)] + [rod((x, Y - 2.4, 0), (x, Y - 2.4, 21.6), 1.1, W) for x in np.arange(5, X, 21.5)])
    c.add([box((x, y0 + 4, 31.4), (.5, .5, 3), W) for x in np.arange(5, X - 3, 4.2)] + [box((X / 2, y0 + 4, 34.6), (X / 2 - 4, .6, .5), W)])
    layers(c, X / 2, y0 / 2 + 2, X / 2 + 2, y0 / 2 + 5, 47, 15, 26, y0 / 2 - 2, roof, T, .8); c.add([box((X / 2, y0 / 2 + 2, 62.4), (X / 2 - 24, 1.4, 1.2), (120, 44, 36))])
    c.add([box((X / 2, Y + .6, 27.4), (25, .8, 5.4), (120, 28, 26), tex=sign_tex(text, 25, 5.4, (120, 28, 26), (250, 212, 90)))])
    for x in (10, 26, 70, 86): c.add(lantern(x, Y - 1, 17.5))
    for x in (4, 34, 62, 92): pot(c, x, Y - 1, 1.6, rng, [GREEN, RED_F][x % 3 == 0], 3.2)
    return fin(c)


def quan_nhau(text="QUÁN NHẬU", sg=(190, 40, 36), roof=(84, 126, 150), sea=False):
    """Quán nhậu 6 x 5 ô: mái tôn trống bốn bên, bàn nhựa thấp, két bia, bếp phía sau."""
    c, X, Y = canvas_for(6, 5, 60); rng = np.random.default_rng(8); P = (104, 110, 118)
    c.add([box((X / 2, Y / 2, .6), (X / 2, Y / 2, .6), (150, 138, 124), tex=tiles_tex(7, 7, .86)), box((X / 2, 7, 13), (X / 2 - 2, 5, 12.5), (214, 204, 176), tex=plaster(3, .4)), box((22, 13, 5), (16, 3, 4.6), (178, 182, 184)), box((22, 13, 12), (15, 2.4, 2.2), (146, 184, 192))])
    c.add([rod((x, y, 0), (x, y, 28), .9, P) for x in (3, X / 2, X - 3) for y in (4, 42)])
    for x in (18, 42, 66, 84):
        for y in (30, 48, 67):
            if (x + y) % 5: c.add(table_set(x, y, 1, [(200, 56, 46), (60, 110, 176), (230, 226, 214)][int(x + y) % 3], (200, 56, 46) if (x + y) % 3 else (52, 96, 168)))
    c.add([box((X - 9, 16 + i * 5.4, 3 + (i % 2) * 5), (4, 2.4, 2.4), [(44, 122, 70), (206, 66, 48)][i % 2], tex=stripes(1.6, .7)) for i in range(4)])
    if sea: c.add([box((12 + i * 15, Y - 7, 5), (6.4, 4, 4.6), (110, 180, 200), tex=stripes(4, .85)) for i in range(3)] + [box((12 + i * 15, Y - 7, 9.8), (6.8, 4.4, .4), (220, 226, 226)) for i in range(3)])
    # mái chỉ che nửa sau, phía trước để hở cho thấy bàn ghế
    c.add([box((X / 2, 21, 30), (X / 2 + 1, 22, .7), roof, rot(roll=-.12), tex=stripes(3, .78)), box((X / 2, 43, 28.6), (30, .8, 5.6), sg, tex=sign_tex(text, 30, 5.6, sg, (255, 232, 120)))])
    pts = [(3 + k * (X - 6) / 13, Y - 2 + math.sin(k) * .4, 24 - 3 * abs(math.sin(k * .72))) for k in range(14)]
    c.add([rod((x, Y - 2, 0), (x, Y - 2, 25), .6, P) for x in (3, X - 3)] + [rod(a, b, .2, DARKM) for a, b in zip(pts, pts[1:])] + [ell((p[0], p[1], p[2] - 1.2), 1, [(255, 226, 130), (255, 130, 90), (140, 220, 160)][k % 3], glow=True) for k, p in enumerate(pts)])
    for x in (3, X - 4): pot(c, x, Y - 5, 1, rng, GREEN, 3.4)
    return fin(c)


def cf_vuon():
    """Cà phê sân vườn 5 x 5 ô: nhà kính nhỏ, dù che, cây xanh, hàng rào gỗ."""
    c, X, Y = canvas_for(5, 5, 66); rng = np.random.default_rng(12); W = (132, 90, 60)
    c.add([box((X / 2, Y / 2, .5), (X / 2, Y / 2, .5), (150, 158, 112), tex=plaster(2, .3)), box((X / 2, Y - 16, 1.1), (7, 16, .3), (190, 176, 150), tex=tiles_tex(5, 5, .84))])
    c.add([box((X / 2, 15, 12), (X / 2 - 6, 11, 11.5), (92, 128, 126), tex=stripes(6, .6)), box((X / 2, 15, 25), (X / 2 - 4, 13, .9), W, tex=stripes(3, .8)), box((X / 2, 27, 21), (19, .6, 4), (60, 42, 34), tex=sign_tex("CÀ PHÊ VƯỜN", 19, 4, (60, 42, 34), (250, 232, 190)))])
    for x, y, col in ((17, 44, (232, 226, 206)), (62, 46, (196, 92, 62)), (18, 66, (92, 140, 118)), (62, 68, (232, 200, 110))):
        c.add(table_set(x, y, 1, W, (226, 220, 206))); c.add([rod((x, y, 6), (x, y, 24), .5, W), cyl((x, y, 24), 11, 3.6, col, r1=.8, tex=stripes(4, .9))])
    for x, y in ((5, 34), (74, 34), (6, 56), (75, 57), (34, 38), (46, 40)): c.add([rod((x, y, 0), (x, y, 14), 1, W)]); c.leaves((x, y, 19), (7, 7, 6), 170, [GREEN, LIME][int(x) % 2], rng)
    c.add([box((x, Y - 1, 4), (.8, .5, 4), W) for x in np.arange(1, X, 3.2) if abs(x - X / 2) > 8] + [box((X / 2 + s * 24, Y - 1, 6.6), (15, .6, .5), W) for s in (-1, 1)])
    for x in (30, 50): c.add([rod((x, Y - 1, 0), (x, Y - 1, 13), .6, W), ell((x, Y - 1, 14), 1.6, (255, 226, 140), glow=True)])
    return fin(c)


def cf_kinh():
    """Cà phê kính 4 x 5 ô, ba tầng khung thép đen."""
    c, X, Y = canvas_for(4, 5, 92); rng = np.random.default_rng(15); K = (46, 46, 52); y0 = Y - 8

    def inside(q, n, col):
        u, v = face_uv(q, n); v = v + 60; out = np.tile(np.array((246, 206, 136.)), (len(q), 1)); fl = np.mod(v, 22)
        out[(fl < 7) & (np.mod(u, 9) < 5)] = (120, 78, 54); out[(np.mod(u, 10.6) < .9) | (fl < 1.4)] = K; out[fl > 19] = (206, 160, 100); return out
    c.add([box((X / 2, y0 / 2, 33), (X / 2 - 1, y0 / 2, 33), (240, 200, 130), tex=inside)] + [box((X / 2, y0 / 2 + 1, z), (X / 2, y0 / 2 + 2, .9), K) for z in (22, 44, 66)])
    c.add([box((X / 2, Y - 4, 23), (X / 2 - 1, 4, .7), K), box((X / 2, Y - .4, 28.4), (X / 2 - 1, .3, .4), K)] + [rod((x, Y - .4, 23), (x, Y - .4, 28.4), .3, K) for x in np.arange(2, X, 4)])
    c.add([box((X / 2, y0 + 1.6, 49), (22, .8, 5), K, tex=sign_tex("MÂY CAFÉ", 22, 5, K, (255, 240, 200)))]); c.add(table_set(14, Y - 6, 0, (120, 84, 60), K)); c.add(table_set(50, Y - 6, 0, (120, 84, 60), K))
    for x in (6, 20, 34, 48, 58): pot(c, x, Y - 2.6, 23.6, rng, [GREEN, LIME][x % 4 == 0], 3)
    for x, y in ((14, 20), (48, 22), (30, 46)): c.add([rod((x, y, 67), (x, y, 80), .5, K), cyl((x, y, 80), 9, 3, (236, 226, 200), r1=.6)])
    for x in (5, 58): pot(c, x, 62, 67, rng, GREEN, 4)
    return fin(c)


def cay_xang():
    """Cây xăng theo example/cayxang.png: 8 x 5 ô, mái phẳng viền cam xanh, bốn trụ bơm, dãy nhà thấp phía sau."""
    c, X, Y = canvas_for(8, 5, 62); BL, OR, W = (34, 70, 156), (238, 124, 36), (240, 240, 236)

    def band(q, n, col):   # dải cam uốn lượn trên nền trắng xanh
        u, v = face_uv(q, n); w = np.sin(u * .055 + 1) * 1.7; out = np.tile(np.array(W, float), (len(q), 1)); out[v < w - 1] = OR; out[v < w - 2.6] = BL
        return np.where((np.abs(n[:, 2]) > .5)[:, None], np.array((206, 208, 206.)), out)
    c.add([box((X / 2, Y / 2, .4), (X / 2, Y / 2, .4), (168, 166, 160), tex=tiles_tex(16, 16, .9))])
    c.add([box((X / 2, 8, 11), (X / 2 - 1, 7, 10.6), W, tex=plaster(3, .1)), box((X / 2, 9, 23), (X / 2, 9, 2.6), BL), box((X / 2, 9, 20), (X / 2 + .2, 9.2, .6), OR)] + [box((16 + i * 19, 15.4, 10), (6.4, .5, 6.6), (96, 136, 150), tex=stripes(4, .75)) for i in range(6)])
    for x in (30, 98):
        for y in (38, 62):
            c.add([box((x, y, 1.2), (13, 3.6, .8), (232, 190, 50), tex=stripes(5, .25)), box((x, y, 16), (2.4, 2.4, 15), W), box((x, y, 14), (2.5, 2.6, 8), BL)])
            for k in (-8, 8): c.add([box((x + k, y, 8), (3, 2.2, 6.4), W), box((x + k, y + 2.4, 11.6), (2.2, .2, 1.7), (52, 70, 80)), box((x + k, y + 2.4, 6), (2.4, .2, 1.6), OR), box((x + k, y, 14.8), (3.2, 2.4, .6), BL), rod((x + k + 3.2, y + 1, 11), (x + k + 4, y + 2.4, 4), .35, DARKM)])
    c.add([box((X / 2, 50, 35), (X / 2 - 4, 25, 4.6), W, tex=band), box((X / 2 - 8, 75.4, 35.6), (22, .5, 3.4), BL, tex=sign_tex("XĂNG DẦU", 22, 3.4, BL, (250, 250, 244)))])
    c.add([box((x, 50, 30.2), (7, 3, .2), (255, 250, 220), glow=True) for x in (30, 98)] + [rod((4, Y - 3, 0), (4, Y - 3, 26), .8, (150, 156, 162)), box((4, Y - 3, 26), (3.6, 1, 7), OR, tex=vsign_tex("XĂNG", 3.6, 7, OR, (255, 255, 250)))])
    return fin(c)


# ---------- vỉa hè về đêm ----------
def sitter(x, y, yaw, shirt, hair=(44, 34, 36), pants=(58, 62, 84)):
    from actors import head, SKIN
    o = [box((-.4, 0, 1.9), (1.7, 1.7, 1.9), (196, 52, 44)), ell((0, 0, 8.4), (1.9, 2.7, 3.8), shirt), ell((-.1, 0, 5), (2, 2.4, 1.5), pants)]
    for s in (1, -1):
        o += limb((0, s * 1.3, 5), (3.6, s * 1.6, 5.4), 1.1, pants) + limb((3.6, s * 1.6, 5.4), (3.9, s * 1.6, .9), .95, pants) + limb((0, s * 2.7, 10.6), (3.2, s * 2.4, 8.6), .85, shirt) + [ell((3.6, s * 2.3, 8.8), .9, SKIN)]
    o += head((.3, 0, 14.6), hair); R = rot(yaw=yaw)
    return [p.moved(R, np.array([x, y, 0.])) for p in o]


SHIRTS = [(214, 92, 74), (84, 132, 172), (232, 226, 210), (92, 150, 104), (226, 180, 80), (150, 104, 156), (60, 66, 84)]


def ca_phe_vh(k):   # cà phê vỉa hè: ghế thấp, ly cà phê, dù
    def f(c, rng):
        c.add([box((0, 0, 4.4), (3, 3, .4), (60, 110, 176)), box((0, 0, 2.2), (2.2, 2.2, 2), (44, 80, 130))] + [cyl((x, y, 6), .6, 1.2, (110, 66, 40)) for x, y in ((-1.2, .6), (1.2, -.8))])
        for i, a in enumerate([0, math.pi, math.pi * 1.5][:2 + k % 2]): c.add(sitter(-math.cos(a) * 8, -math.sin(a) * 8, a, SHIRTS[(k * 2 + i) % 7], [(44, 34, 36), (96, 66, 44)][i % 2]))
        if k == 2: c.add([rod((-3, -6, 0), (-3, -6, 27), .5, (190, 190, 186)), cyl((-3, -6, 27), 12, 4, (206, 70, 56), r1=.8, tex=stripes(5, .9))])
    return f


def ban_nhau(k):    # bàn nhậu vỉa hè: bốn người, lẩu, lon bia, bóng đèn treo
    def f(c, rng):
        c.add([box((0, 0, 5.4), (4.6, 4.6, .5), [(214, 220, 222), (200, 56, 46), (60, 110, 176)][k]), box((0, 0, 2.6), (3, 3, 2.4), (120, 124, 130)), cyl((0, 0, 6.9), 2, .9, (170, 174, 180)), ell((0, 0, 7.8), (1.6, 1.6, .5), (214, 96, 48))] + [cyl((3 * math.cos(a), 3 * math.sin(a), 7), .6, 1.1, [(48, 140, 80), (232, 190, 60)][i % 2]) for i, a in enumerate((.5, 2, 3.6, 5.2))])
        for i in range(4): a = i * math.pi / 2; c.add(sitter(-math.cos(a) * 9.6, -math.sin(a) * 9.6, a, SHIRTS[(k * 3 + i) % 7], [(44, 34, 36), (150, 146, 140)][(i + k) % 3 == 0]))
        c.add([rod((-12, -12, 0), (-12, -12, 30), .5, (120, 116, 112)), rod((-12, -12, 30), (-3, -3, 29), .4, (120, 116, 112)), ell((-3, -3, 27.6), 1.5, (255, 232, 150), glow=True), box((11, -11, 2.4), (3, 2.4, 2.4), (44, 122, 70), tex=stripes(1.6, .7))])
    return f


def xe_dem(k):      # xe đẩy bán đồ ăn đêm có đèn, người bán đứng sau
    def f(c, rng):
        from actors import person
        text, a = [("HỦ TIẾU", (180, 48, 40)), ("BÁNH TRÁNG", (214, 120, 34)), ("XIÊN QUE", (44, 110, 90)), ("BẮP XÀO", (206, 160, 30))][k]
        c.add([p.moved(rot(yaw=math.pi / 2), np.array([0., -9, 0])) for p in person(0, shirt=SHIRTS[k + 1], leaf=k % 2 == 0, hair=(44, 34, 36))])
        c.add([cyl((x, y, 2.6), 2.6, .5, (36, 36, 42), rot(roll=math.pi / 2)) for x in (-8, 8) for y in (-4.6, 4.6)] + [box((0, 0, 7.6), (12, 5.4, 4.4), (188, 192, 192)), box((0, 5.6, 7.6), (11, .3, 3.6), a, tex=sign_tex(text, 11, 3.6, a, (255, 244, 200)))])
        c.add([cyl((-6, 0, 13.4), 3.4, 2, (170, 174, 180)), ell((-6, 0, 15.4), (3, 3, .6), (226, 170, 90))] + [ell((1 + (i % 4) * 2.7, -2 + (i // 4) * 2.6, 12.8), (1.2, 1.1, .9), [(214, 150, 74), (150, 170, 70), (196, 70, 54)][i % 3]) for i in range(8)])
        c.add([rod((x, -4, 12), (x, -4, 29), .4, (190, 194, 194)) for x in (-11, 11)] + [box((0, 0, 29.6), (13.4, 8, .5), a, rot(roll=-.12), tex=awning_tex(step=3)), ell((3, 1, 26.6), 1.5, (255, 236, 160), glow=True)])
        for i in range(5): c.leaves((-6 + i * .7, 0, 18 + i * 2.6), (1.4, 1.4, 1), 5, [(226, 226, 222)] * 6, rng)
    return f


def flagpole(k):    # cờ ở bến Bạch Đằng (example/overview1.png)
    cols = [((208, 44, 38), (246, 208, 70)), ((44, 84, 168), (246, 208, 70)), ((214, 60, 56), (240, 240, 236)), ((52, 130, 84), (246, 208, 70)), ((240, 240, 236), (208, 44, 38))][k]

    def f(c, rng):
        def tx(q, n, col):
            r = np.hypot(q[:, 0], q[:, 2] * 1.1); return np.where((r < 2.6)[:, None], np.array(cols[1], float), np.array(cols[0], float))
        c.add([cyl((0, 0, 1), 2, 1, CONC), rod((0, 0, 0), (0, 0, 70), .7, (214, 216, 216), r1=.45), box((8.4, 0, 62), (8, .3, 5.4), cols[0], rot(pitch=.1), tex=tx)])
    return f


def tall_tree():    # cây dầu cổ thụ thân thẳng (example/overview3.png)
    def f(c, rng):
        c.add([rod((0, 0, 0), (0, 0, 74), 3.4, (150, 136, 116), r1=2, tex=bark)]); roots(c, 3.2, (150, 136, 116))
        for a, z in ((.4, 52), (2.4, 60), (4.4, 56)): c.add([rod((0, 0, z), (math.cos(a) * 11, math.sin(a) * 11, z + 14), 1.1, (150, 136, 116), r1=.6, tex=bark)])
        for x, y, z, r in ((0, 0, 84, 12), (10, 4, 74, 10), (-9, 6, 76, 10), (2, -10, 72, 9), (-4, 9, 66, 7)): c.leaves((x, y, z), (r, r, r * .7), int(r * 42), GREEN, rng, 3)
    return prop(100, 220, f, 9)


# ---------- quảng trường trước chợ Bến Thành ----------
def barrier(c, rng):   # dải phân cách đỏ trắng, dài 2 ô dọc theo trục y
    for k in range(5): c.add([rod((0, -14 + k * 7, 0), (0, -14 + k * 7, 8.4), .8, [(214, 52, 44), (240, 238, 230)][k % 2]), box((0, -14 + k * 7, .5), (1.8, 1.8, .5), (70, 70, 76))])
    c.add([rod((0, -16, z), (0, 16, z), .5, (206, 60, 50)) for z in (4, 7.6)])


def billboard(c, rng):   # bảng quảng cáo lớn của hãng Giao Lẹ
    N, YL = (32, 58, 118), (248, 200, 52)
    c.add([rod((x, 0, 0), (x, 0, 34), 1.2, (120, 124, 130)) for x in (-13, 13)] + [box((0, 0, 47), (30, 1.4, 15), N), box((0, 1.6, 52), (28, .3, 8), N, tex=sign_tex("GIAO LẸ", 28, 8, N, YL)), box((0, 1.6, 38.6), (28, .3, 4.4), YL, tex=sign_tex("TỚI LIỀN TAY", 28, 4.4, YL, N)), box((0, 0, 62.6), (31, 2, .7), (90, 94, 100))])


class Shift:   # vẽ lùi vào trong để chân đồ vật không bị cắt ở đáy hình
    def __init__(s, c, x, y): s.c, s.t = c, np.array([x, y, 0.])
    def add(s, prims): s.c.add([p.moved(np.eye(3), s.t) for p in prims])


def tarp(c, rng):   # sạp che bạt xanh ở góc chợ
    c = Shift(c, -6, -5)
    c.add([rod((x, y, 0), (x, y, 17 + (y < 0) * 4), .5, (150, 150, 150)) for x in (-17, 17) for y in (-8, 8)] + [box((0, 0, 19.6), (20, 11, .6), (34, 92, 190), rot(roll=-.22), tex=stripes(9, .86))])
    for k in range(6): c.add([box((-14 + k * 5.6, 4, 3), (2.5, 3.4, 3), [(168, 126, 80), (90, 120, 160), (196, 84, 64)][k % 3]), ell((-14 + k * 5.6, 4, 6.8), (2.2, 2.8, 1.2), [(226, 140, 50), (120, 170, 70), (214, 60, 60), (240, 208, 90)][k % 4])])
