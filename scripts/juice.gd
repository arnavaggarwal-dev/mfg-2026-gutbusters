extends Node

signal shake_requested(amount: float)
signal flash_requested(color: Color, duration: float)
signal zoom_requested(amount: float)
signal kick_requested(dir: Vector2, amount: float)
signal impact_requested(duration: float, invert: bool)
signal device_changed(pad: bool)

const POPUP := preload("res://scenes/popup.tscn")
const POPUP_TOP := 18.0
const POPUP_REACH := 18.0
const POPUP_BIG_REACH := 22.0
const POPUP_CLEAR := 24.0
const POPUP_X := Vector2(30, 290)
var calm := 1.0

@export var hitstop_scale := 0.03
@export var slowmo_ramp := 0.35

@onready var _hitstop_timer: Timer = $HitstopTimer
@onready var _slowmo_timer: Timer = $SlowmoTimer
@onready var _bank: Node = $Bank

var real_delta := 0.0

var pad := false

var _slow := 1.0
var _ramp: Tween
var _ramp_time := 0.35
var _was := 1.0


var _kill_combo := false
var _nav := Vector2i.ZERO


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"fullscreen"):
		var full := DisplayServer.window_get_mode() >= DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		var kill := Input.is_joy_button_pressed(event.device, JOY_BUTTON_DPAD_LEFT) \
			and Input.get_joy_axis(event.device, JOY_AXIS_RIGHT_X) > 0.7
		if kill and not _kill_combo:
			var game: GDScript = load("res://scripts/game.gd")
			if game.DEBUG_KEYS:
				game.debug_die(get_tree())
		_kill_combo = kill
	var now := pad
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		now = true
	elif event is InputEventKey or event is InputEventMouseButton:
		now = false
	if now != pad:
		pad = now
		device_changed.emit(pad)


func nav_step(event: InputEvent) -> Vector2i:
	var step := Vector2i.ZERO
	if event is InputEventJoypadMotion:
		var axis: int = event.axis
		if axis > JOY_AXIS_LEFT_Y:
			return step
		var v: float = event.axis_value
		var was := _nav[axis]
		var now := was
		if absf(v) > 0.6:
			now = 1 if v > 0.0 else -1
		elif absf(v) < 0.3:
			now = 0
		_nav[axis] = now
		if now != was:
			step[axis] = now
		return step
	step.x = int(event.is_action_pressed(&"move_right") or event.is_action_pressed(&"ui_right")) \
		- int(event.is_action_pressed(&"move_left") or event.is_action_pressed(&"ui_left"))
	step.y = int(event.is_action_pressed(&"move_down") or event.is_action_pressed(&"ui_down")) \
		- int(event.is_action_pressed(&"move_up") or event.is_action_pressed(&"ui_up"))
	return step


func _process(delta: float) -> void:
	real_delta = minf(delta / maxf(maxf(Engine.time_scale, _was), 0.001), 0.1)
	_was = Engine.time_scale


func hitstop(duration: float) -> void:
	if duration > _hitstop_timer.time_left:
		_hitstop_timer.start(duration)
	_apply()


func slowmo(hold: float, scale: float, ramp := -1.0) -> void:
	if _ramp:
		_ramp.kill()
	_slow = minf(scale, _slow)
	if hold > _slowmo_timer.time_left:
		_slowmo_timer.start(hold)
		_ramp_time = slowmo_ramp if ramp < 0.0 else ramp
	_apply()


func shake(amount: float) -> void:
	shake_requested.emit(amount * calm)


func flash(color: Color, duration := 0.12) -> void:
	flash_requested.emit(color, duration)


func zoom(amount: float) -> void:
	zoom_requested.emit(amount)


func kick(dir: Vector2, amount: float) -> void:
	kick_requested.emit(dir, amount)


func impact(duration := 0.035, invert := false) -> void:
	impact_requested.emit(duration, invert)


func popup(text: String, at: Vector2, color := Color.WHITE, big := false, life := -1.0) -> Node2D:
	var fx := get_tree().get_first_node_in_group(&"fx_layer")
	if not fx:
		return null
	var p: Node2D = POPUP.instantiate()
	var spot := Vector2(at.x, maxf(at.y, _popup_floor(big)))
	var player := get_tree().get_first_node_in_group(&"player") as Node2D
	if player and spot.distance_to(player.global_position) < POPUP_CLEAR:
		var me := player.global_position
		spot = me + (me.direction_to(spot) if spot != me else Vector2.UP) * POPUP_CLEAR
		spot.y = maxf(spot.y, _popup_floor(big))
	p.position = spot.round()
	p.setup(text, color, big, life)
	fx.add_child(p)
	return p


func popup_side(text: String, body: Vector2, half_w: float, color := Color.WHITE, big := false,
		life := -1.0) -> Node2D:
	return popup(text, side_spot(body, half_w, big), color, big, life)


func side_spot(body: Vector2, half_w: float, big := false) -> Vector2:
	var player := get_tree().get_first_node_in_group(&"player") as Node2D
	var me := player.global_position if player else Vector2(160, 140)
	var side := -1.0 if me.x > body.x else 1.0
	var y := maxf(body.y, _popup_floor(big))
	var at := Vector2(body.x + side * (half_w + 10.0), y)
	if at.x < POPUP_X.x or at.x > POPUP_X.y or at.distance_to(me) < POPUP_CLEAR:
		at.x = body.x - side * (half_w + 10.0)
	return Vector2(clampf(at.x, POPUP_X.x, POPUP_X.y), y).round()


func _popup_floor(big: bool) -> float:
	return POPUP_TOP + (POPUP_BIG_REACH if big else POPUP_REACH)


func spawn(scene: PackedScene, at: Vector2, layer := &"fx_layer") -> Node2D:
	var parent := get_tree().get_first_node_in_group(layer)
	if not parent:
		return null
	var n: Node2D = scene.instantiate()
	n.position = at
	parent.add_child(n)
	return n


func bank(slot: StringName) -> AudioStreamPlayer:
	return _bank.get_node(NodePath(slot)) as AudioStreamPlayer


func sfx(slot: StringName, pitch := 1.0) -> void:
	var p := bank(slot)
	if p.stream:
		p.pitch_scale = pitch
		p.play()


func reset() -> void:
	calm = 1.0
	_hitstop_timer.stop()
	_slowmo_timer.stop()
	if _ramp:
		_ramp.kill()
	_slow = 1.0
	Engine.time_scale = 1.0


func _apply() -> void:
	Engine.time_scale = hitstop_scale if not _hitstop_timer.is_stopped() else _slow


func _on_hitstop_timer_timeout() -> void:
	_apply()


func _on_slowmo_timer_timeout() -> void:
	_ramp = create_tween().set_ignore_time_scale(true)
	_ramp.tween_method(_set_slow, _slow, 1.0, _ramp_time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


func _set_slow(value: float) -> void:
	_slow = value
	_apply()
