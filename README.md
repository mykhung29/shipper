# Shipper Life

Mô phỏng đời shipper ở Sài Gòn thu nhỏ. Ý tưởng: `idea.md`, tiến độ: `ROADMAP.md`. Godot 4.8, GDScript.

**Chạy:** mở `project.godot` bằng Godot rồi bấm F5.

| Phím | Việc |
|---|---|
| WASD / mũi tên | Đi bộ: theo hướng màn hình. Chạy xe: W ga tới theo đầu xe, S thắng rồi lùi, A / D quẹo trái / phải |
| E | Lấy hàng, giao hàng, vào cửa hàng / nhà, nói chuyện |
| F | Lên / xuống xe |
| Y / N | Nhận / từ chối đơn vừa báo |
| Tab | Điện thoại: bật/tắt từng dịch vụ, đơn mới, đơn đang chạy, dẫn đường, thu nhập |
| B | Shop: mua xe, quần áo (cũng mở được ở tiệm xe, Thời Trang Mơ, chợ Bến Thành) |
| M, hoặc bấm bản đồ nhỏ góc phải | Mở / đóng bản đồ lớn. Bấm vào chỗ nào trên bản đồ lớn thì GPS dẫn tới đó, bấm lại để hủy |
| Lăn chuột | Phóng to / thu nhỏ |
| Esc | Menu, lưu game |

## Cấu trúc
- `scripts/game.gd`: tiền, cấp, sức lực, thời gian, xe, lưu/tải. **Chỉnh giá và tốc độ xe trong `VEHICLES`.**
- `scripts/orders.gd`: ba dịch vụ (chở khách, đồ ăn, giao hàng) và các bước của mỗi đơn, giải thích ở đầu file. **Chỉnh tiền công trong `TYPES`, món hàng trong `ITEMS`, thời gian quán làm món trong `COOK`.**
- `scripts/gps.gd`: tìm đường và đọc chỉ dẫn; `route_view.gd`: vệt xanh trên mặt đường.
- `scripts/shop_panel.gd`: cửa hàng. **Thêm quần áo, chỉnh giá trong `ITEMS` của `scripts/wardrobe.gd`**; `wear.gdshader` nhuộm màu và hoa văn.
- `scripts/clients.gd`: khách đứng chờ ngoài cửa, lên / xuống xe.
- `scripts/offer_card.gd`: thông báo đơn mới.
- `scripts/city_layout.gd`: quy hoạch thành phố theo `example/map.png`. **Đường sá trong `ROADS`, khối phố và quán trong `BLOCKS`.** Đổi xong nhớ tăng `SAVE_VERSION`.
- `scripts/traffic.gd`: xe cộ. **Chỉnh độ đông theo giờ trong `density()`.**
- `scripts/stalls.gd`: hàng quán vỉa hè theo giờ. Chỗ bày: `_build_night_life()` trong `city_layout.gd`.
- `scripts/crowd.gd`: người đi bộ có va chạm, hàng rong, khách du lịch chụp hình. Chỗ khách tụ tập: `_build_sights()` trong `city_layout.gd`; độ đông: `SPACING`.
- Chó mèo: tên và tiếng kêu trong `PETS`, số người dắt trong `PET_SPACING` (`scripts/crowd.gd`); hình trong `PETS` của `tools/actors.py`.
- `scripts/police.gd`: tổ CSGT đi tuần, đậu xe, xuống ngã tư điều tiết. Số tổ: `TEAMS`.
- `scripts/city_map.gd`: bản đồ nhỏ và bản đồ lớn.
- Kiểu nhà: `NHA` (có ở cả `city_layout.gd` và `gen_assets.py`), hình vẽ trong hàm `nha()` của `tools/city_art.py`.
- `scripts/road_body.gd`: khối va chạm của xe. Độ hiếm của siêu xe: `SUPERCAR_CHANCE`; các dòng ô tô: `CARS` (đều trong `traffic.gd`).
- `_build_bus_stops()` trong `city_layout.gd`: chỗ đặt trạm xe buýt. Hình xe: `tools/actors.py`.
- `scripts/signals.gd`: đèn xanh đèn đỏ. **Chỉnh số giây trong `GO`**; ngã ba, ngã tư nào cũng có đèn.
- `scripts/npcs.gd`: danh sách NPC, lời thoại, giờ có mặt.
- `scripts/iso.gd`: phép chiếu isometric. Luật chơi chạy trên bản đồ phẳng, chỉ phần hình đi qua đây.
- `scripts/world.gd` (**độ sáng ban đêm: `_update_daylight()`, `LAMP_REACH`**), `player.gd`, `vehicle_view.gd`, `person_view.gd`: hiển thị và di chuyển.
- `scripts/ground.gdshader`: mặt đường, vỉa hè, bóng nhà. `standing.gdshader`: làm mờ nhà che người chơi, chỉ khi bị che thật (`is_covered()` trong `world.gd`).
- `scripts/hud.gd`, `phone.gd`, `city_map.gd`, `title.gd`, `ui_kit.gd`: giao diện.

## Hình ảnh
Mọi hình đều render từ mô hình 3D nhỏ bằng `python tools/gen_assets.py` (cần Pillow, numpy; khoảng 20 giây).
Chỉ làm lại vài hình: `python tools/gen_assets.py market shop_pho`.
- `tools/actors.py`: người, xe. `tools/city_art.py`: nhà, cây, đồ vật, vật liệu mặt đất. `tools/iso.py`: bộ dựng hình.
- Bảng hiệu quán: `SHOPS` trong `tools/gen_assets.py`.
- Font: VT323 (giấy phép OFL, xem `assets/fonts/OFL.txt`).

## Kiểm tra tự động
`godot --headless --fixed-fps 60 --path . res://tests/smoke.tscn`

Các phần độc lập, chạy song song được bằng cách thêm `-- --part=logic`, `--part=world`, `--part=traffic`, `--part=crowd` hoặc `--part=police`.
