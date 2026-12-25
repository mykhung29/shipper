"""Người và xe (hướng tới trước = +x). Mỗi hàm trả về danh sách khối."""
import math
import numpy as np
from iso import *

SKIN, DARK, STEEL, TIRE = (232, 184, 146), (38, 37, 46), (176, 180, 190), (30, 30, 36)
NAVY, YEL = (38, 66, 128), (246, 196, 48)
PAINT = (232, 232, 232)


def head(c, hair, helmet=None, leaf=False, mask=False, long_hair=False, skin=SKIN):
    x, y, z = c
    out = [ell(c, (2.7, 2.6, 2.9), skin)]
    if helmet:
        out += [ell((x - .2, y, z + .9), (3.3, 3.1, 2.9), helmet), box((x + 2.7, y, z + 1.1), (1.1, 2.1, .3), [v * .7 for v in helmet]),
                box((x + .1, y, z + 3.7), (2.2, .5, .25), (240, 240, 236))]
    else:
        out += [ell((x - .7, y, z + .8), (2.8, 2.9, 2.7), hair)]
        if long_hair: out.append(ell((x - 1.9, y, z - 2), (1.4, 2.4, 3), hair))
    if leaf: out.append(cyl((x, y, z + 2.6), 5.6, 1.7, (226, 204, 146), r1=.3))
    if mask: out.append(ell((x + 1.1, y, z - 1.1), (1.9, 2.2, 1.4), DARK))
    out += [box((x + 2.35, y + 1.1, z + .1), (.4, .42, .55), DARK), box((x + 2.35, y - 1.1, z + .1), (.4, .42, .55), DARK)]
    return out


def person(step=0., hair=(44, 34, 36), shirt=(200, 90, 80), pants=(58, 62, 84), helmet=None, leaf=False, courier=False, mask=False, long_hair=False, skirt=None, skin=SKIN, shorts=False, arms=None, band=YEL):
    """step: -1..1, độ sải chân. arms = {1: tay trái, -1: tay phải} đặt bàn tay ở chỗ khác thay vì buông xuôi."""
    s = step * 2.6
    out = []
    for side, k in ((1, 1), (-1, -1)):
        foot = (s * k, side * 1.35, .9 + max(0, -s * k) * .25)
        knee = (s * k * .55 + .4, side * 1.35, 5)
        out += limb((0, side * 1.2, 9.2), knee, 1.25, skirt or pants) + limb(knee, foot, 1.05, skin if skirt or shorts else pants)
        out.append(box((foot[0] + .5, foot[1], .7), (1.6, .95, .7), (228, 226, 220) if courier else (62, 48, 46)))
        hand = (-s * k * .8 + .6, side * 3.4, 9.6)
        if arms and side in arms: hand = arms[side]
        out += limb((0, side * 2.7, 15), hand, .95, shirt) + [ell(hand, .95, skin)]
    out += [ell((0, 0, 12.6), (1.9, 2.75, 4.1), shirt), ell((0, 0, 9.6), (1.8, 2.3, 1.7), skirt or pants), cyl((.1, 0, 16.4), .9, .8, skin)]
    if skirt: out.append(cyl((0, 0, 7.4), 3.2, 2.2, skirt, r1=2.1))
    if courier:
        out += [box((1.75, 0, 12.8), (.25, 2.2, .45), band), box((-3.6, 0, 13), (2.2, 3.3, 3.8), YEL), box((-5.85, 0, 13), (.12, 2.2, 1.1), NAVY), box((-3.6, 3.35, 13), (1.4, .12, 1.1), NAVY)]
    return out + head((.3, 0, 19.3), hair, helmet, leaf, mask, long_hair, skin)


def rider(shirt, helmet, courier=False, seat=(-2.6, 10.2), grip=(5.6, 14.2), foot=(3, 3.8), hair=(44, 34, 36), pants=(50, 54, 72), band=YEL):
    sx, sz = seat; out = []
    for side in (1, -1):
        knee = (foot[0] + .8, side * 2.7, sz - .4)
        out += limb((sx, side * 1.4, sz + .6), knee, 1.35, pants) + limb(knee, (foot[0], side * 2.5, foot[1] + .6), 1.1, pants)
        out.append(box((foot[0] + .7, side * 2.5, foot[1]), (1.7, .95, .7), (228, 226, 220)))
        sh, el, hd = (sx + 1, side * 2.8, sz + 6.6), (sx + 4, side * 4, sz + 4), (grip[0], side * 3.7, grip[1])
        out += limb(sh, el, 1, shirt) + limb(el, hd, .9, shirt) + [ell(hd, .95, SKIN)]
    out += [ell((sx + .5, 0, sz + 4), (1.95, 2.8, 4.2), shirt, rot(pitch=.12))]
    if courier: out += [box((sx + 2.45, 0, sz + 4.6), (.2, 2.2, .45), band), box((sx - 1.45, 0, sz + 4.6), (.2, 2.2, .45), band)]
    return out + head((sx + 1.5, 0, sz + 11), hair, helmet, mask=True)


def cargo_box(x=-9.6, z=14.2):
    return [box((x, 0, z), (3.9, 4.1, 4), YEL), box((x, 4.15, z + .3), (2.7, .1, 1.3), NAVY), box((x, -4.15, z + .3), (2.7, .1, 1.3), NAVY),
            box((x - 3.95, 0, z + .3), (.1, 2.8, 1.3), NAVY), box((x, 0, z + 4), (4.1, 4.3, .35), (214, 164, 30)), box((x, 0, z - 4.1), (3.4, 2, .3), DARK)]


