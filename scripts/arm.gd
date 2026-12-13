class_name Arm
extends Node2D

signal landed(at: Vector2)

enum { REST, WINDUP, LAUNCH, STUCK, SWING, FOLLOW, RETRACT }

const BULLET := preload("res://scenes/bullet.tscn")
const POINTS := 12
const STEP := 1.0 / 240.0
const HOSE_PULL := 170.0
const HOSE_LINK := 1500.0
const HOSE_BEND := 600.0
const HOSE_DRAG := 8.0
const HOSE_LINK_DRAG := 20.0
const FOLLOW_TIME := 0.2
const MIN_WIDTH := 3.0
const SQUASH_LIMIT := 0.08
const YANK_FRAMES := 2

@export var rest := Vector2(-24, 16)
@export var bend := 10.0
@export var slap_damage := 40.0
@export var trail_kind := &""
@export var show_reticle := false
@export var rest_frame := 0
@export var hold_all_states := false
@export_group("Look")
@export var hand_texture: Texture2D
@export var hand_frames := 2
@export var hose_width := 5.0
@export var hose_colors: Gradient
@export var edge_color := Color("181425")
@export_group("Feel")
@export var stiffness := 700.0
@export_range(0.1, 1.0) var damping := 0.45

var busy := false

var _boss: Node
var _state: int = REST
var _time := 0.0
var _clock := 0.0
var _out := false
var _harmful := false
var _passed := false
var _attack_id := -1
var _flop := false
var _sweeping := false
var _goal := Vector2.ZERO
var _dir := Vector2.DOWN
var _coil := Vector2.ZERO
var _windup := 0.0
var _hold := 0.0
var _from := 0.0
var _to := 0.0
var _radius := 0.0
var _swing := 0.0
var _len := 1.0
var _elbow := Vector2.DOWN
var _shoulder := Vector2.ZERO
var _hand_pos := Vector2.ZERO
var _hand_vel := Vector2.ZERO
var _pts := PackedVector2Array()
var _vels := PackedVector2Array()
var _acc := PackedVector2Array()
var _curl := PackedVector2Array()
var _q := 1.0
var _qv := 0.0
var _facing := 0.0
var _flipped := false
var _jitter := Vector2.ZERO
var _reticle_scale := Vector2.ONE
var _reticle_tween: Tween
var _yank := 0

var _rig: Node

@onready var _hand: Node2D = $Hand
@onready var _squash: Node2D = $Hand/Squash
@onready var _sprite: Sprite2D = $Hand/Squash/Sprite
@onready var _hit: Area2D = $Hand/Hit
@onready var _hose: Line2D = $Hose
@onready var _edge: Line2D = $Edge
@onready var _zip1: Line2D = $Zip1
@onready var _zip2: Line2D = $Zip2
@onready var _reticle: Sprite2D = $Reticle
@onready var _drop: Timer = $DropTimer


func _ready() -> void:
	_boss = owner
	if hand_texture:
		_sprite.texture = hand_texture
		_sprite.hframes = hand_frames
	if rest_frame > 0:
		_sprite.frame = mini(rest_frame, _sprite.hframes * _sprite.vframes - 1)
	_edge.default_color = edge_color
	if hose_colors:
		_hose.gradient = hose_colors
	_reticle_scale = _reticle.scale
	_reticle.hide()
	_len = rest.length() * 1.05 + 2.0
	_elbow = Vector2(signf(rest.x), 0.8).normalized()
	_shoulder = global_position
	_hand_pos = to_global(rest)
	_rig = _find_rig()
	if _rig:
		process_priority = maxi(process_priority, 101)
	_pts.resize(POINTS)
	_vels.resize(POINTS)
	_acc.resize(POINTS)
	_curl.resize(POINTS)
	for i in POINTS:
		_pts[i] = _shoulder.lerp(_hand_pos, i / (POINTS - 1.0))
	_redraw()
	set_notify_transform(true)


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05) * _tempo()
	_follow()
	_time += dt
	_clock += dt
	_advance()
	var n := maxi(1, ceili(dt / STEP))
	for i in n:
		_step_hand(dt / n)
		_step_hose(dt / n)
	_step_look(dt)
	if not _holding():
		_redraw()
	if _yank > 0 and delta > 0.0:
		_yank -= 1


