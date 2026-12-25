"""Sinh toàn bộ hình + âm thanh.  Chạy: python tools/gen_assets.py   (cần Pillow, numpy; khoảng nửa phút)
iso.py = bộ dựng 3D -> pixel, actors.py = người và xe, city_art.py = nhà, cây, mặt đất."""
import math, os, struct, sys, wave
from multiprocessing import Pool
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import numpy as np
from PIL import Image, ImageDraw
from actors import *
import city_art as A
from iso import rot, Canvas

ROOT = Path(__file__).resolve().parent.parent
SPR, SFX = ROOT / "assets/sprites", ROOT / "assets/sfx"
RIDERS = [((52, 128, 104), (232, 226, 212)), ((156, 60, 54), (52, 54, 64)), ((96, 108, 132), (176, 52, 46)), ((206, 178, 122), (72, 104, 86)), ((170, 96, 116), (206, 176, 186)), ((38, 156, 84), (40, 150, 82)), (NAVY, YEL)]   # hai người cuối: tài xế xe ôm áo xanh, đồng nghiệp Giao Lẹ
PEOPLE = {
    "player": dict(courier=True, shirt=NAVY, helmet=YEL, pants=(48, 52, 68)),
    "npc_0": dict(shirt=(186, 72, 64), pants=(58, 58, 74)), "npc_1": dict(shirt=(76, 116, 142), pants=(120, 98, 74), hair=(74, 50, 38)),
    "npc_2": dict(shirt=(232, 228, 216), pants=(44, 56, 96)), "npc_3": dict(shirt=(126, 118, 136), pants=(78, 70, 68), hair=(176, 172, 166)),
    "npc_4": dict(shirt=(208, 130, 146), skirt=(92, 74, 104), long_hair=True), "vendor_0": dict(shirt=(122, 82, 120), pants=(54, 48, 62), leaf=True),
    "vendor_1": dict(shirt=(104, 126, 78), pants=(66, 56, 52), leaf=True), "xeom": dict(shirt=(166, 142, 96), pants=(70, 70, 64), helmet=(176, 52, 46)),
}
# tên hình -> (chữ bảng hiệu, màu nền, màu chữ, loại hàng, màu nhà); trùng với cột thứ ba của SHOPS_* trong city_layout.gd
R_, G_, B_, Y_, W_, K_ = (168, 44, 40), (44, 104, 76), (36, 72, 132), (232, 184, 56), (238, 232, 216), (48, 42, 46)
SHOPS = {
    "com_tam": ("CƠM TẤM", R_, Y_, "food"), "ca_phe_vot": ("CÀ PHÊ", K_, Y_, "drink"), "hu_tieu": ("HỦ TIẾU", Y_, R_, "food"), "tra_sua": ("TRÀ SỮA", (196, 110, 128), W_, "drink"), "pho": ("PHỞ", G_, W_, "food"),
    "bun_thit": ("BÚN", R_, W_, "food"), "nuoc_mia": ("NƯỚC MÍA", G_, Y_, "drink"), "banh_mi": ("BÁNH MÌ", Y_, K_, "food"), "oc": ("ỐC ĐÊM", B_, Y_, "food"), "sinh_to": ("SINH TỐ", (206, 112, 48), W_, "drink"),
    "bun_bo": ("BÚN BÒ", R_, Y_, "food"), "goi_cuon": ("GỎI CUỐN", W_, G_, "food"), "che": ("CHÈ", (150, 60, 90), W_, "drink"), "com_ga": ("CƠM GÀ", Y_, R_, "food"), "rau_ma": ("RAU MÁ", G_, W_, "drink"),
    "sieu_thi": ("MINI MART", R_, W_, "goods"), "sach": ("NHÀ SÁCH", B_, W_, "goods"), "dien_may": ("ĐIỆN MÁY", K_, Y_, "tech"), "thoi_trang": ("ÁO DÀI", (150, 60, 90), W_, "goods"),
    "kho": ("CHUYỂN PHÁT", B_, Y_, "parcel"), "cao_oc": ("CÀ PHÊ", (92, 62, 48), W_, "drink"), "thuoc": ("NHÀ THUỐC", G_, W_, "goods"), "banh_kem": ("BÁNH KEM", (214, 140, 152), W_, "cake"),
    "noi_that": ("NỘI THẤT", (104, 70, 46), Y_, "wood"), "hoa": ("HOA TƯƠI", W_, (176, 54, 92), "flower"), "tra_dao": ("TRÀ ĐÀO", (206, 112, 48), W_, "drink"), "luu_niem": ("QUÀ TẶNG", B_, Y_, "goods"),
    "kem_dua": ("KEM DỪA", W_, G_, "cake"), "cc_cu": ("CÀ PHÊ", G_, Y_, "drink"), "tap_hoa": ("TẠP HÓA", B_, W_, "goods"), "tien_loi": ("24 GIỜ", (206, 90, 40), W_, "goods"), "goc_pho": ("TIỆN LỢI", G_, W_, "goods"),
    "garage": ("SỬA XE", K_, Y_, "garage"), "lau_de": ("LẨU DÊ", R_, Y_, "food"), "cf_xua": ("CÀ PHÊ XƯA", Y_, K_, "drink"),
}
WALLS = [((214, 196, 154), (92, 124, 108)), ((160, 184, 182), (72, 98, 124)), ((212, 168, 148), (140, 78, 66)), ((184, 190, 152), (92, 112, 70)), ((206, 200, 186), (118, 92, 72)), ((222, 184, 96), (96, 84, 112))]