def wheel(x, r=3.5, w=.85, spokes=False):
    R = rot(roll=math.pi / 2)

    def tex(q, n, c):
        d = np.hypot(q[:, 0], q[:, 1]) / r; a = np.arctan2(q[:, 1], q[:, 0])
        out = np.tile(np.array(TIRE, float), (len(q), 1))
        out[d < .72] = STEEL
        gap = (d < .62) & (d > .26) & (np.abs(np.sin(a * (4 if spokes else 2.5))) > .5)
        out[gap] = (58, 58, 68)
        return out
    return [cyl((x, 0, r), r, w, TIRE, R, tex=tex)]


def bars(x, z, w=4.2):
    return [rod((x, -w, z), (x, w, z), .5, DARK), rod((x + .4, -w + .8, z), (x + .2, -w - .3, z + 3), .3, DARK), rod((x + .4, w - .8, z), (x + .2, w + .3, z + 3), .3, DARK),
            box((x + .2, -w - .3, z + 3.4), (.3, .9, .7), (120, 140, 156)), box((x + .2, w + .3, z + 3.4), (.3, .9, .7), (120, 140, 156))]


def plate(x, z):
    return [box((x, 0, z), (.25, 1.5, 1.1), (238, 238, 232)), box((x + .3, 0, z + 2.4), (.4, 1.5, .8), (214, 48, 44))]


def scooter(e=False):
    P = dict(paint=True); k = .92 if e else 1
    o = wheel(8.4, 3.1 * k) + wheel(-7.6, 3.1 * k)
    o += [ell((-6.4, 0, 7.4), (5.6, 2.5, 2.7), PAINT, rot(pitch=.12), **P), ell((-1.6, 0, 6), (2.6, 2.3, 2.6), PAINT, **P),
          box((2, 0, 3.7), (4, 2.3, .75), (96, 98, 108)), box((6.1, 0, 8.3), (.8, 3, 4.4), PAINT, rot(pitch=-.3), **P), ell((6.4, 0, 6.5), (1.9, 2.7, 3), PAINT, **P),
          ell((8.5, 0, 5.5), (3.1, 1.5, 1.5), PAINT, **P), rod((8.4, 0, 3.4), (4.6, 0, 12.6), .7, STEEL),
          ell((5.2, 0, 13), (1.9, 2.4, 1.7), PAINT, **P), ell((6.6, 0, 12.9), (.8, 1.3, 1), (255, 242, 190)),
          ell((-4.8, 0, 9.9), (5.3, 2.2, 1.15), DARK), box((-10.8, 0, 9.2), (1.2, 1.5, .4), DARK)]
    o += bars(4.6, 14) + plate(-12, 6)
    if not e: o += [rod((-3, 2.5, 3), (-11, 2.7, 4.2), .95, STEEL), box((-7, -2, 3.4), (3, .5, 1.3), (110, 112, 122))]
    else: o += [box((0, 0, 4.8), (2.4, 2, .5), (70, 200, 170)), box((6.9, 0, 9.6), (.3, 1.2, .5), (90, 220, 190))]
    return o


def cub():
    P = dict(paint=True)
    o = wheel(9, 3.7, .7, True) + wheel(-7.8, 3.7, .7, True)
    o += [ell((-5.4, 0, 7.8), (5.2, 1.9, 1.9), PAINT, rot(pitch=.1), **P), rod((-2, 0, 6.8), (5.4, 0, 6.2), 1.2, PAINT, **P), rod((5, 0, 6), (5.6, 0, 12.4), 1.1, PAINT, **P),
          box((6, 0, 7.6), (.5, 3.1, 3.6), (236, 232, 218), rot(pitch=-.22)), ell((9, 0, 6.4), (3.7, 1.1, 1.5), PAINT, **P), rod((9, 1.2, 3.7), (5.6, 1, 12), .45, STEEL), rod((9, -1.2, 3.7), (5.6, -1, 12), .45, STEEL),
          box((1, 0, 4.2), (2.4, 1.7, 1.7), (132, 134, 144)), rod((2, 2, 3), (-11.4, 2.3, 3.8), .7, STEEL), box((1.8, 0, 2.9), (.5, 3.4, .35), DARK),
          ell((-4.6, 0, 10), (5, 1.9, 1), (74, 44, 38)), ell((6.7, 0, 12.8), (1.2, 1.4, 1.4), (255, 242, 190)), ell((5.4, 0, 13), (1.3, 1.9, 1.5), PAINT, **P),
          rod((-8, -1.8, 9), (-12, -1.8, 9.4), .35, STEEL), rod((-8, 1.8, 9), (-12, 1.8, 9.4), .35, STEEL)]
    return o + bars(5, 14) + plate(-11.6, 6.6)


def bicycle():
    P = dict(paint=True)
    o = wheel(8, 4.1, .4, True) + wheel(-7.6, 4.1, .4, True)
    for a, b in (((-7.6, 0, 4.1), (0, 0, 4)), ((0, 0, 4), (5.6, 0, 10.4)), ((-2.2, 0, 10), (5.6, 0, 10.4)), ((0, 0, 4), (-2.6, 0, 11.4)), ((-7.6, 0, 4.1), (-2.2, 0, 10)), ((8, 0, 4.1), (5.2, 0, 13))):
        o.append(rod(a, b, .6, PAINT, **P))
    return o + [ell((-2.8, 0, 11.8), (2.2, 1.3, .8), DARK), rod((5.2, -3.6, 13.6), (5.2, 3.6, 13.6), .45, DARK), cyl((0, 0, 4), 1.4, .8, STEEL, rot(roll=math.pi / 2)),
                box((0, 1.9, 2.6), (1.1, .9, .3), DARK), box((-9, 0, 9), (3, 1.9, .3), STEEL), box((9.4, 0, 11.2), (1.8, 2.4, 1.7), (170, 128, 84)), ell((6.6, 0, 11.4), .7, (255, 242, 190))]