func punch(target: Vector2, windup := 0.5, hold := 0.5, coil := Vector2.INF) -> void:
	if busy:
		return
	busy = true
	_attack_id = Boss.live_of(self)
	_sweeping = false
	_goal = target
	_windup = windup
	_hold = hold
	_dir = (target - global_position).normalized()
	_coil = (-_dir * 0.4 + Vector2(0, -0.35)) * rest.length() if coil == Vector2.INF else coil
	_set_state(WINDUP)
	_show_reticle(target, windup + 0.15)


func sweep(from_deg: float, to_deg: float, radius: float, time := 0.8) -> void:
	if busy:
		return
	busy = true
	_attack_id = Boss.live_of(self)
	_sweeping = true
	_from = deg_to_rad(from_deg)
	_to = deg_to_rad(to_deg)
	_radius = radius
	_swing = time
	_windup = 0.45
	_dir = Vector2.from_angle(_from)
	_coil = Vector2.from_angle(_from - signf(_to - _from) * 0.8) * rest.length() * 0.5 \
		+ Vector2(0, -0.3) * rest.length()
	_set_state(WINDUP)
	_show_reticle(_sweep_point(_from), _windup + 0.2)


func slap(perfect: bool) -> bool:
	if not _out:
		return false
	var at := _hand_pos
	var home := global_position - at
	_boss.take_damage(slap_damage * (2.0 if perfect else 1.0), at, home.normalized(), perfect)
	Juice.hitstop(0.1)
	Juice.shake(0.35)
	_flop = true
	_retract()
	_hand_vel = home * 7.0
	_q = 0.6
	_qv = 0.0
	_sprite.frame = _sprite.hframes - 1
	if _boss.has_method(&"counter"):
		_boss.counter.call_deferred(_attack_id, at)
	return true


func aiming() -> bool:
	return _state == WINDUP or _state == LAUNCH or _state == STUCK or _state == SWING or _state == FOLLOW


func reset() -> void:
	if busy and _state != RETRACT:
		_retract()


func _advance() -> void:
	match _state:
		WINDUP:
			if _time >= _windup:
				_launch()
		LAUNCH:
			if _time >= 0.5:
				_arrive()
		STUCK:
			if _time >= _hold:
				_retract()
		SWING:
			if _time >= _swing:
				_reel()
				_set_state(FOLLOW)
		FOLLOW:
			if _harmful and _past_end():
				_set_harm(false)
			if _time >= FOLLOW_TIME:
				_retract()
		RETRACT:
			if busy and _time >= 1.0:
				_home()
			elif not busy and _time >= 1.2:
				_set_state(REST)


func _launch() -> void:
	_set_state(LAUNCH)
	_out = true
	_passed = false
	_dir = ((_sweep_point(_from) if _sweeping else _goal) - _hand_pos).normalized()
	_sprite.frame = mini(1, _sprite.hframes - 1)
	Juice.sfx(&"Boing")


func _arrive() -> void:
	if _sweeping:
		_set_state(SWING)
		_set_harm(true)
		if trail_kind != &"":
			_drop.start()
		return
	_hand_pos = _goal
	_hand_vel = Vector2.ZERO
	_set_state(STUCK)
	_set_harm(true)
	_q = 0.6
	_qv = 0.0
	Juice.shake(0.25)
	Juice.kick(_dir, 2.5)
	landed.emit(_goal)


func _retract() -> void:
	_reel()
	_set_harm(false)
	_set_state(RETRACT)
	_passed = false
	_dir = (_target() - _hand_pos).normalized()


func _reel() -> void:
	_out = false
	_drop.stop()
	_reticle.hide()
	if _reticle_tween:
		_reticle_tween.kill()
	_sprite.frame = rest_frame


func _home() -> void:
	busy = false
	_flop = false
	_sprite.frame = rest_frame


func _set_state(s: int) -> void:
	_state = s
	_time = 0.0
	if s == LAUNCH or s == RETRACT:
		yank()


func yank() -> void:
	_yank = YANK_FRAMES


func _set_harm(on: bool) -> void:
	_harmful = on
	$Hand/Hit/Shape.set_deferred(&"disabled", not on)
	if on:
		_hit.add_to_group(&"ground_hazard")
	else:
		_hit.remove_from_group(&"ground_hazard")


func _past_end() -> bool:
	var a := (_hand_pos - global_position).angle()
	return angle_difference(_to, a) * signf(_to - _from) >= 0.0


func _sweep_point(a: float) -> Vector2:
	return global_position + Vector2.from_angle(a) * _radius


