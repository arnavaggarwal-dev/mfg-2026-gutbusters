class_name BitePlate
extends Node2D

const TONGUE_OUT := 12.0
const TIE_PAST := 4.0
const STEPS := 4

var _c := Vector2.ZERO
var _hinge := 1.0
var _h := 0.0
var _side := 1.0
var _tween: Tween

@onready var _plate: Sprite2D = $Plate
@onready var _tongue: Sprite2D = $Tongue
@onready var _tie: Node2D = $Tie
@onready var _line: Line2D = $Tie/Line
@onready var _slack: Sprite2D = $Tie/Slack
@onready var _tie_hit: CollisionShape2D = $Tie/Hit/Shape
@onready var _drool: CPUParticles2D = $Drool
@onready var _anim: AnimationPlayer = $Anim


func split(from: Vector2, to: Vector2, side: float, mirrored: bool, time: float) -> void:
	_side = side
	global_position = from
	_plate.rotation = 0.0
	_plate.flip_h = mirrored
	_tongue.hide()
	_tie.hide()
	show()
	_drool.emitting = true
	_move(to, -side * PI / 2.0, time)


func _process(_delta: float) -> void:
	$Shadow.rotation = absf(_plate.rotation)


func _move(to: Vector2, turn: float, time: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	var from := global_position
	for i in range(1, STEPS + 1):
		_tween.tween_interval(time / STEPS)
		_tween.tween_callback(func() -> void:
			global_position = from.lerp(to, float(i) / STEPS).round()
			if i * 2 >= STEPS:
				_plate.rotation = turn)
	_anim.speed_scale = _anim.get_animation(&"hop").length / maxf(time, 0.01)
	_anim.stop()
	_anim.play(&"hop")


func rows(c: Vector2, hinge: float, h: float, cur: float) -> void:
	_c = c
	_hinge = hinge
	_h = h
	_tie.show()
	_line.hide()
	_slack.show()
	_slack.global_position = Vector2(c.x, c.y + hinge * (h * 0.5 + TIE_PAST))
	_tie_hit.disabled = true
	_tongue.show()
	_tongue.rotation = 0.0
	$TongueAnim.play(&"tongue")
	follow(global_position, cur)


func taut() -> void:
	_slack.hide()
	_line.show()
	_tie_hit.set_deferred(&"disabled", false)


func follow(at: Vector2, cur: float) -> void:
	global_position = at
	var open_y := _c.y - _hinge * (_h * 0.5 + TONGUE_OUT)
	_tongue.global_position = Vector2(at.x - _side * 6.0, open_y)
	var y := _c.y + _hinge * (_h * 0.5 + TIE_PAST)
	var a := Vector2(_c.x - cur - 2.0, y)
	var b := Vector2(_c.x + cur + 2.0, y)
	_line.points = PackedVector2Array([a, b])
	var seg: SegmentShape2D = _tie_hit.shape
	seg.a = a
	seg.b = b


func chomp() -> void:
	_tie.hide()
	_tie_hit.set_deferred(&"disabled", true)
	if _tween:
		_tween.kill()
	_tween = create_tween()
	for step: Array in [[3.0, 0.04], [1.0, 0.04], [0.0, 0.0]]:
		_tween.tween_callback(_rebound.bind(step[0]))
		if step[1] > 0.0:
			_tween.tween_interval(step[1])


func _rebound(px: float) -> void:
	_plate.position.x = _side * px


func home(to: Vector2, time: float) -> void:
	_tie.hide()
	_tie_hit.set_deferred(&"disabled", true)
	_tongue.hide()
	$TongueAnim.stop()
	_drool.emitting = false
	_move(to, 0.0, time)


func hide_plate() -> void:
	if _tween:
		_tween.kill()
	_tie_hit.set_deferred(&"disabled", true)
	_drool.emitting = false
	$TongueAnim.stop()
	hide()
