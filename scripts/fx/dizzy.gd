extends AnimatedSprite2D

var _base := Vector2.ZERO


func _ready() -> void:
	_base = position


func _process(_delta: float) -> void:
	if not visible:
		return
	position = _base
	global_rotation = 0.0
	global_scale = Vector2.ONE
	global_position = global_position.round()