def car():
    P = dict(paint=True); GL = (78, 104, 124)

    def glass(q, n, c):
        out = np.tile(np.array(GL, float), (len(q), 1)); out[np.mod(q[:, 0] + q[:, 1] + q[:, 2], 9) < 2] = (130, 164, 184); return out
    o = []
    for x in (13, -13):
        for y in (8.2, -8.2): o += [p.moved(np.eye(3), np.array([0, y, 0.])) for p in wheel(x, 3.8, 1.3)]
    o += [box((0, 0, 7.4), (20.5, 9.2, 3), PAINT, **P), ell((0, 0, 9.6), (20.8, 9.2, 2.6), PAINT, **P), box((0, 0, 4), (20, 8.8, 1), DARK),
          box((-2.5, 0, 13.4), (10.6, 8, 3), GL, tex=glass), box((-2.5, 0, 16.7), (9.4, 7.6, .8), PAINT, **P)]
    for x in (8, -2, -13): o += [box((x, y, 13.4), (.8, .5, 3.2), PAINT, **P) for y in (7.9, -7.9)]
    for y in (6.6, -6.6): o += [box((20.4, y, 8.6), (.6, 1.8, 1), (255, 242, 190)), box((-20.4, y, 8.6), (.6, 1.8, 1), (214, 48, 44)), box((7, y * 1.5, 11.8), (1, .9, .8), DARK)]
    return o + [box((20.6, 0, 6.6), (.3, 4.6, 1.1), DARK), box((-20.7, 0, 6.8), (.3, 3, 1.2), (238, 238, 232)), box((20.9, 0, 5), (.2, 2.8, .9), (238, 238, 232))]


def glass_tex(col=(64, 80, 96), hi=(134, 162, 180)):
    def f(q, n, c):
        out = np.tile(np.array(col, float), (len(q), 1)); out[np.mod(q[:, 0] + q[:, 1] + q[:, 2] * 1.4, 11) < 1.8] = hi; return out
    return f


def wheels4(xf, xr, y, r, w=1.3, rim=STEEL):
    o = []
    for x in (xf, xr):
        for s in (1, -1):
            o += [cyl((x, s * y, r), r, w, TIRE, rot(roll=math.pi / 2)), cyl((x, s * (y + w * .62), r), r * .62, w * .5, rim, rot(roll=math.pi / 2)), cyl((x, s * (y + w * .8), r), r * .22, w * .5, DARK, rot(roll=math.pi / 2))]
    return o


def cabin(front, rear, w, z, h, slope_f, slope_r, narrow=1.6, roof=PAINT, paint=True, glass=(64, 80, 96), pillars=()):
    """Khoang kính vát: đáy từ rear tới front, thu lại dần lên mái."""
    o = []; n = 7
    for k in range(n):
        t = (k + .5) / n; f, r = front - slope_f * t, rear + slope_r * t
        o.append(box(((f + r) / 2, 0, z + h * t), ((f - r) / 2, w - narrow * t, h / n / 2 + .05), glass, tex=glass_tex(glass)))
    f, r = front - slope_f, rear + slope_r
    o.append(box(((f + r) / 2, 0, z + h + .5), ((f - r) / 2 + .3, w - narrow + .15, .55), roof, paint=paint))
    for x, dx in pillars:   # trụ cửa
        o += [rod((x, s * (w + .1), z), (x + dx, s * (w - narrow + .1), z + h), .55, roof, paint=paint) for s in (1, -1)]
    return o


def lights(xf, xr, y, zf, zr, w=2.2):
    o = []
    for s in (1, -1): o += [box((xf, s * y, zf), (.5, w, .8), (255, 246, 214)), box((xr, s * y, zr), (.5, w, .8), (206, 40, 38))]
    return o


def plates(xf, xr, z, col=(238, 238, 232)): return [box((xf, 0, z), (.25, 2.6, .9), col), box((xr, 0, z + 1.4), (.25, 2.6, .9), col)]


def sedan():   # example/oto3.png
    P = dict(paint=True)
    o = wheels4(13, -13, 8, 3.7)
    o += [box((0, 0, 6.6), (21, 9, 2.8), PAINT, **P), ell((1, 0, 9), (20.6, 8.9, 2), PAINT, **P), box((20.4, 0, 6.4), (1, 7.6, 2.2), PAINT, **P), box((0, 0, 3.6), (20, 8.8, .8), DARK), box((-17, 0, 9.4), (4, 8.2, .7), PAINT, **P)]
    o += cabin(9.5, -15.5, 8.2, 9.8, 5.6, 8.2, 6.2, pillars=((9.2, -7.6), (-2.4, 0), (-13.6, 5)))
    o += lights(21.2, -21, 6.3, 7.8, 8.2) + [box((21.5, 0, 8), (.3, 3.6, .7), (60, 62, 70)), box((21.5, 0, 5), (.3, 5, 1.1), (44, 44, 52)), box((21.6, 0, 8.4), (.3, 3.8, .2), (210, 214, 220))]
    return o + plates(21.9, -21.2, 5.4) + [box((7.6, s * 9.6, 10.6), (1, .9, .8), PAINT, **P) for s in (1, -1)]


