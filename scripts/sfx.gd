extends Node
## Âm thanh ngắn. Autoload: Sfx

var _players: Dictionary = {}


func _ready() -> void:
	for n: String in ["notify", "pickup", "coin", "error", "click", "horn"]:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://assets/sfx/%s.wav" % n)
		add_child(p)
		_players[n] = p


func play(sound: String) -> void:
	_players[sound].play()
