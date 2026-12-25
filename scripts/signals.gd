class_name Signals
## Đèn xanh đèn đỏ. Mỗi giao lộ trong CityLayout.signals chạy một chu kỳ chung, lệch pha nhau.
## Khuya (23h-5h) đèn chỉ nháy vàng, xe cứ chạy.

enum { GREEN, YELLOW, RED, BLINK }

const GO := 9.0  ## số giây xanh; chỉnh ở đây nếu thấy chờ lâu quá
const SLOW := 2.0
const CLEAR := 1.0  ## hai chiều cùng đỏ cho trống giao lộ
const HALF := GO + SLOW + CLEAR
const STOP_LINE := 70.0  ## khoảng cách từ tâm giao lộ tới vạch dừng

static var time := 0.0
static var _shift := {}  ## giao lộ -> số giây CSGT đã cho chuyển đèn sớm


static func _phase(node: Vector2i, dir: Vector2i) -> float:
	return fposmod(time + _shift.get(node, 0.0) + (node.x * 5 + node.y * 9) % int(HALF * 2) + (HALF if dir.x == 0 else 0.0), HALF * 2)


## Màu đèn cho xe đang chạy theo hướng dir tới giao lộ node.
static func state(node: Vector2i, dir: Vector2i) -> int:
	if not node in Game.layout.signals:
		return GREEN
	if Game.hour() >= 23 or Game.hour() < 5:
		return BLINK
	var t := _phase(node, dir)
	return GREEN if t < GO else (YELLOW if t < GO + SLOW else RED)


## CSGT cho đèn đang xanh chuyển sang vàng ngay (vẫn qua vàng và khoảng trống nên an toàn).
static func skip(node: Vector2i) -> void:
	var t := fmod(_phase(node, Vector2i.RIGHT), HALF)
	if t < GO - 1.0:
		_shift[node] = fmod(_shift.get(node, 0.0) + GO - t, HALF * 2)


## Số giây còn lại của màu hiện tại.
static func left(node: Vector2i, dir: Vector2i) -> int:
	var t := _phase(node, dir)
	return ceili((GO if t < GO else (GO + SLOW if t < GO + SLOW else HALF * 2)) - t)