def suv():     # example/oto2.png
    P = dict(paint=True)
    o = wheels4(12.6, -12.6, 8.4, 4.4, 1.5, (120, 124, 134))
    o += [box((0, 0, 8.4), (20.4, 9.4, 3.6), PAINT, **P), box((0, 0, 4.4), (20.6, 9.6, 1.1), (44, 44, 50)), ell((12, 0, 11.8), (8.6, 8.8, 1.5), PAINT, **P), box((20.4, 0, 8.6), (.7, 8, 2.8), PAINT, **P)]
    for x in (12.6, -12.6): o += [cyl((x, s * 8.8, 4.4), 5.4, .7, (44, 44, 50), rot(roll=math.pi / 2)) for s in (1, -1)]
    o += cabin(8.6, -19.4, 8.6, 12, 6.2, 7, 2.6, 1.3, pillars=((8.4, -6.4), (-1.6, 0), (-11, 0), (-18.6, 2.2)))
    o += [rod((0, s * 7, 19.6), (-15, s * 7, 19.6), .4, (190, 194, 200)) for s in (1, -1)]
    o += lights(21, -20.6, 6.8, 10.4, 11.6, 2) + [box((21.2, 0, 8.6), (.4, 5.4, 2), (34, 34, 40)), box((21.4, 0, 5), (.4, 6, .9), (30, 30, 36)), box((21.7, 0, 9), (.2, .9, .8), (214, 218, 224))]
    return o + plates(21.8, -20.8, 6.4) + [box((6.8, s * 10, 13), (1, 1, 1), DARK) for s in (1, -1)]


def taxi():    # example/oto4.png: xe điện màu ngọc, mảng xám bạc uốn dọc thân
    CY, SV = (34, 190, 196), (178, 186, 192)

    def side(q, n, c):
        wave = q[:, 2] < -.6 + 1.5 * np.sin(q[:, 0] * .16 + 2.2)
        return np.where((wave & (np.abs(n[:, 1]) > .5))[:, None], np.array(SV, float), np.array(c, float))
    o = wheels4(12.4, -12.4, 8, 4.2, 1.4, (52, 52, 58))
    o += [box((0, 0, 8), (19.4, 9, 3.4), CY, tex=side), box((0, 0, 4.2), (19.6, 9.2, 1), (40, 40, 46)), ell((11, 0, 11), (8.6, 8.4, 1.5), CY), box((19.4, 0, 8.2), (.8, 7.6, 2.4), CY)]
    o += cabin(9.6, -18.2, 8.3, 11.2, 5.6, 8.4, 4, 1.4, SV, False, pillars=((9.2, -7.8), (-2, 0), (-11.5, 0), (-17.4, 3.2)))
    o += lights(20, -19.6, 6.2, 9.4, 10.4, 1.8) + [box((20.2, 0, 10.2), (.3, 6.6, .3), (236, 244, 246)), box((20.3, 0, 7.6), (.3, 2.6, 1), YEL), box((-19.7, 0, 7.6), (.3, 2.6, 1), YEL)]
    return o + [box((-3, 0, 18.4), (1.4, 3, .9), YEL)] + [box((7, s * 9.6, 12), (1, .9, .9), DARK) for s in (1, -1)]


def supercar():  # example/oto1.png: thấp, dẹt, cánh gió sau
    P = dict(paint=True); K = (30, 30, 36); R = rot(pitch=.13)
    o = wheels4(14, -13.4, 8.6, 4, 1.7, (46, 46, 54))
    o += [box((-3, 0, 5.6), (18.6, 10, 2.2), PAINT, **P), box((13, 0, 6.6), (9.6, 9.4, 1.3), PAINT, R, **P), box((0, 0, 3.2), (21.6, 10.2, .7), K), box((21.6, 0, 3.4), (1.6, 9.6, .5), K)]
    for s in (1, -1):
        o += [ell((13.6, s * 7.4, 6.8), (6, 2.8, 2.2), PAINT, **P), ell((-13, s * 7.6, 7.6), (7.4, 3, 2.9), PAINT, **P), box((-4.6, s * 9.9, 6.8), (3, .5, 1.8), K, rot(pitch=-.5)), box((20.6, s * 6.6, 5.6), (.9, 1.9, .35), (248, 250, 252)), box((21.4, s * 6, 4.6), (.6, 2, .7), K), box((-21.4, s * 6.4, 7.6), (.4, 2.2, .5), (230, 46, 44)), rod((-18, s * 5, 8), (-19.6, s * 5, 12), .4, K), box((5, s * 9.4, 9.6), (1, 1, .5), K)]
    o += cabin(9.6, -15, 7.4, 7.6, 4, 9.6, 9, 2.4, K, False, (40, 46, 58), pillars=())
    return o + [box((-14.6, 0, 8.6), (5.4, 3.6, .8), K, rot(pitch=.1), tex=None), box((-19.8, 0, 12.4), (2.1, 9.8, .45), K), box((-21.2, 0, 5), (.5, 7.6, 1.6), K), box((-21.8, 0, 5.4), (.2, 2.4, .8), (238, 238, 232))]


