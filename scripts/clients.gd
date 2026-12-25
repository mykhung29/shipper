class_name Clients
extends Node
## Khách của các đơn đang chạy: đứng chờ ngoài cửa để lên xe hoặc nhận đồ, xong việc thì cảm ơn rồi vào nhà.
## Họ là Walker trong Crowd nên có va chạm như mọi người đi bộ.

const LOOKS := 5  ## npc_0..npc_4, trùng với hình khách ngồi sau xe (<xe>_khach_<số>)

var _crowd: Crowd
var _here: Dictionary = {}  ## id đơn -> Walker
var _leaving: Array = []  ## [Walker, số giây còn đứng]


static func look_of(o: Dictionary) -> int:
	return o.who % LOOKS


func setup(crowd: Crowd) -> void:
	_crowd = crowd
	Orders.finished.connect(_bye)


func _process(delta: float) -> void:
	if Game.modal:
		return
	var wanted := {}
	for o in Orders.active:
		if o.stage == "meet" or (o.stage == "ready" and Orders.service_of(o) == "ride"):
			wanted[o.id] = true
			if not _here.has(o.id):
				_come(o)
	for id: int in _here.keys():
		if not wanted.has(id):
			_remove(_here[id])
			_here.erase(id)
		else:
			_face(_here[id])
	for l: Array in _leaving.duplicate():
		l[1] -= delta
		_face(l[0])
		l[0].view.modulate.a = clampf(l[1] * 2.0, 0.0, 1.0)
		if l[1] <= 0:
			_remove(l[0])
			_leaving.erase(l)


func _face(a: Crowd.Walker) -> void:
	a.face = Game.player_pos - a.pos
	_crowd.show_walker(a, 0.0)


func _come(o: Dictionary) -> void:
	var a := _stand(o)
	if a:
		_here[o.id] = a
		a.view.say(("Cho đi %s nha!" % Orders.place_name(Game.layout.buildings[o.dest])) if o.stage == "ready" else "Đồ của mình đây hả?", 5.0)


## Tìm chỗ trống quanh cửa để đứng; chật quá thì lần sau thử lại.
func _stand(o: Dictionary) -> Crowd.Walker:
	var door := Orders.stop_of(o).door
	for r: float in [13.0, 18.0, 23.0]:
		for i in 8:
			var p := door + Vector2.from_angle(i * PI / 4 + 0.3) * r
			if _crowd.solid_at(p) or Crowd._touches(_crowd.hull, p, Crowd.BODY + 2.0) or Game.layout.is_road(Vector2i(p / CityLayout.TILE)):
				continue
			if _crowd.walkers.any(func(k: Crowd.Walker) -> bool: return k.pos.distance_to(p) < k.r + Crowd.BODY + 1.0):
				continue
			var a := _crowd._new_walker("npc_%d" % look_of(o))
			a.scripted = true
			a.from = 0.0
			a.to = 25.0
			a.pos = p
			a.view.modulate.a = 0.0
			a.view.create_tween().tween_property(a.view, "modulate:a", 1.0, 0.4)
			return a
	return null


func _bye(o: Dictionary) -> void:
	var a: Crowd.Walker = _here.get(o.id)
	_here.erase(o.id)
	if a == null and not o.leave:  # khách vừa xuống xe
		a = _stand(o)
	if a:
		a.view.say(["Cảm ơn nghen!", "Cảm ơn bạn nha!", "Chạy cẩn thận nghen!"].pick_random(), 3.0)
		_leaving.append([a, 3.5])


func _remove(a: Crowd.Walker) -> void:
	a.on = false
	_crowd.walkers.erase(a)
	a.view.queue_free()
