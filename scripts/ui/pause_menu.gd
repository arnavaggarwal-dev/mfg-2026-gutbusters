extends Control

signal picked(what: StringName, by_toot: bool)

const WHAT: Array[StringName] = [&"resume", &"retry", &"title"]
const GREY := Color(0.545, 0.608, 0.706)
const YELLOW := Color(0.996, 0.906, 0.38)

var _pick := 0
@onready var _items: Array[Label] = [$Resume, $Retry, $Title]


func open() -> void:
	_pick = 0
	_show_pick()
	show()
	get_tree().paused = true


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var take := -1
	var by_toot := false
	var step := Juice.nav_step(event).y
	if event.is_action_pressed(&"pause"):
		take = 0
	elif step:
		_pick = posmod(_pick + step, WHAT.size())
		_show_pick()
	elif event.is_action_pressed(&"fart") and not event is InputEventJoypadMotion:
		take = _pick
		by_toot = true
	elif event.is_action_pressed(&"ui_accept"):
		take = _pick
	else:
		return
	get_viewport().set_input_as_handled()
	if take >= 0:
		hide()
		get_tree().paused = false
		picked.emit(WHAT[take], by_toot)


func _show_pick() -> void:
	for i in _items.size():
		_items[i].add_theme_color_override(&"font_color", YELLOW if i == _pick else GREY)
	var item := _items[_pick]
	$Cursor.position = Vector2(160.0 - item.text.length() * 3.0 - 9.0, item.position.y)