def bus(green=True, C=None):   # example/xebus1-*.png (xanh lá, điện) và xebus2-*.png (xanh dương)
    C = C or ((142, 206, 60) if green else (48, 100, 190)); K = (28, 30, 38); W = (74, 96, 112); L = 38

    def side(q, n, c):
        x, z = q[:, 0], q[:, 2]; out = np.tile(np.array(C, float), (len(q), 1)); lat = np.abs(n[:, 1]) > .5; fr = n[:, 0] > .5; re = n[:, 0] < -.5
        if green:   # thân đen vát chéo, viền xanh da trời
            low = np.interp(x, [-38, -27, -18, 14, 25, 27, 38], [-3.4, -3.4, -10.6, -10.6, 1.6, 1.6, 1.6]); edge = np.abs(z - low) < .55
        else:
            low = np.full(len(x), -1.6); edge = np.zeros(len(x), bool)
        dark = lat & (z > low) & (z < 8.4); out[dark] = K
        win = dark & (z > -1) & (z < 7.2) & (np.mod(x + 38, 11) > 1.2) & (x < 33); out[win] = W
        out[win & (np.mod(x + z * 1.2, 23) < 2.6)] = (142, 172, 186)
        seat = win & (z < 2.4) & (np.mod(x + 38, 5.5) > 1.6) & (np.mod(x + 38, 5.5) < 4.2); out[seat] = (52, 58, 70)
        out[lat & edge & (z < 8)] = (92, 196, 236)
        door = (n[:, 1] > .5) & (z > -10) & (z < 7.4) & (((x > 27) & (x < 34)) | ((x > -7) & (x < 3))); out[door] = (46, 56, 66)
        out[door & ((np.abs(x + 2) < .5) | (np.abs(x - 30.5) < .5))] = (150, 160, 166)
        y = q[:, 1]
        out[fr & (z > -2.6) & (z < 8.4)] = K; out[fr & (z > -1.4) & (z < 5) & (np.abs(y) < 9.4)] = W
        out[fr & (z > 5.4) & (z < 7.8) & (np.abs(y) < 7.6) & (np.mod(y, 2.2) > .7)] = (110, 240, 150) if not green else (250, 180, 70)
        out[fr & (np.abs(z + 5) < .5) & (np.abs(y) < 5)] = (210, 216, 222)
        out[re & (z > 0) & (z < 7) & (np.abs(y) < 8.6)] = W
        return out
    o = wheels4(24, -24, 9.4, 4.8, 1.4) + [box((0, 0, 14.4), (L, 10.5, 11.2), C, tex=side), box((0, 0, 3), (L - 1, 10.2, .8), K)]
    o += [box((-1, 0, 26 + k * .5), (L - .6 - k * 1.1, 10.2 - k * .8, .3), C) for k in range(4)]
    o += [box((-10, 0, 28.6), (16, 6.6, 1.2), C if not green else [v * .92 for v in C]), box((-10, 0, 29.9), (14.6, 5.4, .2), [v * .7 for v in C])]
    for s in (1, -1):
        o += [box((38.4, s * 8, 8.6), (.5, 1.9, .9), (255, 246, 214)), box((-38.4, s * 8.8, 9), (.4, 1, 2), (214, 48, 44)), rod((37, s * 9.8, 23.4), (40.6, s * 11.4, 22), .4, K), box((40.8, s * 11.5, 19.6), (.7, .9, 2.2), K)]
    return o + [box((38.6, 0, 6.2), (.3, 3, .9), YEL), box((-38.5, 0, 7), (.3, 3, .9), YEL), box((38.6, -7.6, 15), (.3, 1.6, 1.6), (240, 240, 236)), box((38.8, -7.6, 15), (.2, .9, 1), (206, 44, 40))]


def vendor(k, step):
    """Người bán hàng rong đang đi: 0 quang gánh, 1 xe đẩy, 2 dắt xe đạp bong bóng, 3 vé số."""
    looks = [dict(shirt=(122, 82, 120), pants=(54, 48, 62), leaf=True), dict(shirt=(196, 150, 84), pants=(70, 62, 56), leaf=True), dict(shirt=(92, 132, 160), pants=(58, 58, 70), hair=(60, 50, 46)), dict(shirt=(104, 126, 78), pants=(66, 56, 52), leaf=True)]
    o = person(step, **looks[k])
    if k == 0:
        o.append(rod((-15, 2.9, 17), (15, 2.9, 17), .45, (166, 128, 80)))
        for s in (-1, 1):
            x = s * 14; o += [rod((x + a, 2.9 + b, 6), (x, 2.9, 17), .15, (120, 96, 66)) for a, b in ((3, 0), (-3, 0), (0, 3), (0, -3))] + [cyl((x, 2.9, 4.4), 3.6, 1.6, (186, 146, 92), r1=4.6)] + [ell((x + math.cos(a) * 2, 2.9 + math.sin(a) * 2, 6.6), 1.5, [(226, 140, 50), (150, 170, 70), (206, 70, 54), (240, 206, 96)][i % 4]) for i, a in enumerate((0, 1.6, 3.1, 4.7))]
    if k == 1:
        o += [box((16, 0, 8), (7, 5, 3.6), (188, 192, 192)), box((16, 5.1, 8), (6, .2, 2.6), (206, 60, 46)), box((16, -5.1, 8), (6, .2, 2.6), (206, 60, 46)), box((16, 0, 14), (6, 4, 2.4), (150, 186, 192)), box((16, 0, 25), (8.4, 6.6, .5), (232, 180, 60))] + [rod((x, y, 11), (x, y, 25), .35, (180, 184, 186)) for x in (10, 22) for y in (-4, 4)] + [rod((3, y, 10.5), (9, y, 10), .4, (150, 154, 160)) for y in (-3, 3)]
        for y in (-5, 5): o += [q.moved(np.eye(3), np.array([0, y, 0.])) for q in wheel(16, 3, .4)]
    if k == 2:
        o += [q.moved(np.eye(3), np.array([2, 6., 0])) for q in bicycle()]
        o += [ell((-6 + math.cos(i * 2.4) * 5, 6 + math.sin(i * 2.4) * 5, 20 + (i % 4) * 3.2), 2.9, [(226, 62, 58), (250, 206, 70), (70, 150, 214), (240, 130, 170), (110, 190, 100)][i % 5]) for i in range(11)] + [rod((-6, 6, 9), (-6, 6, 24), .2, (230, 230, 226))]
    if k == 3: o += [box((4.6, 0, 11), (.4, 3.4, 3), (236, 232, 214)), box((5.1, 0, 12), (.2, 2.8, .7), (206, 60, 50)), box((5.1, 0, 10), (.2, 2.8, .7), (60, 110, 176))]
    return o


