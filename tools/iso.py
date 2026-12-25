"""Bộ dựng hình nhỏ: khối 3D -> pixel art isometric 2:1 (nhìn từ góc +x +y, cao 30 độ).
Đơn vị: 16 = một ô bản đồ (khoảng 1,3 m). x' = (x-y)*1.5, y' = (x+y)*0.75 - z*1.837 (px)."""
import math
import numpy as np
from PIL import Image

S = 1.5 * math.sqrt(2)
KZ = S * math.cos(math.radians(30))
_q = math.sqrt(.5)
D = np.array([-math.cos(math.pi / 6) * _q, -math.cos(math.pi / 6) * _q, -.5])
R_ = np.array([_q, -_q, 0.])
U = np.array([-.5 * _q, -.5 * _q, math.cos(math.pi / 6)])
L = np.array([-.42, .72, 1.0]); L = L / np.linalg.norm(L)
SWAP = np.array([[0, 1, 0], [1, 0, 0], [0, 0, 1.]])
OUTLINE = np.array([22, 19, 28.])


def project(p):
    p = np.asarray(p, float)
    return (p[..., 0] - p[..., 1]) * 1.5, (p[..., 0] + p[..., 1]) * .75 - p[..., 2] * KZ


def rot(yaw=0., pitch=0., roll=0.):
    """yaw quanh z, pitch quanh y (dương = chúi mũi xuống), roll quanh x."""
    cy, sy, cp, sp, cr, sr = math.cos(yaw), math.sin(yaw), math.cos(pitch), math.sin(pitch), math.cos(roll), math.sin(roll)
    Z = np.array([[cy, -sy, 0], [sy, cy, 0], [0, 0, 1]]); Y = np.array([[cp, 0, sp], [0, 1, 0], [-sp, 0, cp]])
    X = np.array([[1, 0, 0], [0, cr, -sr], [0, sr, cr]])
    return Z @ Y @ X


def hash2(ix, iy, seed=0):
    n = (ix.astype(np.int64) * 374761393 + iy.astype(np.int64) * 668265263 + seed * 974711) & 0x7fffffff
    n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
    return ((n ^ (n >> 16)) & 0xffff) / 65535.


def noise(x, y, scale, seed=0, period=None):
    x, y = np.asarray(x) / scale, np.asarray(y) / scale
    x0, y0 = np.floor(x), np.floor(y); fx, fy = x - x0, y - y0
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    m = (lambda v: np.mod(v, round(period / scale))) if period else (lambda v: v)
    a, b, c, d = (hash2(m(x0 + i), m(y0 + j), seed) for i, j in ((0, 0), (1, 0), (0, 1), (1, 1)))
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


