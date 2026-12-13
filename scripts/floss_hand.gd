class_name FlossHand
extends Node2D

const RING := 14.0
const OUT_TIME := 0.3
const OUT_HIGH := 14.0
const FLICK_SPEED := 55.0
const FLICK_SPREAD := 6.0
const FLICK_OUT := deg_to_rad(20.0)
const FLOOR := Rect2(24, 34, 272, 130)

var boss: Boss
var attack_id := -1
var start := 0.0
var dir := 1.0
var reach := 96.0
var flicks := 8
var spool: Node2D
var tip: Variant
var did_snap := false

var _t := 0.0
var _land := Vector2.ZERO
var _last_turn := 0.0
var _last_k := 0
var _reel := -1.0
var _reel_from := Vector2.ZERO
var _reel_total := 1.0
var _over := false

@onready var _floss: Line2D = $Floss
@onready var _hit: CollisionShape2D = $Hit/Shape
@onready var _seg: SegmentShape2D = _hit.shape


func _ready() -> void:
	_land = _centre() + Vector2.from_angle(start) * _length(start)
	tip.collision_layer = 0
	_last_turn = boss.get(&"floss_turn")
	_physics_process(0.0)


func _physics_process(delta: float) -> void:
	if _over:
		return
	if not tip_ok():
		if did_snap:
			_over = true
			if is_instance_valid(boss) and boss.live_attack == attack_id and boss.has_method(&"floss_lost"):
				boss.floss_lost()
			_free_slack()
		else:
			fizzle()
		return
	if tip.reflected:
		if not did_snap:
			_snap_back()
		_floss.points = PackedVector2Array([spool.global_position, tip.global_position])
		return
	_t += delta * boss.tempo()
	if _reel >= 0.0:
		_reel_in(delta)
		return
	if _t < OUT_TIME:
		var out_k := _t / OUT_TIME
		tip.global_position = _centre().lerp(_land, out_k)
		_lift(OUT_HIGH * 4.0 * out_k * (1.0 - out_k) + (1.0 - out_k) * (_centre().y - spool.global_position.y))
		_draw_floss()
		return
	_lift(0.0)
	var turn: float = boss.get(&"floss_turn")
	var a := start + dir * turn * TAU
	var v := Vector2.from_angle(a)
	var c := _centre()
	tip.global_position = c + v * _length(a)
	var moving := absf(turn - _last_turn) > 1e-5
	_hit.disabled = not moving
	tip.collision_layer = 4 if moving else 0
	_seg.a = c + v * RING
	_seg.b = tip.global_position
	var k := floori(turn * flicks)
	if moving and k != _last_k:
		_flick(v, signf(turn - _last_turn) * dir)
	_last_k = k
	_last_turn = turn
	_draw_floss()


func _centre() -> Vector2:
	return boss.get_node(^"%Body").global_position + Vector2(0, 26)


func _length(a: float) -> float:
	var c := _centre()
	var v := Vector2.from_angle(a)
	var t := reach
	if v.x > 0.001:
		t = minf(t, (FLOOR.end.x - c.x) / v.x)
	elif v.x < -0.001:
		t = minf(t, (FLOOR.position.x - c.x) / v.x)
	if v.y > 0.001:
		t = minf(t, (FLOOR.end.y - c.y) / v.y)
	elif v.y < -0.001:
		t = minf(t, (FLOOR.position.y - c.y) / v.y)
	return maxf(t, RING + 6.0)


func _lift(h: float) -> void:
	(tip.get_node(^"Sprite") as Node2D).position.y = -roundf(h)


func _draw_floss() -> void:
	var to: Vector2 = tip.global_position
	if _t < OUT_TIME and _reel < 0.0:
		_floss.points = PackedVector2Array([spool.global_position, to])
		return
	var c := _centre()
	var v := c.direction_to(to)
	var from := c + v * RING if v.y < -0.3 else c
	_floss.points = PackedVector2Array([from.round(), to])


func _flick(v: Vector2, way: float) -> void:
	var travel := -v.orthogonal() * way
	var d := (travel * cos(FLICK_OUT) + v * sin(FLICK_OUT)).normalized()
	for i in 2:
		boss._shoot(&"chip", d.angle(), FLICK_SPEED, tip.global_position - v * FLICK_SPREAD * i)
	if boss.has_method(&"_puff_at"):
		boss.call(&"_puff_at", tip.global_position, &"chip", Color.TRANSPARENT, d.angle())
	Juice.sfx(&"Click")


func _snap_back() -> void:
	did_snap = true
	_hit.set_deferred(&"disabled", true)
	_lift(0.0)
	Juice.sfx(&"Crack")


func reel(time: float) -> void:
	if _over or not tip_ok() or tip.reflected:
		return
	_reel = time
	_reel_total = maxf(time, 0.01)
	_reel_from = tip.global_position
	tip.z_index = z_index
	_t = 0.0
	_hit.set_deferred(&"disabled", true)
	tip.collision_layer = 0
	Juice.sfx(&"Click")


func _reel_in(delta: float) -> void:
	_reel -= delta
	var to := _centre()
	var k := clampf(1.0 - _reel / _reel_total, 0.0, 1.0)
	tip.global_position = _reel_from.lerp(to, k * k)
	_draw_floss()
	if _reel <= 0.0 or tip.global_position.distance_to(to) < RING:
		_over = true
		tip.pop()
		queue_free()


func tip_ok() -> bool:
	return is_instance_valid(tip) and not tip.is_queued_for_deletion()


func tip_pos() -> Vector2:
	return tip.global_position


func fizzle() -> void:
	if _over and not tip_ok():
		return
	_over = true
	if tip_ok() and not tip.reflected:
		tip.pop()
	_free_slack()


func _free_slack() -> void:
	remove_from_group(&"chompers_hazard")
	_hit.set_deferred(&"disabled", true)
	var at := _floss.points[_floss.points.size() - 1] if _floss.points.size() > 0 else global_position
	$Slack.position = at
	$Anim.play(&"drop")