# Khách du lịch và người ở các địa danh. Mỗi sheet 6 hàng: 4 bước đi, giơ máy chụp hình, tạo dáng.
PALE, TAN, BROWN_ = (244, 204, 176), (214, 160, 118), (132, 88, 62)
TOUR = {
    "tour_0": dict(hair=(222, 184, 104), shirt=(70, 148, 190), pants=(196, 178, 140), shorts=True, skin=PALE, hat=(226, 210, 168), bag=(196, 72, 52)),
    "tour_1": dict(hair=(206, 150, 84), shirt=(240, 224, 196), skirt=(226, 120, 96), long_hair=True, skin=PALE, hat=(236, 214, 160)),
    "tour_2": dict(hair=(212, 210, 206), shirt=(228, 92, 72), pants=(92, 100, 118), shorts=True, skin=PALE, bag=(62, 74, 92)),
    "tour_3": dict(hair=(40, 34, 38), shirt=(250, 238, 160), pants=(84, 112, 152), long_hair=True, hat=(250, 246, 236), bag=(236, 150, 170)),
    "tour_4": dict(hair=(176, 96, 52), shirt=(116, 176, 104), pants=(74, 70, 66), shorts=True, skin=PALE, leaf=True, bag=(70, 100, 70)),
    "tour_5": dict(hair=(30, 26, 28), shirt=(238, 238, 234), pants=(66, 82, 124), shorts=True, skin=BROWN_, bag=(230, 160, 50)),
    "tour_6": dict(hair=(36, 30, 34), shirt=(178, 60, 92), pants=(222, 216, 204), skin=TAN),
    "aodai_0": dict(hair=(36, 30, 34), shirt=(250, 248, 242), pants=(246, 244, 240), long_hair=True, gown=(250, 248, 242)),
    "aodai_1": dict(hair=(36, 30, 34), shirt=(206, 44, 56), pants=(250, 236, 200), long_hair=True, gown=(206, 44, 56), leaf=True),
    "bride": dict(hair=(54, 38, 34), shirt=(252, 248, 240), pants=(252, 248, 240), gown=(252, 246, 234), wedding=True),
    "groom": dict(hair=(34, 30, 34), shirt=(38, 38, 48), pants=(34, 34, 44), tie=True),
    "photog": dict(hair=(34, 30, 34), shirt=(66, 70, 78), pants=(120, 104, 80), hat=(40, 42, 50), bag=(30, 32, 38), pro=True),
    "guide": dict(hair=(36, 30, 34), shirt=(232, 120, 40), pants=(56, 62, 84), hat=(250, 246, 236), flag=True),
}


def tourist(k, row):
    o = dict(TOUR[k]); hat, bag, gown, wedding, tie, pro, flag = [o.pop(n, None) for n in ("hat", "bag", "gown", "wedding", "tie", "pro", "flag")]
    arms = {4: {1: (4.4, 1.5, 18.4), -1: (4.4, -1.5, 18.4)}, 5: {1: (.6, 5, 11.6), -1: (1, -5.4, 22.6)}}.get(row, {})
    if row == 5 and (gown or tie): arms = {1: (2.2, 2.2, 11), -1: (2.2, -2.2, 11)}
    if flag and row != 4: arms = {**arms, -1: (2, -4.4, 17)}
    p = person({1: 1, 3: -1}.get(row, 0), arms=arms, **o)
    if hat: p += [cyl((.2, 0, 21.2), 4.8, .4, hat), cyl((0, 0, 22.4), 2.9, 1.2, hat, r1=2.4)]
    if bag: p += [ell((-3.2, 0, 12.8), (2, 2.7, 3.6), bag), box((-4.9, 0, 11.6), (.4, 1.6, 1.3), [v * .75 for v in bag])]
    if gown and not wedding: p += [box((1.3, 0, 6.4), (.35, 1.9, 4.6), gown), box((-1.3, 0, 6), (.35, 1.9, 5), gown)]
    if wedding:
        p += [cyl((-.6, 0, 5), 6.4, 5, gown, r1=2), ell((-4.4, 0, 1.2), (5, 4, 1.2), gown), ell((-1.8, 0, 18), (1.6, 2.9, 4.6), (250, 250, 250))]
        if row != 4: p += [ell((3.2, 0, 11), (1.6, 1.8, 1.6), (240, 170, 184)), ell((3.8, .8, 11.6), .8, (252, 246, 240))]
    if tie: p += [box((1.8, 0, 13.6), (.3, .9, 2), (248, 246, 240)), box((2.1, 0, 14.4), (.25, .8, .4), (160, 30, 40))]
    if row == 4: p += [box((4.9, 0, 19.2), (1, 1.9, 1.3), (34, 34, 40)), cyl((6.6, 0, 19.2), 1, 1.6 if pro else .6, (54, 54, 62), rot(pitch=math.pi / 2))] if pro or k in ("tour_0", "tour_2") else [box((4.9, 0, 19.4), (.25, 1.7, 1.1), (34, 34, 42)), box((4.6, 0, 19.4), (.1, 1.5, .9), (150, 200, 230))]
    elif pro: p += [box((2.6, 0, 11.6), (.9, 1.7, 1.2), (34, 34, 40)), cyl((4, 0, 11.6), .9, .9, (54, 54, 62), rot(pitch=math.pi / 2))]
    if flag and row != 4: p += [rod((2, -4.4, 12), (2, -4.4, 30), .35, (210, 210, 206)), box((.2, -4.4, 28), (2, .2, 1.7), (250, 206, 60))]
    return p


