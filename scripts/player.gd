class_name Player
extends CharacterBody2D
## Di chuyển, lên/xuống xe, và tương tác ở cửa nhà.

signal open_building(b: CityLayout.Building)
signal talk(npc: Dictionary)

const MOUNT_RANGE := 26.0
const DOOR_RANGE := 26.0
const REVERSE := 50.0  ## tốc độ lùi

var facing := Vector2.RIGHT  ## hướng trên bản đồ phẳng
var traffic: Traffic
var crowd: Crowd
var view := Node2D.new()  ## phần nhìn thấy, World gắn vào lớp sắp xếp trước/sau
var _walk_time := 0.0
var _turn := 0.0  ## tay lái: -1 trái, 1 phải
var _shape := CircleShape2D.new()
var _person := PersonView.new("player")
var _vehicle := VehicleView.new()
var _headlight := PointLight2D.new()


func _ready() -> void:
	motion_mode = MOTION_MODE_FLOATING
	var col := CollisionShape2D.new()
	col.shape = _shape
	add_child(col)
	_headlight.texture = World.glow_texture()
	_headlight.color = Color(1, 0.9, 0.7)
	_headlight.energy = 0.7
	view.add_child(_person)
	view.add_child(_vehicle)
	view.add_child(_headlight)
	if Game.riding:
		facing = Vector2.from_angle(Game.vehicles[Game.riding].get("angle", 0.0))
	refresh()


func refresh() -> void:
	var riding := Game.riding
	_shape.radius = Game.VEHICLES[riding].radius if riding else 4.5
	_vehicle.visible = riding != ""
	_person.visible = riding == ""
	_person.wear(Game.outfit, Wardrobe.mine())
	if riding:
		var guest := Orders.passenger()
		_vehicle.show_vehicle(riding, true, Clients.look_of(guest) if guest else -1)
	_update_view()


func _physics_process(delta: float) -> void:
	if Game.modal:
		velocity = Vector2.ZERO
		return
	if Game.riding:
		_drive(delta)
	else:
		_walk(delta)
	velocity = crowd.collide(traffic.collide(velocity, delta), delta)
	var before := global_position
	move_and_slide()
	Game.player_pos = global_position
	_consume(global_position.distance_to(before), delta)
	_update_view()


## Đi bộ: phím theo hướng màn hình.
func _walk(delta: float) -> void:
	var input := Iso.from_screen(Input.get_vector("left", "right", "up", "down"))
	velocity = velocity.move_toward(input * Game.WALK_SPEED * (0.75 if Game.energy < 15.0 else 1.0), 900.0 * delta)
	if input:
		facing = input
	_walk_time = _walk_time + delta if input else 0.0


## Chạy xe: W ga tới theo đầu xe, S thắng rồi lùi, A / D bẻ lái trái / phải.
func _drive(delta: float) -> void:
	var info: Dictionary = Game.VEHICLES[Game.riding]
	var gas := Input.get_axis("down", "up")
	_turn = Input.get_axis("left", "right")
	var top := Game.top_speed(Game.riding)
	top *= 1.0 - 0.45 * traffic.crowding(global_position)  # chen giữa dòng xe thì chậm lại
	if Game.layout.is_offroad(global_position):
		top *= 0.65
	if Game.vehicles[Game.riding].fuel <= 0.0:
		top = minf(top, 45.0)  # hết xăng thì dắt bộ
	if Game.energy < 15.0:
		top *= 0.75
	if _turn:
		top = lerpf(top, minf(top, 130.0), absf(_turn))  # ôm cua thì tự nhả ga cho vừa góc đường
	var speed := velocity.dot(facing)
	if gas > 0.0:
		speed = move_toward(speed, top * gas, (info.accel if speed >= 0.0 and speed <= top else info.grip) * delta)
	elif gas < 0.0:
		speed = move_toward(speed, minf(REVERSE, top) * gas, (info.grip if speed > 0.0 else info.accel) * delta)
	else:
		speed = move_toward(speed, 0.0, info.grip * 0.5 * delta)

	var car := VehicleView.BIG.has(Game.riding)
	var swing := 0.0
	if _turn:
		# xe hai bánh đứng yên vẫn dắt quay đầu được; lùi thì bẻ lái ngược như xe thật
		var rate := (2.8 if car else 3.2) * minf(absf(speed) / 45.0, 1.0)
		swing = _turn * maxf(rate, 0.0 if car else 1.8) * (-1.0 if speed < -1.0 else 1.0) * delta
	elif speed > 20.0:
		swing = _straighten(delta)
	if swing and traffic.can_turn(facing.rotated(swing)):
		facing = facing.rotated(swing).normalized()
	velocity = facing * speed
	Game.vehicles[Game.riding].angle = facing.angle()