func _target() -> Vector2:
	match _state:
		WINDUP:
			return global_position + _coil
		LAUNCH:
			return _sweep_point(_from) if _sweeping else _goal
		STUCK:
			return _goal
		SWING:
			return _sweep_point(lerpf(_from, _to, pow(minf(_time / _swing, 1.0), 2.0)))
		FOLLOW:
			return _sweep_point(_to)
	return to_global(rest + Vector2(sin(_clock * 2.3), sin(_clock * 4.0) * 1.5))


func _spring() -> Vector2:
	var w := sqrt(stiffness)
	match _state:
		LAUNCH:
			return Vector2(w, damping)
		WINDUP:
			return Vector2(w * 0.65, damping)
		SWING, FOLLOW:
			return Vector2(w * 0.5, damping)
		RETRACT:
			return Vector2(w * (0.45 if _flop else 0.6), damping)
	return Vector2(w * 0.5, damping - 0.1)


func _step_hand(h: float) -> void:
	_qv += (900.0 * (_stretch_wanted() - _q) - 18.0 * _qv) * h
	_q = clampf(_q + _qv * h, 0.55, 1.6)
	if _state == STUCK:
		return
	var to := _target()
	var s := _spring()
	_hand_vel += (s.x * s.x * (to - _hand_pos) - 2.0 * s.y * s.x * _hand_vel) * h
	_hand_pos += _hand_vel * h
	if _state != LAUNCH and _state != RETRACT:
		return
	var past := (_hand_pos - to).dot(_dir) > 0.0
	if past and not _passed:
		_passed = true
		if _state == RETRACT:
			Juice.sfx(&"Boing")
	elif _state == LAUNCH and _passed and not past:
		_arrive()
	elif _state == RETRACT and busy and _hand_pos.distance_to(to) < 6.0 \
			and ((_passed and _hand_vel.dot(_dir) < 0.0) or _time > 0.4):
		_home()


func _step_hose(h: float) -> void:
	var last := POINTS - 1
	_pts[0] = _shoulder
	_pts[last] = _hand_pos
	_vels[last] = _hand_vel
	var chord := _hand_pos - _shoulder
	var d := chord.length()
	var along := chord / d if d > 0.01 else Vector2.DOWN
	var slack := sqrt(maxf(_len * _len - d * d, 0.0)) * 0.35 + bend * 0.25
	var bow := (_elbow - along * _elbow.dot(along)) * slack
	var taut := clampf(d / _len, 1.0, 3.0)
	for i in range(1, last):
		_curl[i] = _pts[i - 1] + _pts[i + 1] - 2.0 * _pts[i]
	for i in range(1, last):
		var t := float(i) / last
		var goal := _shoulder + chord * t + bow * sin(PI * t)
		_acc[i] = taut * (HOSE_PULL * (goal - _pts[i]) - HOSE_DRAG * _vels[i]) + HOSE_LINK * _curl[i] \
			- HOSE_BEND * (_curl[i - 1] + _curl[i + 1] - 2.0 * _curl[i]) \
			+ HOSE_LINK_DRAG * (_vels[i - 1] + _vels[i + 1] - 2.0 * _vels[i])
	for i in range(1, last):
		_vels[i] += _acc[i] * h
		_pts[i] += _vels[i] * h


func _stretch_wanted() -> float:
	if _state == WINDUP:
		return 0.75
	return 1.0 + minf(_hand_vel.length() / 1500.0, 0.5)


func _step_look(dt: float) -> void:
	var face := _facing
	match _state:
		WINDUP, LAUNCH, STUCK:
			face = _dir.angle()
		_:
			var tail := _hand_pos - _pts[POINTS - 2]
			if tail.length_squared() > 0.25:
				face = tail.angle()
	_facing = lerp_angle(_facing, face, 1.0 - exp(-25.0 * dt))
	_jitter = Vector2.ZERO
	if _state == WINDUP:
		_jitter = Vector2(sin(_clock * 83.0), cos(_clock * 109.0)).round() * (1.0 if _time < _windup * 0.5 else 2.0)
	elif _state == STUCK:
		_jitter = Vector2(sin(_clock * 97.0), cos(_clock * 131.0)).round() * (1.0 if _time < _hold * 0.6 else 2.0)