def csgt(row):
    """Cảnh sát giao thông (example/csgt1.png): đồng phục vàng, nón vàng, găng trắng, gậy chỉ huy.
    Hàng 0-3 bước đi, 4 giơ tay ra hiệu dừng, 5 dang hai tay, 6 vẫy cho đi."""
    U, W = (232, 192, 134), (246, 246, 242)
    arms = {4: {-1: (.6, -4, 24)}, 5: {1: (0, 9, 16), -1: (0, -9, 16)}, 6: {-1: (6, -4.6, 16.6), 1: (0, 7.6, 15.6)}}.get(row, {})
    p = person({1: 1, 3: -1}.get(row, 0), shirt=U, pants=(222, 180, 122), helmet=(244, 190, 44), arms=arms)
    rh = arms.get(-1, (.6, -3.4, 9.6)); tip = {4: (1, -4, 30.4), 5: (0, -14.6, 16.6), 6: (11.4, -5.4, 20)}.get(row, (3.6, -3.6, 5))
    p += [ell(rh, 1.1, W), ell(arms.get(1, (.6, 3.4, 9.6)), 1.1, W), rod(rh, tip, .55, W), rod(tuple((a + b) / 2 for a, b in zip(rh, tip)), tuple(a + (b - a) * .72 for a, b in zip(rh, tip)), .62, (30, 30, 36))]
    p += [cyl((0, 0, 10), 2.4, .5, (60, 44, 36)), box((0, 0, 20.4), (3.1, 3.2, .35), (60, 50, 44)), box((0, 2.6, 15.6), (1, .9, .3), (190, 40, 36)), box((0, -2.6, 15.6), (1, .9, .3), (190, 40, 36)), rod((1.7, 2.2, 15), (1.7, -1.6, 10.6), .3, W)]
    return p


def csgt_bike(men=0):
    W, BL = (240, 242, 244), (44, 104, 200)
    o = wheel(10, 4, 1.1) + wheel(-8.4, 4, 1.2)
    o += [ell((2, 0, 10.6), (4.6, 2.7, 2.6), W), ell((6.8, 0, 11), (2.6, 2.9, 2.4), W), ell((10, 0, 8), (3.6, 1.4, 1.1), W), box((1, 0, 6), (3.6, 1.9, 2.4), (58, 58, 66)), rod((10, 1.4, 4), (6, 1.2, 13), .6, STEEL), rod((10, -1.4, 4), (6, -1.2, 13), .6, STEEL),
          box((8, 0, 15.6), (.35, 2.5, 2.8), (176, 206, 220), rot(pitch=-.4)), ell((9.2, 0, 11.4), (.9, 1.6, 1.1), (255, 246, 206)), ell((-4.4, 0, 10.4), (5.6, 2.1, 1.1), DARK), rod((-1, 2.6, 4), (-11, 2.9, 5.6), 1, STEEL),
          box((-13, 0, 12.4), (3.2, 3.8, 3), W), box((-13, 3.9, 12.4), (2.5, .15, 1), BL), box((-13, -3.9, 12.4), (2.5, .15, 1), BL), box((2, 2.75, 10.8), (2.2, .2, .8), BL), box((2, -2.75, 10.8), (2.2, .2, .8), BL),
          rod((-15.4, 2.6, 13), (-15.4, 2.6, 22), .4, DARK), ell((-15.4, 2.6, 23), (1.2, 1.2, 1.3), (80, 150, 255), glow=True), ell((8, 3, 9), 1, (80, 150, 255), glow=True), ell((8, -3, 9), 1, (80, 150, 255), glow=True)]
    o += bars(5.4, 14) + plate(-16.4, 9)
    U, Y_ = (232, 192, 134), (244, 190, 44)
    if men: o += rider(U, Y_, pants=(222, 180, 122), seat=(-1.6, 11.4), grip=(5.8, 14.6), foot=(1.6, 4.6)) + rider(U, Y_, pants=(222, 180, 122), seat=(-7.6, 12.2), grip=(-3, 15), foot=(-4, 5.4))
    return o


# Chó mèo: c màu lông, b màu bụng và chân, l dài thân, h chân cao, r độ mập, ear dựng / cụp, tail cuộn / thẳng / cụt, patch màu đốm.
PETS = {
    "dog_0": dict(c=(214, 158, 88), b=(240, 214, 164), tail="curl"),                                  # chó cỏ vàng
    "dog_1": dict(c=(226, 146, 66), b=(250, 244, 232), h=2.6, l=5.6, r=2.7, tail="stub"),              # corgi
    "dog_2": dict(c=(150, 92, 58), b=(172, 112, 74), curly=True, ear="flop", tail="stub"),             # poodle nâu
    "dog_3": dict(c=(58, 54, 62), b=(92, 84, 86), tail="curl"),                                        # chó mực
    "dog_4": dict(c=(108, 116, 130), b=(244, 244, 242), l=5.6, h=5, r=2.7, tail="curl"),               # husky
    "cat_0": dict(c=(236, 158, 78), b=(252, 232, 204), cat=True, stripe=(200, 112, 48)),               # mèo vàng
    "cat_1": dict(c=(148, 140, 130), b=(228, 222, 212), cat=True, stripe=(88, 82, 80)),                # mèo mướp
    "cat_2": dict(c=(248, 244, 236), b=(252, 250, 246), cat=True, patch=((228, 144, 66), (62, 56, 60))),  # tam thể
    "cat_3": dict(c=(56, 52, 62), b=(74, 70, 80), cat=True),                                           # mèo đen
}


