class_name RoadBody
extends RefCounted
## Khối va chạm của một chiếc xe: hình chữ nhật xoay theo hướng xe, trên bản đồ phẳng.

var pos: Vector2
var fwd := Vector2.RIGHT
var hl := 12.5  ## nửa chiều dài
var hw := 4.2  ## nửa chiều rộng
var speed := 0.0
var halted := false  ## đứng yên lâu (đậu, đón khách): xe sau nên lách qua thay vì chờ


func set_size(half: Vector2) -> void:
	hl = half.x
	hw = half.y


## Nếu khối này đứng ở p, quay hướng f thì có chạm khối o không. gap = khoảng hở tối thiểu.
func hits(p: Vector2, f: Vector2, o: RoadBody, gap := 0.0) -> bool:
	var d := o.pos - p
	var reach := hl + o.hl + hw + o.hw + gap
	if d.length_squared() > reach * reach:
		return false
	var c := absf(f.dot(o.fwd))
	var s := absf(f.cross(o.fwd))
	return absf(d.dot(f)) < hl + o.hl * c + o.hw * s + gap and absf(d.cross(f)) < hw + o.hl * s + o.hw * c + gap \
		and absf(d.dot(o.fwd)) < o.hl + hl * c + hw * s + gap and absf(d.cross(o.fwd)) < o.hw + hl * s + hw * c + gap


## Dời tới p, hướng f có bị o chặn không. Nếu lỡ đang chạm sẵn thì vẫn cho dời ra xa.
func blocked_by(p: Vector2, f: Vector2, o: RoadBody) -> bool:
	return hits(p, f, o) and not (hits(pos, fwd, o) and p.distance_squared_to(o.pos) > pos.distance_squared_to(o.pos))
