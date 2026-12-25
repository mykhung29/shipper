class_name Player
extends CharacterBody2D
## Di chuyển, lên/xuống xe, và tương tác ở cửa nhà.

signal open_building(b: CityLayout.Building)
signal talk(npc: Dictionary)

const MOUNT_RANGE := 26.0
const DOOR_RANGE := 26.0

var facing := Vector2.RIGHT  ## hướng trên bản đồ phẳng
var traffic: Traffic
var crowd: Crowd
var view := Node2D.new()  ## phần nhìn thấy, World gắn vào lớp sắp xếp trước/sau
var _walk_time := 0.0
var _heading := 0.0  ## góc xe đang hiện, quay dần theo facing để thấy xe ôm cua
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


## Phím theo hướng màn hình. Khi chạy xe trên đường, bấm MỘT phím là xe tự bám theo con đường;
## bấm hai phím (vd. W+D) thì đi đúng hướng chéo đó để băng qua đường hoặc tấp vào lề.
func _steer() -> Vector2:
	var keys := Input.get_vector("left", "right", "up", "down")
	if keys == Vector2.ZERO:
		return keys
	var dir := Iso.from_screen(keys)
	if not Game.riding or (absf(keys.x) > 0.3 and absf(keys.y) > 0.3):
		return dir
	var c := Vector2i(global_position / CityLayout.TILE)
	if not Game.layout.is_road(c):
		return dir
	var along_x := Vector2(signf(dir.x), 0)
	var along_y := Vector2(0, signf(dir.y))
	var axis := Game.layout.road_axis(c)
	if axis == 3:  # giao lộ: chọn hướng không phải quay đầu
		return along_x if facing.dot(along_x) >= facing.dot(along_y) else along_y
	return along_x if axis == 1 else along_y


func _physics_process(delta: float) -> void:
	if Game.modal:
		velocity = Vector2.ZERO
		return
	var input := _steer()
	var speed := Game.WALK_SPEED
	var accel := 900.0
	if Game.riding:
		speed = Game.top_speed(Game.riding)
		var info: Dictionary = Game.VEHICLES[Game.riding]
		accel = info.accel if input and input.dot(velocity) >= 0 else info.grip
		speed *= 1.0 - 0.45 * traffic.crowding(global_position)  # chen giữa dòng xe thì chậm lại
		if Game.layout.is_offroad(global_position):
			speed *= 0.65
		if Game.vehicles[Game.riding].fuel <= 0.0:
			speed = minf(speed, 45.0)  # hết xăng thì dắt bộ
	if Game.energy < 15.0:
		speed *= 0.75
	velocity = velocity.move_toward(input * speed, accel * delta)
	velocity = crowd.collide(traffic.collide(velocity, delta), delta)
	var before := global_position
	move_and_slide()
	Game.player_pos = global_position
	_consume(global_position.distance_to(before), delta)
	if input:
		facing = input
	_walk_time = _walk_time + delta if input else 0.0
	_update_view()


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
	var off := angle_difference(_heading, facing.angle())
	_heading = facing.angle() if absf(off) < 0.12 else _heading + signf(off) * 0.12
	_vehicle.face(_heading, int(signf(off)) if absf(off) > 0.2 and velocity.length() > 30 else 0)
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
			parts.append("[F] Xuống xe")
	else:
		var v := nearby_vehicle()
		if v:
			parts.append("[F] Lên %s" % Game.VEHICLES[v].name)
	return "     ".join(parts)