def pet(name, row):
    """Hàng 0-3 là bước chân, hàng 4 ngồi."""
    o = dict(dict(l=5, h=4, r=2.3, ear="up", tail="straight", cat=False, curly=False, stripe=None, patch=None), **PETS[name])
    c, b, l, h, r, cat = o["c"], o["b"], o["l"], o["h"], o["r"], o["cat"]
    if cat: l, h, r = 4.6, 3.2, 1.9
    sit = row == 4; st = {1: 1, 3: -1}.get(row, 0) * 1.7; z = h + r * .8

    def coat(q, n, col):
        out = np.tile(np.array(c, float), (len(q), 1)); out[q[:, 2] < -r * .45] = b
        if o["stripe"]: out[(np.mod(q[:, 0], 2.4) < .9) & (q[:, 2] > -r * .3)] = o["stripe"]
        if o["patch"]: out[(q[:, 0] > 1) & (q[:, 1] > -.6) & (q[:, 2] > -.6)] = o["patch"][0]; out[(q[:, 0] < -1.4) & (q[:, 1] < .8)] = o["patch"][1]
        return out
    if sit:
        p = [ell((-l * .35, 0, r + .5), (r * 1.25, r * 1.15, r * 1.1), c, tex=coat), ell((l * .1, 0, z), (r * 1.1, r * .95, r * 1.7), c, rot(pitch=-.5), tex=coat)]
        for s in (1, -1): p += limb((l * .5, s * r * .5, z), (l * .62, s * r * .5, .7), .7, b) + [ell((-l * .1, s * r, .9), (1.7, .7, .8), b)]
        hx, hz = l * .55, z + r * 1.75
    else:
        p = [ell((0, 0, z), (l, r, r), c, tex=coat)]
        for s in (1, -1):
            for x, k in ((l * .6, s), (-l * .6, -s)): p += limb((x, s * r * .55, z - .3), (x + st * k, s * r * .55, .7), .72, b if h > 3 or cat else c)
        hx, hz = l + .5, z + r * .95
    hr = 1.95 if cat else 2.1
    p += [rod((hx - 1.6, 0, hz - 1.8), (hx, 0, hz), 1.25, c), ell((hx, 0, hz), (hr, hr, hr * .95), c), cyl((hx - 1, 0, hz - 1.4), 1.6, .3, (214, 48, 52), rot(pitch=-.6))]   # vòng cổ
    p += [ell((hx + hr * .8, 0, hz - .6), (.8 if cat else 1.4, .9, .75), b), ell((hx + hr * .8 + (.7 if cat else 1.25), 0, hz - .3), .42, (226, 130, 130) if cat else DARK)]
    for s in (1, -1):
        p.append(box((hx + hr * .85, s * .95, hz + .45), (.35, .38, .42), (120, 190, 90) if cat and name != "cat_2" else (24, 22, 28)))
        if cat or o["ear"] == "up": p.append(cyl((hx - .3, s * 1.2, hz + 2.1), .85, 1, c, r1=.15))
        else: p.append(ell((hx - .2, s * 2, hz - .3), (.9, .6, 1.6), [v * .8 for v in c]))
    if o["curly"]: p += [ell((hx, 0, hz + 1.6), 1.6, c), ell((l * .5, 0, z + .8), 2.2, c), ell((-l * .5, 0, z + .4), 2.3, c)] + [ell((x, s * r * .55, 1.5), 1.05, c) for x in ((l * .5,) if sit else (l * .6 + st, -l * .6 - st)) for s in (1, -1)]
    tx, tz = (-l * .9, 1.2) if sit else (-l * .9, z + .6)
    if cat: p += limb((tx, 0, tz), (tx - 2.2, .4, tz + (0 if sit else 2.6)), .6, c) + limb((tx - 2.2, .4, tz + (0 if sit else 2.6)), (tx - (1 if sit else 1.8), 2.6 if sit else .8, tz + (0 if sit else 5.4)), .55, c)
    elif o["tail"] == "curl": p += limb((tx, 0, tz), (tx - 1.4, 0, tz + 2.4), .8, c) + [ell((tx - .4, 0, tz + 3.4), 1.05, b)]
    elif o["tail"] == "stub": p.append(ell((tx - .4, 0, tz + .5), 1.15, c))
    return p


FOUR_WHEELS = {"car": car, "sedan": sedan, "suv": suv, "taxi": taxi, "supercar": supercar, "bus_green": bus, "bus_blue": lambda: bus(False), "bus_cyan": lambda: bus(False, (64, 184, 214))}
VEHICLES = {"bike": bicycle, "escooter": lambda: scooter(True), "scooter": scooter, "motorbike": cub, "car": car}
SEATS = {"bike": dict(seat=(-2.6, 11.6), grip=(5, 14.4), foot=(.6, 3)), "motorbike": dict(foot=(2, 3.8))}