func _redraw() -> void:
	var inv := get_global_transform().affine_inverse()
	var local := PackedVector2Array()
	local.resize(POINTS)
	for i in POINTS:
		var p := _pts[i]
		if _yank > 0 and i > 0 and i < POINTS - 1:
			var line := _shoulder.lerp(_hand_pos, float(i) / (POINTS - 1))
			p = p.lerp(line, 0.6).lerp(_shoulder, 0.15)
		local[i] = (inv * p).round()
	_hose.points = local
	_edge.points = local
	var stretch := global_position.distance_to(_hand_pos) / _len
	var ends := maxf(roundf(hose_width * clampf(pow(stretch, -0.35), 0.5, 1.5)), MIN_WIDTH)
	var mid := maxf(roundf(hose_width * clampf(pow(stretch, -0.6), 0.4, 1.7)), MIN_WIDTH)
	var tip := maxf(roundf(ends * 0.8), MIN_WIDTH)
	_widths(_hose, ends, mid, tip)
	_widths(_edge, ends + 2.0, mid + 2.0, tip + 2.0)
	_hand.position = inv * _hand_pos
	var facing := inv.basis_xform(Vector2.from_angle(_facing)).angle()
	_squash.position = _jitter
	_squash.rotation = facing
	var q := clampf(_q, 1.0 - SQUASH_LIMIT, 1.0 + SQUASH_LIMIT)
	_squash.scale = Vector2(q, 1.0 / q)
	if absf(facing) > PI * 0.55:
		_flipped = true
	elif absf(facing) < PI * 0.45:
		_flipped = false
	_sprite.flip_v = _flipped
	_draw_zips(inv)


func _holding() -> bool:
	return _rig != null and (hold_all_states or _state == REST or _state == WINDUP or _state == STUCK) \
		and not bool(_rig.call(&"will_tick"))


func _find_rig() -> Node:
	var n := get_parent()
	for i in 8:
		if n == null:
			return null
		if n is Skeleton2D and n.has_method(&"will_tick"):
			return n
		var r := n.get_node_or_null(^"Rig")
		if r is Skeleton2D and r.has_method(&"will_tick"):
			return r
		n = n.get_parent()
	return null


func _widths(line: Line2D, a: float, b: float, c: float) -> void:
	var top := maxf(a, maxf(b, c))
	line.width = top
	line.width_curve.set_point_value(0, a / top)
	line.width_curve.set_point_value(1, b / top)
	line.width_curve.set_point_value(2, c / top)


func _draw_zips(inv: Transform2D) -> void:
	var speed := _hand_vel.length()
	var showing := speed > 380.0 and _state != STUCK
	_zip1.visible = showing
	_zip2.visible = showing
	if not showing:
		return
	var back := -_hand_vel / speed
	var tail := back * minf(speed * 0.012, 14.0)
	for zip: Line2D in [_zip1, _zip2]:
		var start := _hand_pos + back * 7.0 + back.orthogonal() * (4.0 if zip == _zip1 else -4.0)
		zip.points = PackedVector2Array([inv * (start + tail), inv * start])


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and _pts.size() == POINTS:
		_follow()
		if not _holding():
			_redraw()


func _follow() -> void:
	var shoulder := global_position
	if shoulder.distance_squared_to(_shoulder) > 48.0 * 48.0:
		_carry(shoulder - _shoulder)
	_shoulder = shoulder
	_pts[0] = shoulder


func _carry(by: Vector2) -> void:
	if _state != STUCK:
		_hand_pos += by
	for i in POINTS:
		_pts[i] += by


func _show_reticle(at: Vector2, time: float) -> void:
	if not show_reticle:
		return
	_reticle.global_position = at
	_reticle.show()
	$Reticle/Anim.play(&"blink")
	if _reticle_tween:
		_reticle_tween.kill()
	_reticle_tween = create_tween()
	_reticle_tween.tween_property(_reticle, ^"scale", _reticle_scale, time / _tempo()) \
		.from(_reticle_scale * 2.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _tempo() -> float:
	return _boss.tempo() if _boss and _boss.has_method(&"tempo") else 1.0


func _on_drop_timer_timeout() -> void:
	var scene: PackedScene = BULLET
	if _boss and "projectiles" in _boss:
		scene = _boss.projectiles.get(trail_kind, BULLET)
	var b: Bullet = scene.instantiate()
	b.kind = trail_kind
	b.attack_id = _attack_id
	b.position = _hand_pos
	b.velocity = global_position.direction_to(_hand_pos) * 18.0
	b.accel = 45.0
	get_tree().get_first_node_in_group(&"bullets_layer").add_child(b)
