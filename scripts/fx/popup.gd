extends Node2D

@onready var _anim: AnimationPlayer = $Anim

var _life := -1.0
var _age := 0.0
var _big := false


func setup(text: String, color: Color, big := false, life := -1.0) -> void:
	_life = life
	_set_text(text)
	_set_big(big)
	($Pivot/Label as Label).add_theme_color_override(&"font_color", color)


func retally(text: String, big := false, color := Color(0, 0, 0, 0)) -> void:
	_set_text(text)
	_set_big(big)
	if color.a > 0.0:
		($Pivot/Label as Label).add_theme_color_override(&"font_color", color)
	_age = 0.0
	_anim.play(&"retally")
	_anim.seek(0.0, true)


func _labels() -> Array[Node]:
	var labels: Array[Node] = $Pivot/Outline.get_children()
	labels.append($Pivot/Label)
	return labels


func _set_text(text: String) -> void:
	for l: Label in _labels():
		l.text = text


func _set_big(big: bool) -> void:
	if big == _big:
		return
	_big = big
	var grow := 4.0 if big else -4.0
	for l: Label in _labels():
		l.add_theme_font_size_override(&"font_size", 16 if big else 8)
		l.offset_top -= grow
		l.offset_bottom += grow


func _process(_delta: float) -> void:
	var dt: float = Juice.real_delta
	_age += dt
	if _life > 0.0 and _age >= _life - 0.1 and _anim.current_animation != &"out":
		_anim.play(&"out")
	_anim.advance(dt)