class Prim:
    def __init__(s, kind, c, size, color, R=None, tex=None, paint=False, glow=False):
        s.kind, s.c, s.size, s.color = kind, np.array(c, float), size, np.array(color[:3], float)
        s.R = np.eye(3) if R is None else R
        s.tex, s.paint, s.glow = tex, paint, glow

    def moved(s, M, t):
        p = Prim(s.kind, M @ s.c + t, s.size, s.color, M @ s.R, s.tex, s.paint, s.glow)
        return p

    def radius(s):
        if s.kind == "box": return float(np.linalg.norm(s.size))
        if s.kind == "ell": return float(max(s.size))
        return math.hypot(max(s.size[0], s.size[1]), s.size[2])

    def hit(s, o, d):
        """o: (N,3) gốc tia. Trả về t (inf nếu trượt), pháp tuyến cục bộ, điểm cục bộ."""
        ol, dl = (o - s.c) @ s.R, d @ s.R
        n = np.zeros_like(ol)
        if s.kind == "box":
            h = np.array(s.size, float)
            dd = np.where(np.abs(dl) < 1e-9, 1e-9, dl)
            t1, t2 = (-h - ol) / dd, (h - ol) / dd
            tn, tf = np.minimum(t1, t2), np.maximum(t1, t2)
            ax = tn.argmax(1); t0 = tn.max(1)
            t = np.where(t0 <= tf.min(1), t0, np.inf)
            n[np.arange(len(ol)), ax] = -np.sign(dd)[ax]
        elif s.kind == "ell":
            r = np.array(s.size, float)
            oo, dq = ol / r, dl / r
            a, b, c = dq @ dq, oo @ dq, (oo * oo).sum(1) - 1
            q = b * b - a * c
            t = np.where(q >= 0, (-b - np.sqrt(np.maximum(q, 0))) / a, np.inf)
            n = (ol + dl * np.where(np.isfinite(t), t, 0)[:, None]) / (r * r)
            n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
        else:  # "cyl": trục z cục bộ, bán kính dưới r0, trên r1, nửa cao h
            r0, r1, h = s.size
            A, B = (r0 + r1) / 2, (r1 - r0) / (2 * h)
            k = A + B * ol[:, 2]
            a = dl[0] ** 2 + dl[1] ** 2 - (B * dl[2]) ** 2
            b = ol[:, 0] * dl[0] + ol[:, 1] * dl[1] - k * B * dl[2]
            c = ol[:, 0] ** 2 + ol[:, 1] ** 2 - k * k
            q = b * b - a * c
            a = a if abs(a) > 1e-9 else 1e-9
            t = np.where(q >= 0, (-b - np.sign(a) * np.sqrt(np.maximum(q, 0))) / a, np.inf)
            z = ol[:, 2] + dl[2] * np.where(np.isfinite(t), t, 0)
            t = np.where(np.abs(z) <= h, t, np.inf)
            p = ol + dl * np.where(np.isfinite(t), t, 0)[:, None]
            n[:, :2] = p[:, :2] / (np.linalg.norm(p[:, :2], axis=1, keepdims=True) + 1e-9); n[:, 2] = -B
            if abs(dl[2]) > 1e-6:
                e = -math.copysign(1, dl[2]); rr = r1 if e > 0 else r0
                tc = (e * h - ol[:, 2]) / dl[2]
                pc = ol[:, :2] + dl[:2] * tc[:, None]
                ok = ((pc ** 2).sum(1) <= rr * rr) & (tc < t)
                t = np.where(ok, tc, t); n[ok] = (0, 0, e)
        return t, n, ol + dl * np.where(np.isfinite(t), t, 0)[:, None]


def box(c, h, color, R=None, **k): return Prim("box", c, h, color, R, **k)
def ell(c, r, color, R=None, **k): return Prim("ell", c, r if hasattr(r, "__len__") else (r, r, r), color, R, **k)
def cyl(c, r, h, color, R=None, r1=None, **k): return Prim("cyl", c, (r, r if r1 is None else r1, h), color, R, **k)


def rod(a, b, r, color, r1=None, **k):
    a, b = np.array(a, float), np.array(b, float); z = b - a; ln = np.linalg.norm(z); z /= ln
    x = np.cross([0, 1, 0] if abs(z[1]) < .9 else [1, 0, 0], z); x /= np.linalg.norm(x)
    return Prim("cyl", (a + b) / 2, (r, r if r1 is None else r1, ln / 2), color, np.stack([x, np.cross(z, x), z], 1), **k)


def limb(a, b, r, color, **k):
    return [rod(a, b, r, color, **k), ell(a, r, color, **k), ell(b, r, color, **k)]