## Thả tay lái trên đường thì xe tự chỉnh cho song song với đường, khỏi phải canh từng chút.
func _straighten(delta: float) -> float:
	var axis := Game.layout.road_axis(Vector2i(global_position / CityLayout.TILE))
	if axis == 0:
		return 0.0
	var off := angle_difference(facing.angle(), snappedf(facing.angle(), PI / 2))
	if absf(off) > 0.5 or (axis != 3 and (absf(facing.x) > absf(facing.y)) != (axis == 1)):
		return 0.0
	return clampf(off, -1.6 * delta, 1.6 * delta)


func _consume(distance: float, delta: float) -> void:
	if distance < 0.01:
		return
	if not Game.riding:
		Game.energy = maxf(0.0, Game.energy - 0.04 * delta)
		return
	var info: Dictionary = Game.VEHICLES[Game.riding]
	var state: Dictionary = Game.vehicles[Game.riding]
	Game.energy = maxf(0.0, Game.energy - info.tiring * delta)
	var had: bool = state.fuel > 0
	state.fuel = maxf(0.0, state.fuel - info.drain * distance / CityLayout.TILE)
	if had and state.fuel <= 0:
		Game.toast.emit("Hết nhiên liệu! Dắt xe tới Trạm Xăng & Sạc nhé.", "bad")


func _update_view() -> void:
	view.position = Iso.snapped_at(global_position)
	var dir := Iso.dir8(facing)
	_person.pose(dir, int(_walk_time * 8) % 4)
	_vehicle.face(facing.angle(), int(signf(_turn)) if velocity.dot(facing) > 40.0 else 0)
	_headlight.position = Iso.at(facing * (34.0 if Game.riding else 0.0)) - Vector2(0, 10)
	_headlight.texture_scale = 1.2 if Game.riding else 0.7
	_headlight.enabled = Game.is_night()


func _unhandled_input(event: InputEvent) -> void:
	if Game.modal:
		return
	if event.is_action_pressed("mount"):
		toggle_mount()
	elif event.is_action_pressed("interact"):
		interact()


func toggle_mount() -> void:
	if Game.riding:
		if Orders.passenger():
			Game.toast.emit("Khách còn ngồi trên xe, trả khách xong rồi hãy xuống.", "bad")
			return
		var id := Game.riding
		Game.vehicles[id].pos = global_position
		Game.last_vehicle = id
		Game.riding = ""
	else:
		var id := nearby_vehicle()
		if id == "":
			return
		if Orders.load_used() > Game.VEHICLES[id].capacity:
			Game.toast.emit("Xe này không đủ chỗ cho hàng đang chở.", "bad")
			return
		global_position = Game.vehicles[id].pos
		Game.riding = id
		Game.last_vehicle = id
		facing = Vector2.from_angle(Game.vehicles[id].get("angle", 0.0))  # đầu xe quay đâu thì giữ nguyên đó
		_turn = 0.0
	velocity = Vector2.ZERO
	refresh()
	Game.vehicles_changed.emit()
	Game.changed.emit()


func interact() -> void:
	var b := nearby_building()
	var npc := Npcs.near(global_position, DOOR_RANGE)
	if b and Orders.at_building(b.id):
		Orders.step(b.id)
	elif npc:
		talk.emit(npc)
	elif b:
		open_building.emit(b)


func nearby_vehicle() -> String:
	var best := ""
	var best_d := MOUNT_RANGE
	for id: String in Game.vehicles:
		var d: float = Game.vehicles[id].pos.distance_to(global_position)
		if id != Game.riding and d < best_d:
			best = id
			best_d = d
	return best


func nearby_building() -> CityLayout.Building:
	var best: CityLayout.Building = null
	var best_d := DOOR_RANGE
	for b in Game.layout.buildings:
		var d := b.door.distance_to(global_position)
		if d < best_d:
			best = b
			best_d = d
	return best


## Dòng gợi ý phím bấm theo ngữ cảnh.
func hint() -> String:
	var parts: Array[String] = []
	var b := nearby_building()
	var npc := Npcs.near(global_position, DOOR_RANGE)
	var o := Orders.at_building(b.id) if b else {}
	if npc and o.is_empty():
		parts.append("[E] Nói chuyện với %s" % npc.name)
	elif b:
		if o:
			parts.append("[E] " + Orders.action(o))
		else:
			parts.append("[E] %s" % b.name)
	if Game.riding:
		if velocity.length() < 5:
			parts.append("[W] Ga   [S] Thắng, lùi   [A] [D] Quẹo     [F] Xuống xe")
	else:
		var v := nearby_vehicle()
		if v:
			parts.append("[F] Lên %s" % Game.VEHICLES[v].name)
	return "     ".join(parts)