LEAN = .3   # góc nghiêng của xe hai bánh khi ôm cua (radian)


# (bề ngang ô, số tầng) -> số mẫu; trùng với NHA trong city_layout.gd
NHA = {(2, 2): 4, (2, 3): 4, (2, 4): 3, (3, 1): 4, (3, 2): 6, (3, 3): 6, (3, 4): 3, (4, 1): 4, (4, 2): 5, (4, 3): 5, (4, 4): 3}


def actor_sheet(name, poses, size, paint=False, dirs=8):
    """Mỗi cột một hướng (người 8 hướng, xe 16), mỗi dáng một hàng; dáng có thể là (khối, góc nghiêng). Nếu paint: nửa dưới ảnh là lớp sơn."""
    n = len(poses); im = Image.new("RGBA", (size * dirs, size * n * (2 if paint else 1)))
    for j, pose in enumerate(poses):
        prims, roll = pose if isinstance(pose, tuple) else (pose, 0)
        for k in range(dirs):
            c = Canvas(size, size, size // 2, size - {64: 22, 80: 22, 112: 40, 200: 56}[size])
            c.add(prims, rot(k * 2 * math.pi / dirs) @ rot(roll=roll)); b, p = c.finish(steps=9)
            im.paste(b, (k * size, j * size))
            if paint: im.paste(p, (k * size, (n + j) * size))
    im.save(SPR / f"{name}.png")


def guest(v, i):
    """Khách đội nón vàng ngồi sau."""
    s = PEOPLE[f"npc_{i}"]; seat = {"bike": (-9, 11), "motorbike": (-8.6, 11.2)}.get(v, (-8.8, 11.2))
    return rider(s["shirt"], YEL, seat=seat, grip=(-3.4, 15.2), foot=(-5, 4.6), hair=s.get("hair", (44, 34, 36)), pants=s.get("skirt") or s["pants"])


# Đồ người chơi đang mặc: vẽ lại đúng dáng đó với ba màu đánh dấu, rồi ghi độ sáng của áo vào kênh đỏ, nón vào xanh lá, quần vào xanh dương.
# wear.gdshader đọc ảnh "<tên>_do" này để nhuộm màu tùy ý.
MARK = {"shirt": (232, 232, 232), "helmet": (232, 232, 231), "pants": (232, 231, 232)}


def wear_sheet(name, poses, size, dirs=8):
    im = np.zeros((size * len(poses), size * dirs, 4), np.uint8)
    for j, pose in enumerate(poses):
        prims, roll = pose if isinstance(pose, tuple) else (pose, 0)
        for k in range(dirs):
            c = Canvas(size, size, size // 2, size - 22)
            c.add(prims, rot(k * 2 * math.pi / dirs) @ rot(roll=roll)); lum = np.asarray(c.finish(steps=9)[0])[..., :3].max(2)
            cell = im[j * size:(j + 1) * size, k * size:(k + 1) * size]
            for ch, col in enumerate(MARK.values()):
                on = np.isfinite(c.depth) & (np.abs(c.col - col).max(2) < .1)
                if ch == 1: on |= np.isfinite(c.depth) & (np.abs(c.col - np.array(col) * .7).max(2) < .1)   # vành nón
                cell[on, ch] = np.maximum(lum[on], 1); cell[on, 3] = 255
    Image.fromarray(im, "RGBA").save(SPR / f"{name}_do.png")


def job(a):
    kind, name, args = a
    if kind == "person":
        k = PEOPLE[name]; actor_sheet(name, [person(s, **k) for s in (0, 1, 0, -1)], 64)
    elif kind == "wear":   # player đội nón bảo hiểm, player_la đội nón lá
        k = dict(PEOPLE["player"], shirt=MARK["shirt"], pants=MARK["pants"], band=MARK["shirt"], helmet=None if args else MARK["helmet"], leaf=args)
        wear_sheet(name, [person(s, **k) for s in (0, 1, 0, -1)], 64)
        if args: actor_sheet(name, [person(s, **dict(PEOPLE["player"], helmet=None, leaf=True)) for s in (0, 1, 0, -1)], 64)
    elif kind == "wear_ride":
        v, i = args; me = rider(MARK["shirt"], MARK["helmet"], True, pants=MARK["pants"], band=MARK["shirt"], **SEATS.get(v, {}))
        full = VEHICLES[v]() + me + (guest(v, i) if i >= 0 else cargo_box(z=13.6 if v == "bike" else 14.2))
        wear_sheet(name, ([[]] if i < 0 else []) + [full, (full, LEAN), (full, -LEAN)], 80, 16)
    elif kind == "vehicle":   # hàng 0: xe không; hàng 1: xe + shipper (có thùng)
        body = VEHICLES[name](); full = body + rider(NAVY, YEL, True, **SEATS.get(name, {})) + cargo_box(z=13.6 if name == "bike" else 14.2)
        actor_sheet(name, [body, full, (full, LEAN), (full, -LEAN)], 80, True, 16)   # hàng 2 nghiêng trái, hàng 3 nghiêng phải
    elif kind == "khach":   # shipper chở khách đội nón vàng ngồi sau (không có thùng)
        v, i = args; full = VEHICLES[v]() + rider(NAVY, YEL, True, **SEATS.get(v, {})) + guest(v, i)
        actor_sheet(name, [full, (full, LEAN), (full, -LEAN)], 80, True, 16)
    elif kind == "tour": actor_sheet(name, [tourist(name, r) for r in range(6)], 80)
    elif kind == "pet": actor_sheet(name, [pet(name, r) for r in range(5)], 64)
    elif kind == "csgt": actor_sheet(name, [csgt(r) for r in range(7)], 80)
    elif kind == "csgt_bike":
        full = csgt_bike(1); actor_sheet(name, [csgt_bike(), full, (full, LEAN), (full, -LEAN)], 80, True, 16)
    elif kind == "rong": actor_sheet(name, [vendor(args, s) for s in (0, 1, 0, -1)], 112)
    elif kind == "four":
        actor_sheet(name, [FOUR_WHEELS[name]()], 200 if name.startswith("bus") else 112, True, 16)
    elif kind == "traffic":
        v, i = args; sh, he = RIDERS[i]
        full = VEHICLES[v]() + rider(sh, he, i == 6, **SEATS.get(v, {})) + (cargo_box() if i == 6 else [])
        actor_sheet(name, [full, (full, LEAN), (full, -LEAN)], 80, True, 16)
    else: getattr(A, args[0])(*args[1:]).save(SPR / f"{name}.png")


def jobs():
    o = [("person", n, None) for n in PEOPLE] + [("vehicle", n, None) for n in VEHICLES if n != "car"] + [("four", n, None) for n in FOUR_WHEELS]
    o += [("traffic", f"{v}_{i}", (v, i)) for v in ("scooter", "motorbike", "escooter") for i in range(len(RIDERS))]
    o += [("khach", f"{v}_khach_{i}", (v, i)) for v in VEHICLES if v != "car" for i in range(5)]
    o += [("wear", "player", False), ("wear", "player_la", True)] + [("wear_ride", v if i < 0 else f"{v}_khach_{i}", (v, i)) for v in VEHICLES if v != "car" for i in range(-1, 5)]
    o += [("pet", n, None) for n in PETS]
    o += [("rong", f"rong_{k}", k) for k in range(4)] + [("tour", n, None) for n in TOUR] + [("csgt", "csgt", None), ("csgt_bike", "csgt_bike", None)]
    o += [("art", f"tube_{i}", ("tube", i + 1, w, t, i % 3)) for i, (w, t) in enumerate(WALLS)]
    o += [("art", f"shop_{n}", ("tube", 20 + i, WALLS[(i * 5 + 1) % 6][0], tuple(int(v * .8 + 20) for v in s[1]), i % 3, s)) for i, (n, s) in enumerate(SHOPS.items())]
    o.append(("art", "home", ("tube", 32, (226, 206, 164), (196, 112, 52), 2)))
    o += [("art", "apt_0", ("wide", "", 3, (200, 172, 138), (138, 84, 68), 3)), ("art", "apt_1", ("wide", "", 4, (176, 184, 166), (76, 104, 96), 3))]
    o += [("art", "tower_0", ("wide", "", 5, (178, 182, 184), (86, 122, 146), 6, True)), ("art", "tower_1", ("wide", "", 6, (200, 184, 158), (78, 116, 114), 6, True))]
    i = 0
    for (w, f), n in NHA.items():   # nhà phố: bề ngang, số tầng, số mẫu
        for k in range(n): o.append(("art", f"nha_{w}_{f}_{k}", ("nha", i, w, f))); i += 1
    o += [("art", "apt_2", ("wide", "", 11, (214, 186, 120), (150, 74, 58), 2)), ("art", "apt_3", ("wide", "", 12, (206, 176, 170), (92, 84, 110), 3)), ("art", "tower_2", ("wide", "", 13, (150, 156, 164), (70, 96, 130), 4, True)), ("art", "tower_3", ("wide", "", 14, (214, 206, 190), (110, 140, 150), 7, True))]
    for i, (w, r, t) in enumerate([((216, 198, 160), (168, 74, 54), (82, 110, 96)), ((180, 194, 190), (152, 70, 54), (122, 74, 62)), ((214, 180, 160), (130, 66, 56), (86, 96, 82)), ((206, 190, 124), (160, 82, 56), (112, 74, 54)), ((232, 226, 210), (92, 96, 108), (70, 92, 110)), ((168, 192, 170), (142, 60, 50), (236, 232, 220)), ((226, 186, 120), (74, 98, 92), (120, 60, 48)), ((196, 178, 190), (120, 74, 62), (92, 70, 90))]):
        o.append(("art", f"house_{i}", ("suburb", i + 1, w, r, t)))
    o.append(("art", "farm", ("suburb", 9, (142, 104, 74), (126, 112, 92), (84, 58, 44), True)))
    o += [("art", n, (n,)) for n in ("alley_wall", "palace", "opera", "bitexco")] + [("art", n, ("east", n)) for n in ("market", "cathedral", "city_hall")]
    o.append(("art", "post_office", ("buu_dien",)))
    o += [("art", "museum", ("post_office", "BẢO TÀNG", (206, 200, 184), (92, 98, 104))), ("art", "college", ("post_office", "CAO THẮNG", (222, 164, 84), (112, 66, 48))), ("art", "fence_x", ("fence", 0)), ("art", "fence_y", ("fence", 1)), ("art", "shop_station", ("cay_xang",)), ("art", "shop_nha_hang", ("nha_hang",)), ("art", "shop_bep_que", ("nha_hang", "BẾP QUÊ", (206, 178, 138), (92, 84, 78))),
          ("art", "shop_quan_nhau", ("quan_nhau",)), ("art", "shop_lai_rai", ("quan_nhau", "LAI RAI", (36, 96, 74), (160, 78, 62))), ("art", "shop_hai_san", ("quan_nhau", "HẢI SẢN", (30, 84, 150), (120, 146, 150), True)),
          ("art", "shop_cf_vuon", ("cf_vuon",)), ("art", "shop_cf_kinh", ("cf_kinh",)), ("art", "tree_5", ("tall_tree",)), ("art", "gate", ("gate",)),
          ("art", "shelter", ("shelter",)), ("art", "shelter_e", ("east", "shelter")), ("art", "shelter_b", ("shelter", True)), ("art", "shelter_be", ("east", "shelter", True))]
    o += [("art", f"tree_{i}", ("tree", i)) for i in range(5)] + [("art", "ground", ("ground",))]
    return o


def small_props():
    P = A.prop
    for k in range(3): P(90, 92, A.ca_phe_vh(k), k).save(SPR / f"ca_phe_{k}.png"); P(100, 100, A.ban_nhau(k), k).save(SPR / f"ban_nhau_{k}.png")
    for k in range(4): P(90, 100, A.xe_dem(k), k).save(SPR / f"xe_dem_{k}.png")
    for k in range(5): P(70, 160, A.flagpole(k), k).save(SPR / f"co_{k}.png")
    for n, (w, h, f) in {"lamp": (76, 132, A.lamp), "pole": (60, 156, A.pole), "cart_0": (72, 92, A.cart(0)), "cart_1": (72, 92, A.cart(1)), "stools": (72, 50, A.stools), "bench": (64, 54, A.bench),
                         "boat": (150, 100, A.boat), "bush": (72, 56, A.bush), "crates": (52, 50, A.crates), "planter": (64, 56, A.planter), "flags": (72, 104, A.flags), "statue": (60, 90, A.statue), "book_stall": (84, 90, A.book_stall), "fountain": (100, 80, A.fountain), "flowerbed": (76, 60, A.flowerbed), "red_flag": (52, 96, A.red_flag), "barrier": (72, 64, A.barrier), "billboard": (150, 170, A.billboard), "tarp": (120, 96, A.tarp)}.items(): P(w, h, f, 2).save(SPR / f"{n}.png")


def shades():
    """Bóng đổ dưới tán cây và dưới chân người, xe."""
    import numpy as np
    from iso import noise
    yy, xx = np.mgrid[0:64, 0:128]; r = np.hypot((xx - 63.5) / 60, (yy - 31.5) / 30)
    a = np.clip((1 - r) * 5 + (noise(xx, yy, 5, 1) - .5) * 5, 0, 1) * np.where(noise(xx, yy, 6, 2) > .7, .45, 1) * 105
    for n, arr in (("shade_tree", a), ("shade_small", np.where(np.hypot((np.mgrid[0:18, 0:36][1] - 17.5) / 17, (np.mgrid[0:18, 0:36][0] - 8.5) / 8) < 1, 90, 0))):
        im = np.zeros(arr.shape + (4,), np.uint8); im[..., :3] = (14, 15, 28); im[..., 3] = arr; Image.fromarray(im, "RGBA").save(SPR / f"{n}.png")


def icons():
    """Biểu tượng loại tiệm 20x20, xếp ngang: food drink goods parcel special garage station home sight clothes bike."""
    im = Image.new("RGBA", (220, 20)); d = ImageDraw.Draw(im); W = (248, 244, 232)
    bg = [(214, 84, 44), (128, 84, 58), (62, 130, 82), (46, 92, 160), (136, 76, 150), (78, 82, 98), (206, 150, 30), (210, 110, 40), (150, 70, 56), (190, 74, 120), (38, 112, 196)]
    for i, c in enumerate(bg):
        x = i * 20; d.rounded_rectangle((x, 0, x + 19, 19), 3, (22, 20, 28)); d.rounded_rectangle((x + 1, 1, x + 18, 18), 2, c)
        if i == 0: d.pieslice((x + 4, 3, x + 15, 15), 0, 180, W); d.line((x + 6, 5, x + 8, 7), W); d.line((x + 11, 4, x + 11, 7), W)
        if i == 1: d.polygon([(x + 6, 7), (x + 13, 7), (x + 12, 15), (x + 7, 15)], W); d.line((x + 10, 6, x + 12, 3), W)
        if i == 2: d.rectangle((x + 5, 8, x + 14, 15), W); d.arc((x + 7, 4, x + 12, 11), 180, 360, W)
        if i == 3: d.rectangle((x + 4, 6, x + 15, 15), W); d.line((x + 9, 6, x + 9, 15), c, 2)
        if i == 4: d.polygon([(x + 9, 3), (x + 12, 8), (x + 16, 9), (x + 13, 12), (x + 14, 16), (x + 9, 14), (x + 5, 16), (x + 6, 12), (x + 3, 9), (x + 7, 8)], W)
        if i == 5: d.line((x + 6, 14, x + 12, 8), W, 3); d.ellipse((x + 9, 4, x + 15, 10), W); d.rectangle((x + 13, 4, x + 15, 6), c)
        if i == 6: d.polygon([(x + 11, 3), (x + 5, 11), (x + 9, 11), (x + 8, 16), (x + 15, 8), (x + 11, 8)], W)
        if i == 7: d.polygon([(x + 3, 10), (x + 9, 4), (x + 10, 4), (x + 16, 10)], W); d.rectangle((x + 5, 10, x + 14, 15), W); d.rectangle((x + 8, 12, x + 11, 15), c)
        if i == 8: d.rectangle((x + 7, 8, x + 12, 15), W); d.polygon([(x + 6, 8), (x + 9, 3), (x + 13, 8)], W)
        if i == 9: d.polygon([(x + 7, 4), (x + 12, 4), (x + 16, 7), (x + 14, 10), (x + 13, 9), (x + 13, 16), (x + 6, 16), (x + 6, 9), (x + 5, 10), (x + 3, 7)], W); d.line((x + 8, 4, x + 11, 4), c)
        if i == 10:
            for a in (3, 11): d.ellipse((x + a, 10, x + a + 5, 15), None, W)
            d.line((x + 5, 12, x + 11, 12), W); d.line((x + 11, 12, x + 13, 5), W); d.line((x + 11, 5, x + 14, 5), W); d.line((x + 13, 7, x + 14, 12), W); d.rectangle((x + 4, 8, x + 9, 9), W)
    im.save(SPR / "icons.png")


def sound(name, notes, vol=.28):
    rate, data = 22050, []
    for f, t in notes:
        n = int(rate * t)
        data += [math.copysign(1, math.sin(2 * math.pi * f * i / rate)) * .35 * (1 - i / n) + math.sin(2 * math.pi * f * i / rate) * .65 * (1 - i / n) for i in range(n)]
    with wave.open(str(SFX / f"{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate)
        w.writeframes(b"".join(struct.pack("<h", int(v * vol * 32767)) for v in data))


if __name__ == "__main__":
    only = sys.argv[1:]   # vd: python tools/gen_assets.py tube_ market
    todo = [j for j in jobs() if not only or any(j[1].startswith(o) for o in only)]
    with Pool(max(1, (os.cpu_count() or 4) // 2)) as p: p.map(job, todo, 1)
    small_props(); shades(); icons()
    for n, notes, v in (("notify", [(880, .08), (1175, .14)], .28), ("pickup", [(523, .07), (659, .12)], .28), ("coin", [(784, .07), (988, .07), (1319, .22)], .28), ("error", [(220, .1), (175, .16)], .28),
                        ("horn", [(440, .09), (0.01, .03), (440, .12)], .1), ("click", [(660, .04)], .15)): sound(n, notes, v)
    print("OK", len(todo))
