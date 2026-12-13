extends Node2D

const DIRS := 16

@export var step := 0:
	set(value):
		step = value
		_show()

var _row := 0


func aim(dir: Vector2, color: Color, big := false) -> void:
	_row = wrapi(roundi(dir.angle() / TAU * DIRS), 0, DIRS) + (DIRS if big else 0)
	($Rim as CanvasItem).modulate = color
	_show()


func _show() -> void:
	if not is_node_ready():
		return
	($Core as Sprite2D).frame = _row * 8 + step
	($Rim as Sprite2D).frame = _row * 8 + 4 + step


func _ready() -> void:
	_show()
