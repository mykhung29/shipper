extends Node2D
## Khách đứng chờ ở trạm xe buýt; xe tới thì lên xe, lát sau có người khác ra chờ.

var stop: Dictionary
var _people: Array[PersonView] = []


func _ready() -> void:
	y_sort_enabled = true
	var toward := Iso.dir8(-Traffic._right(stop.dir))
	for k in randi_range(2, 4):
		var p := PersonView.new("npc_%d" % (randi() % 5))
		p.position = Iso.snapped_at(stop.at + Traffic._right(stop.dir) * 24.5 + Vector2(stop.dir) * (k * 19.0 - 30.0 + randf_range(-4, 4)))
		p.pose(toward)
		add_child(p)
		_people.append(p)


func _process(_delta: float) -> void:
	var since: float = Game.minutes - stop.boarded
	for k in _people.size():
		_people[k].visible = Game.hour() > 5 and Game.hour() < 22 and (since < 0 or since > 14 + k * 9 or since < 1.0 + k * 0.8)
