extends Node2D
## Hình một NPC đứng tại chỗ quen; tự ẩn khi hết giờ, quay mặt về phía người chơi khi lại gần.

var npc: Dictionary
var _view: PersonView


func _ready() -> void:
	y_sort_enabled = true
	position = Iso.snapped_at(Npcs.position_of(npc))
	if npc.prop:
		var p := Sprite2D.new()
		p.texture = load("res://assets/sprites/%s.png" % npc.prop)
		p.offset.y = 12 - p.texture.get_height() / 2.0
		p.position = Iso.at(Vector2(20, -4))
		add_child(p)
	_view = PersonView.new(npc.look)
	add_child(_view)
	Game.minute_passed.connect(_refresh)
	_refresh()


func _process(_delta: float) -> void:
	var to := Game.player_pos - Npcs.position_of(npc)
	_view.pose(Iso.dir8(to) if to.length() < 60 else 1)


func _refresh() -> void:
	visible = Npcs.is_here(npc)
