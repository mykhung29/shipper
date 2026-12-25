class_name Npcs
## Những người dân có tên, chỗ đứng quen và giờ giấc riêng. Thêm người mới: thêm một dòng vào LIST.
## at = vị trí trên bản đồ (ô 16px), hours = giờ có mặt.

const LIST: Array[Dictionary] = [
	{name = "Chú Ba xe ôm", look = "xeom", at = Vector2(189, 159.5), hours = [5, 21], prop = "",
		lines = ["Hồi đó chưa có app, chú đứng ngã tư này ngoắc khách không đó con.", "Bảy tám giờ sáng với năm sáu giờ chiều là đường đông nghẹt. Né được thì né.", "Đi hẻm nhớ coi chừng hẻm cụt nghen. Mở bản đồ ra dòm trước."]},
	{name = "Cô Sáu nước mía", look = "vendor_0", at = Vector2(188.6, 176.5), hours = [8, 20], prop = "cart_1", sells = ["Nước mía tắc", 10_000, 12],
		lines = ["Nắng vầy làm ly nước mía cho mát con ơi!", "Áo xanh vàng của hãng Giao Lẹ hả? Đứng xa cô cũng thấy!"]},
	{name = "Chị Tư bánh mì", look = "vendor_1", at = Vector2(185, 61), hours = [5, 14], prop = "cart_0", sells = ["Bánh mì thịt đầy đủ", 20_000, 25],
		lines = ["Bánh mì nóng giòn đây! Lấy ớt không em?", "Chị bán ở phố đi bộ này mười hai năm rồi đó."]},
	{name = "Anh Khoa chụp hình", look = "npc_1", at = Vector2(171, 60), hours = [15, 23], prop = "",
		lines = ["Nguyễn Huệ lên đèn là đẹp nhất. Bạn ghé buổi tối chưa?", "Mình đang đợi nắng chiều. Khoảng năm giờ rưỡi là màu trời đỉnh luôn."]},
	{name = "Bà Năm vé số", look = "vendor_0", at = Vector2(59, 37.5), hours = [6, 18], prop = "",
		lines = ["Chạy từ từ thôi con, tiền thì kiếm hoài, sức khỏe mới quý.", "Bưu điện với nhà thờ sát bên nhau, khách chụp hình đông lắm."]},
	{name = "Cô Út cà phê bệt", look = "npc_4", at = Vector2(47, 90), hours = [6, 22], prop = "stools", sells = ["Cà phê sữa đá", 15_000, 18],
		lines = ["Lấy tờ báo lót ngồi đi em, cà phê bệt là phải vậy!", "Mệt thì tắt app nghỉ chút. Đơn đâu có chạy mất."]},
	{name = "Bác Hai câu cá", look = "npc_3", at = Vector2(272.6, 60), hours = [4, 11], prop = "",
		lines = ["Suỵt… cá đang rỉa mồi.", "Sáng sớm ra bến Bạch Đằng gió mát rượi, khỏi cần máy lạnh."]},
	{name = "Bé Bi", look = "npc_2", at = Vector2(101, 200.5), hours = [15, 19], prop = "",
		lines = ["Anh chị shipper ơi, có đơn nào của nhà em hông?", "Em đố anh chị biết hẻm mình cụt đầu nào!"]},
]


static var wandering: Array[Dictionary] = []  ## hàng rong đang đi trên phố và CSGT đang gác (crowd.gd, police.gd tự thêm vào)


static func position_of(npc: Dictionary) -> Vector2:
	return npc.at * CityLayout.TILE


static func is_here(npc: Dictionary) -> bool:
	return Game.hour() >= npc.hours[0] and Game.hour() < npc.hours[1]


static func near(pos: Vector2, reach: float) -> Dictionary:
	var best := {}
	for npc: Dictionary in LIST + wandering:
		var d := position_of(npc).distance_to(pos)
		if is_here(npc) and d < reach:
			best = npc
			reach = d
	return best