class Canvas:
    def __init__(s, w, h, ox, oy):
        s.w, s.h, s.ox, s.oy = w, h, ox, oy
        s.depth = np.full((h, w), np.inf); s.col = np.zeros((h, w, 3)); s.nor = np.zeros((h, w, 3))
        s.id = np.zeros((h, w), int); s.paint = np.zeros((h, w), bool); s.lit = np.zeros((h, w), bool)
        s.prims = []
        s.swap = False   # True: đổi trục x <-> y, để mặt tiền quay sang phía +x

    def rays(s, xs, ys):
        return R_ * ((xs + .5 - s.ox) / S)[:, None] - U * ((ys + .5 - s.oy) / S)[:, None]

    def add(s, prims, M=None, t=(0, 0, 0)):
        for p in prims:
            if M is not None or any(t): p = p.moved(np.eye(3) if M is None else M, np.array(t, float))
            if s.swap: p = p.moved(SWAP, np.zeros(3))
            s.prims.append(p)
            cx, cy = project(p.c); r = p.radius() * S + 2
            x0, x1 = max(0, int(cx + s.ox - r)), min(s.w, int(cx + s.ox + r) + 1)
            y0, y1 = max(0, int(cy + s.oy - r)), min(s.h, int(cy + s.oy + r) + 1)
            if x0 >= x1 or y0 >= y1: continue
            yy, xx = np.mgrid[y0:y1, x0:x1]; yy, xx = yy.ravel(), xx.ravel()
            tt, n, q = p.hit(s.rays(xx, yy), D)
            m = tt < s.depth[yy, xx] - 1e-6
            if not m.any(): continue
            yy, xx, n, q = yy[m], xx[m], n[m], q[m]
            s.depth[yy, xx] = tt[m]
            s.col[yy, xx] = p.tex(q, n, p.color) if p.tex else p.color
            s.nor[yy, xx] = n @ p.R.T
            s.id[yy, xx] = len(s.prims); s.paint[yy, xx] = p.paint; s.lit[yy, xx] = p.glow

    def leaves(s, c, r, n, cols, rng, size=2):
        """Tán lá: rắc lá nhỏ lên mặt ellipsoid, sáng tối theo hướng nắng."""
        c, r = np.array(c, float), np.array(r, float)
        v = rng.normal(size=(n, 3)); v /= np.linalg.norm(v, axis=1, keepdims=True)
        p = c + v * r * rng.uniform(.72, 1.06, (n, 1))
        if s.swap: p, v = p @ SWAP, v @ SWAP
        sh = v @ L * .5 + .5 + rng.uniform(-.2, .2, n)
        k = np.clip(sh * len(cols), 0, len(cols) - 1).astype(int)
        sx, sy = project(p); dep = p @ D
        cols = np.array(cols, float); s.prims.append(None); pid = len(s.prims)
        for i in np.argsort(-dep):
            x, y = int(sx[i] + s.ox), int(sy[i] + s.oy)
            shape = [(0, 0), (1, 0), (0, 1)] if rng.random() < .5 else [(0, 0), (-1, 0), (0, 1), (1, 1)]
            if size > 2: shape = shape + [(1, 1), (2, 0), (-1, 1)]
            for j, (a, b) in enumerate(shape):
                X, Y = x + a, y + b
                if 0 <= X < s.w and 0 <= Y < s.h and dep[i] < s.depth[Y, X]:
                    s.depth[Y, X] = dep[i]; s.col[Y, X] = cols[k[i]] * (1 if j < 2 else .8)
                    s.lit[Y, X] = True; s.id[Y, X] = pid; s.paint[Y, X] = False

    def finish(s, outline=True, edge=.62, steps=0, shadows=True, amb=.56, sun=.62):
        """Trả về (ảnh màu, ảnh sơn). Ảnh sơn là phần xám sẽ được nhuộm màu trong game."""
        on = np.isfinite(s.depth)
        sh = np.maximum(0, s.nor @ L)
        if shadows:
            yy, xx = np.nonzero(on & ~s.lit & (sh > 0))
            if len(yy):
                pos = s.rays(xx, yy) + D * s.depth[yy, xx][:, None] + s.nor[yy, xx] * .15
                dark = np.zeros(len(yy), bool)
                for p in s.prims:
                    if p is None or p.radius() < .8: continue
                    v = p.c - pos; along = v @ L
                    near = (along > -p.radius()) & ((v * v).sum(1) - along ** 2 < p.radius() ** 2) & ~dark
                    if near.any():
                        t, _, _ = p.hit(pos[near], L)
                        dark[near] = (t > .05) & np.isfinite(t)
                sh[yy[dark], xx[dark]] *= .12
        light = amb + sun * sh
        if steps: light = np.round(light * steps) / steps
        light = np.where(s.lit, 1, light)
        cool = np.clip((.85 - light) * .35, 0, .2)[..., None] * np.array([-.25, -.05, .55])  # bóng ngả xanh
        out = s.col * light[..., None] * (1 + cool)
        # viền trong: chỗ gián đoạn độ sâu giữa hai khối
        d = np.where(on, s.depth, 1e4)
        e = np.zeros_like(on)
        for ax in (0, 1):
            for sg in (1, -1):
                e |= (d - np.roll(d, sg, ax) > 1.6) & (s.id != np.roll(s.id, sg, ax)) & on & ~s.lit
        out[e] *= edge
        out = np.round(np.clip(out, 0, 255) / 4) * 4
        a = on.astype(np.uint8) * 255
        if outline:
            g = np.zeros_like(on)
            for ax in (0, 1):
                for sg in (1, -1): g |= np.roll(on, sg, ax)
            g &= ~on; g[0] = g[-1] = False; g[:, 0] = g[:, -1] = False; out[g] = OUTLINE; a[g] = 255
        base = np.dstack([np.clip(out, 0, 255).astype(np.uint8), a])
        pt = np.dstack([base[..., :3], np.where(s.paint, 255, 0).astype(np.uint8)])
        return Image.fromarray(base, "RGBA"), Image.fromarray(pt, "RGBA")
