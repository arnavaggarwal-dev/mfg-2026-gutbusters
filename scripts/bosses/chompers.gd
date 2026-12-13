extends Boss

const BOLA := preload("res://scenes/bosses/chompers/bola.tscn")
const HAND := preload("res://scenes/bosses/chompers/floss_hand.tscn")
const FRAME := preload("res://scenes/bosses/chompers/floss_frame.tscn")
const PROP := preload("res://scenes/bosses/chompers/tooth_prop.tscn")
const IMPACT := preload("res://scenes/fx/impact.tscn")
const DEBRIS := preload("res://scenes/fx/debris.tscn")
const SEAM_DUST: Array[Color] = [Color("c0cbdc"), Color("8b9bb4")]
const REBOUND := [[3.0, 0.04], [1.0, 0.04], [0.0, 0.0]]
const FLOOR := Rect2(20, 30, 280, 138)
const FLOSS_TINT := Color("2ce8f5")
const TOOTH_TINT := Color("ffffff")
const MIN_REACH := 44.0
const FACE_DEADZONE := 12.0
const STEP := 1.0 / 12.0
const TURN_STEPS := [[0.0, false], [4.0, true], [2.0, false], [0.0, false]]
const TURN_COOL := 0.5
const LEAN_MAX := 0.15
const LEAN_STEP := 0.05
const SHEET_FRONT := 5
const HOP_LIFT: Array[float] = [3.0, 5.0, 2.0]
const KEY_RATE: Array[float] = [1.0 / 1.2, 1.0 / 0.9, 1.0 / 0.7]
const AIR_SPEED := 78.0
const AIR_STRAND := 30.0
const GROUND_SPEED := 84.0
const GROUND_STRAND := 24.0
const CHIP_SPEED := 85.0
const ROW_SPREAD := 24.0
const HAND_REACH: Array[float] = [96.0, 108.0, 120.0]
const BITE := {2: [72.0, 60.0, 13, 1.3], 3: [64.0, 52.0, 15, 1.1]}
const BITE_GAP := 7.0
const BITE_HOP: Array[float] = [6.0, 10.0, 6.0, 0.0]
const BITE_LIP: Array[float] = [6.0, 12.0, 18.0]
const PLATE_MID := Vector2(0.5, -29.5)
const BITE_AT := Vector2(0, -3.5)
const JAW_MID := Vector2(0, 12)
const BITE_CLEAR := 47.0
const LAND_CLEAR := 21.0
const INTRO_DROP := 0.0
const GLASS_WATER := Vector2(26, 27)
const TOPPLE := [[0, 26.0], [0, 18.0], [1, 4.0], [2, -10.0], [2, -14.0]]
const LICK_TIME := 0.08
const LICK_IN := -11.0
const LICK_OUT := 1.0
const LICK_DROOP: Array[float] = [0.25, 1.0]
const LOOSE_POP := [[-7.0, 1], [-12.0, 2], [-14.0, 3], [-8.0, 4]]
const SET_MARGIN := 36.0

var uncounterable: Array[StringName] = [&"big_bite"]
var floss_turn := 0.0

enum { TILT_NONE, TILT_YOU, TILT_SPOT, TILT_TIP }
var _tilt_mode := TILT_NONE
var _facing := 1.0
var _turn_cool := 0.0
var _turning: Tween
var _turn_to := 1.0
var _hop := 0.0
var _hopping: Tween
var _topple := 0
var _lick: Array[float] = [0.0, 0.0]
var _lick_want: Array[float] = [0.0, 0.0]
var _locked := false
var _front := false
var _loose_kick := 0.0
var _aim := Vector2.ZERO
var _spot_follow := false
var _roll_left := 0.0
var _roll_dir := 1.0
var _roll_angle := 0.0
var _key_turn := 0.0
var _key_override := NAN
var _spool_rate := 0.0
var _wobble := 0.0
var _spool_turn := 0.0
var _foot_toe := false
var _chips_left := 0
var _hand: FlossHand
var _wrap_next := false
var _frame: FlossFrame
var _grinds: Array[Array] = []
var _bite_on := false
var _bite_r := 0.0
var _bite_rows: Array[Array] = []
var _bite_c := Vector2.ZERO
var _bite_side := 1.0
var _bite_row := 0.0
var _bite_cur := 0.0
var _bite_hinge := 1.0
var _bite_h := 0.0
var _bite_close := 0.0
var _bite_t := -1.0
var _bite_tween: Tween
var _soft_land := false
var _clicks := 0
var _rebound := 0.0
var _nudge := false
var _key_flash: Tween

@onready var _pivot: Node2D = %Pivot
@onready var _squash: Node2D = %Squash
@onready var _rig: Node2D = _squash.get_node(^"Rig")
@onready var _upper: Node2D = _rig.get_node(^"Upper")
@onready var _eye_mount: Node2D = _upper.get_node(^"EyeMount")
@onready var _spool_art: Sprite2D = _upper.get_node(^"Spool/Art")
@onready var _sheet: Sprite2D = _visual.get_node(^"Sprite")
@onready var _jaw: Node2D = _upper.get_node(^"Jaw")
@onready var _key_art: Sprite2D = _upper.get_node(^"Key/Art")
@onready var _spool: Node2D = _upper.get_node(^"Spool")
@onready var _loose: Node2D = _upper.get_node(^"LooseTooth")
@onready var _tongue: Node2D = _jaw.get_node(^"Tongue1")
@onready var _tangle: Sprite2D = _upper.get_node(^"Tangle")
@onready var _slack: Sprite2D = _upper.get_node(^"SpoolSlack")
@onready var _feet: Array[Sprite2D] = [_jaw.get_node(^"FootB/Art"), _jaw.get_node(^"FootF/Art")]
@onready var _mouth_low: Node2D = %MouthLow
@onready var _mouth_up: Node2D = %MouthUp
@onready var _tip: Node2D = %TongueTip
@onready var _hinge: Node2D = %Hinge
@onready var _fold: Sprite2D = %Fold
@onready var _wrap: Sprite2D = %FlossWrap
@onready var _licks: Array[Sprite2D] = [%FrontTongueL, %FrontTongue]
@onready var _sparks: CPUParticles2D = %Sparks
@onready var _spot: Marker2D = %Spot
@onready var _eye_target: Marker2D = %EyeTarget
@onready var _plate: BitePlate = %BitePlate
@onready var _chip_timer: Timer = $ChipTimer
@onready var _body_hit: CollisionShape2D = _body.get_node(^"BodyHit/Shape")
@onready var _key_tick: CPUParticles2D = %KeyTick
@onready var _plate_arts: Array[Sprite2D] = [_upper.get_node(^"Art"), _jaw.get_node(^"Art")]


func _ready() -> void:
	_attack.animation_started.connect(_on_clip_started)
	super()


func _process(delta: float) -> void:
	super(delta)
	if _spot_follow and is_instance_valid(_player):
		_spot.global_position = _player.global_position
	if _roll_left > 0.0:
		_roll_left -= delta
		_roll_angle += _roll_dir * TAU * 2.0 / 0.7 * tempo() * delta
		var stop := snappedf(_roll_angle, PI / 4.0)
		_eye_target.global_position = _face.global_position + Vector2.from_angle(stop) * 20.0 \
			if _face else _body.global_position
	_turn(delta)
	_pose_pivot()
	_clockwork(delta)
	_lick_pose(delta)
	if _soft_land:
		_land_check()


func _turn(delta: float) -> void:
	_turn_cool = maxf(_turn_cool - delta, 0.0)
	if _locked or _front or _bite_on or dead or _turning or _topple > 0 or _turn_cool > 0.0:
		return
	var dx := _look_at().x - _body.global_position.x
	if absf(dx) > FACE_DEADZONE and signf(dx) != _facing:
		_turn_hop(signf(dx), -1)


func _turn_hop(to: float, front_to: int) -> void:
	if _turning:
		_turning.kill()
	_turn_cool = TURN_COOL
	_turn_to = to
	_turning = create_tween()
	var step := STEP / tempo()
	for i in TURN_STEPS.size():
		var st: Array = TURN_STEPS[i]
		_turning.tween_callback(func() -> void:
			_hop = st[0]
			_show_sheet(st[1])
			if i == 2:
				_facing = to
				if front_to >= 0:
					_apply_front(front_to == 1)
			if _idle_squash():
				_squash.scale = Vector2(1.06, 0.94) if i == 0 or i == 3 else Vector2(0.96, 1.05))
		_turning.tween_interval(step)
	_turning.tween_callback(func() -> void:
		_hop = 0.0
		if _idle_squash():
			_squash.scale = Vector2.ONE
		_turning = null)


func _idle_squash() -> bool:
	return String(_attack.current_animation).begins_with("idle")


func _stop_turn() -> void:
	if _turning:
		_turning.kill()
		_turning = null
	_show_sheet(false)
	_hop = 0.0


func _show_sheet(on: bool) -> void:
	_sheet.visible = on
	_sheet.frame = SHEET_FRONT
	_rig.visible = not on


func _look_at() -> Vector2:
	if is_instance_valid(_frame) and not _frame.is_queued_for_deletion() and _frame.state != FlossFrame.WHIP \
			and _frame.attack_id == live_attack:
		return _frame.target if _frame.state == FlossFrame.FLY else _frame.get(&"_centre")
	match _tilt_mode:
		TILT_SPOT:
			return _aim
		TILT_TIP:
			if is_instance_valid(_hand) and _hand.tip_ok():
				return _hand.tip_pos()
	return _player.global_position if is_instance_valid(_player) else _body.global_position


func _pose_pivot() -> void:
	if _bite_on:
		_bite_pose()
	elif _topple > 0:
		_topple_pose()
	else:
		_pivot.rotation = 0.0
		_pivot.position = Vector2(0, 26.0 - _hop)
		_pivot.scale = Vector2(_facing, 1.0)
	var lean := 0.0
	if _tilt_mode != TILT_NONE and not _front:
		var to := _look_at() - _eye_mount.global_position
		var base := 0.0 if _facing > 0.0 else PI
		lean = snappedf(clampf(angle_difference(base, to.angle()), -LEAN_MAX, LEAN_MAX), LEAN_STEP)
	_eye_mount.rotation = lean * _facing - _pivot.rotation * _facing
	var toe := _hop > 0.0 or _foot_toe
	_feet[0].frame = 2 if _front else (1 if toe else 0)
	_feet[1].frame = 2 if _front else (1 if toe else 0)


func route_hop(air: float) -> void:
	if dead or live_attack >= 0 or _bite_on or _front or _turning:
		return
	if _hopping:
		_hopping.kill()
	_hopping = create_tween()
	var step := air / HOP_LIFT.size()
	for lift: float in HOP_LIFT:
		_hopping.tween_callback(func() -> void:
			_hop = lift
			_squash.scale = Vector2(0.96, 1.05) if lift > 3.0 else Vector2(0.98, 1.02))
		_hopping.tween_interval(step)
	_hopping.tween_callback(func() -> void:
		_hop = 0.0
		_squash.scale = Vector2(1.06, 0.94))
	_hopping.tween_interval(STEP)
	_hopping.tween_callback(func() -> void:
		_squash.scale = Vector2.ONE
		_hopping = null)


func _clockwork(delta: float) -> void:
	var rate: float = _key_override if not is_nan(_key_override) else (0.0 if dead else KEY_RATE[phase - 1])
	_key_turn += rate * delta
	_key_art.frame = posmod(floori(_key_turn * 4.0), 4)
	_spool_turn += _spool_rate * delta
	_spool_art.frame = posmod(floori(_spool_turn * 4.0), 4)
	_wobble += delta
	_loose_kick = maxf(_loose_kick - delta * 1.6, 0.0)
	var amp := 0.25 + 0.3 * _loose_kick * _loose_kick
	var w := floorf(_wobble * 8.0)
	_loose.rotation = snappedf(amp * sin(w * PI * 0.5), 0.05) if phase >= 2 and not dead else 0.0


func _on_clip_started(anim: StringName) -> void:
	_clicks = 0
	_nudge_plates(false)
	_fold.hide()
	_slack.hide()
	if anim != &"big_bite":
		_jaw.show()
	if not String(anim).begins_with("countered"):
		_wrap.hide()
	if not String(anim).begins_with("idle") and _hopping:
		_hopping.kill()
		_hopping = null
		_hop = 0.0


func plant() -> void:
	_move.pause()


func tilt_track() -> void:
	_tilt_mode = TILT_YOU


func click() -> void:
	_key_turn = floorf(_key_turn * 4.0 + 1.0) / 4.0
	sfx("Click")
	_clicks += 1
	var m := _key_art.material as ShaderMaterial
	if _key_flash:
		_key_flash.kill()
	_key_flash = create_tween()
	for step: float in [1.0, 0.5, 0.0]:
		_key_flash.tween_callback(m.set_shader_parameter.bind(&"flash", step))
		if step > 0.0:
			_key_flash.tween_interval(2.0 / 60.0)
	_key_tick.amount = 3 if _clicks >= 3 else 2
	_key_tick.restart()


func ratchet() -> void:
	click()
	_lock(_player.global_position)


func _lock(at: Vector2) -> void:
	_aim = at.clamp(FLOOR.position, FLOOR.end)
	var dx := _aim.x - _body.global_position.x
	if not (_front or _bite_on or dead) and absf(dx) > FACE_DEADZONE \
			and signf(dx) != (_turn_to if _turning else _facing):
		_turn_hop(signf(dx), -1)
	var from := _mouth.global_position
	if _turning and _turn_to != _facing:
		from.x = 2.0 * _body.global_position.x - from.x
	if from.distance_to(_aim) < MIN_REACH:
		var d := from.direction_to(_aim) if _aim != from else Vector2(_facing, 0.0)
		_aim = (from + d * MIN_REACH).clamp(FLOOR.position, FLOOR.end)
	_spot.global_position = _aim
	_spot_follow = false
	if _face:
		_face.watch(_spot)
	_locked = true
	_tilt_mode = TILT_SPOT


func unlock() -> void:
	_locked = false
	_spot_follow = false
	_tilt_mode = TILT_NONE
	if _face:
		_face.watch(null)


func clear_floor() -> void:
	unlock()
	_roll_left = 0.0
	if not dead and not _bite_on:
		_move.play()


func phase_variant() -> void:
	var v := StringName("%s_p%d" % [_attack.current_animation, phase])
	if _attack.has_animation(v):
		_attack.play(v)


func key_spin(rate: float) -> void:
	_key_override = rate if rate != 0.0 else NAN


func spool_spin(turns: float) -> void:
	_spool_rate = turns


func toss() -> void:
	var n := 1 + _extra()
	var lips := (_mouth_up.global_position + _mouth_low.global_position) * 0.5
	var base := lips.direction_to(_aim).angle()
	var from := lips + Vector2.from_angle(base) * 6.0
	var offs: Array = [0.0] if n == 1 else ([-12.0, 12.0] if n == 2 else [-20.0, 0.0, 20.0])
	for i in offs.size():
		var dir := Vector2.from_angle(base + deg_to_rad(offs[i]))
		var b := _bola(Bola.AIR, from, dir, AIR_SPEED, AIR_STRAND)
		b.tumble_dir = 1.0 if i % 2 == 0 else -1.0
		b.tumble = PI * 0.5 * (i % 2) if n == 2 else 0.0
		b.tumble_rate = PI * tempo() / 0.6
		_fx.add_child(b)
	_puff_at(from + Vector2.from_angle(base) * 2.0, &"tooth", Color.TRANSPARENT, base, -1)
	var spark := Juice.spawn(IMPACT, from.round())
	if spark:
		spark.z_index = -1
		spark.aim(Vector2.from_angle(base), Color.WHITE)
	Juice.shake(0.15)
	shove(-Vector2.from_angle(base) * 3.0, 0.06)
	_body_tween.tween_property(_body, ^"position", Vector2.ZERO, 0.2 / tempo()).set_trans(Tween.TRANS_SINE)


func _bola(mode: int, at: Vector2, dir: Vector2, speed: float, strand: float) -> Bola:
	var b: Bola = BOLA.instantiate()
	b.mode = mode
	b.centre = at
	b.dir = dir
	b.speed = speed * (1.0 + 0.1 * (phase - 1)) * (1.0 + 0.08 * tier)
	b.strand = strand
	b.grow = 0.0
	b.attack_id = live_attack
	b.teeth = [_shoot(&"tooth", 0.0, 0.0, at, {delay = 999.0}), _shoot(&"tooth", 0.0, 0.0, at, {delay = 999.0})]
	return b


func spot_follow(on: bool) -> void:
	_spot_follow = on
	if on and _face:
		_face.watch(_spot)


func scissor_lock() -> void:
	_lock(_player.global_position)


func scissor_fire() -> void:
	_chips_left = 6 + 2 * _extra()
	_chip_timer.start(0.08 / tempo())
	_on_chip_timer_timeout()


func _on_chip_timer_timeout() -> void:
	if dead:
		_chip_timer.stop()
		return
	var kind := &"spittle" if phase >= 3 else &"chip"
	var first := _chips_left == 6 + 2 * _extra()
	var up := _mouth_up.global_position
	var low := _mouth_low.global_position
	var hinge := _jaw.global_position
	var mid := (up + low) * 0.5
	var open := clampf(-_upper.rotation, 0.0, 0.5)
	var perp := mid.direction_to(_aim).orthogonal() * ROW_SPREAD * 0.5 * open / 0.5
	var up_first := (up - low).dot(perp) >= 0.0
	for i in 2:
		var line := mid + perp * (1.0 if i == 0 else -1.0)
		var from := _on_row(line, hinge, up if (i == 0) == up_first else low)
		var a := from.direction_to(_aim).angle()
		_shoot(kind, a, CHIP_SPEED, from)
		if i == 0:
			_nudge = not _nudge
			_nudge_plates(_nudge)
		if first or _chips_left % 3 == 0:
			_puff_at(from + Vector2.from_angle(a) * 3.0, kind, Color.TRANSPARENT, a)
	_chips_left -= 1
	if _chips_left <= 0:
		_chip_timer.stop()
		_nudge = false
		get_tree().create_timer(0.08 / tempo(), false).timeout.connect(_nudge_plates.bind(false))


func _nudge_plates(on: bool) -> void:
	for a in _plate_arts:
		a.position.x = -1.0 if on else 0.0


func _on_row(at: Vector2, hinge: Vector2, tip: Vector2) -> Vector2:
	var d := at.direction_to(_aim)
	var hit: Variant = Geometry2D.segment_intersects_segment(at + d * 4.0, at - d * 30.0, hinge, tip)
	return hit if hit != null else Geometry2D.get_closest_point_to_segment(at, hinge, tip)


func scissor_chain() -> void:
	if phase >= 2:
		_attack.play(&"scissor_again")


func floss_out() -> void:
	floss_turn = 0.0
	var h: FlossHand = HAND.instantiate()
	h.boss = self
	h.attack_id = live_attack
	h.start = _far_side(_body.global_position)
	h.dir = 1.0 if rng.randf() < 0.5 else -1.0
	h.reach = HAND_REACH[phase - 1]
	h.flicks = 8 + 2 * _extra()
	h.spool = %SpoolOut
	h.tip = _shoot(&"molar", 0.0, 0.0, h.spool.global_position, {delay = 999.0, ground = true})
	_hand = h
	_fx.add_child(h)
	_puff_at(h.spool.global_position + Vector2.from_angle(h.start) * 5.0, &"dust", Color.TRANSPARENT, h.start)


func eye_roll(sign_: float) -> void:
	_roll_dir = sign_ * (_hand.dir if is_instance_valid(_hand) else 1.0)
	_roll_angle = -PI / 2.0
	_roll_left = 0.7 / tempo()
	if _face:
		_face.watch(_eye_target)


func watch_tip() -> void:
	_roll_left = 0.0
	if is_instance_valid(_hand) and _hand.tip_ok() and _face:
		_face.watch(_hand.tip)
	_tilt_mode = TILT_TIP


func floss_reel() -> void:
	if is_instance_valid(_hand):
		_hand.reel(0.6 / tempo())
	_tilt_mode = TILT_NONE
	if _face:
		_face.watch(null)


func floss_lost() -> void:
	face("worried")
	_tilt_mode = TILT_NONE
	if _face:
		_face.watch(_spool)


func bite_pop() -> void:
	_flopping = true
	plant()
	unlock()
	_muzzle(&"dust", _hinge, -PI / 2.0)


func bite_split() -> void:
	var cfg: Array = BITE[mini(maxi(phase, 2), 3)]
	var d: float = cfg[0]
	_bite_row = cfg[1]
	var n: int = cfg[2]
	_bite_close = cfg[3]
	_bite_h = (n - 1) * BITE_GAP
	var you := _player.global_position
	_bite_c = Vector2(clampf(you.x, FLOOR.position.x + d + 20.0, FLOOR.end.x - d - 20.0),
		clampf(you.y, FLOOR.position.y + _bite_h / 2.0 + 6.0, FLOOR.end.y - _bite_h / 2.0 - 6.0))
	var home := _body.get_parent().global_position as Vector2
	_bite_cur = _bite_row
	_bite_side = 1.0 if home.x >= _bite_c.x else -1.0
	if (_bite_spot(_bite_side) + _body_hit.position).distance_to(you) < BITE_CLEAR:
		_bite_side = -_bite_side
	_bite_hinge = -1.0 if _bite_c.y - FLOOR.position.y < FLOOR.end.y - _bite_c.y else 1.0
	_bite_on = true
	_bite_t = -1.0
	if _turning:
		_turning.kill()
		_turning = null
		_show_sheet(false)
	_facing = -_bite_side
	var hop := 0.35 / tempo()
	_bite_tween = _step_hop(_body.position, _bite_spot(_bite_side) - home, hop, _bite_side * PI / 2.0)
	_plate.split(_body.global_position + JAW_MID, _bite_spot(-_bite_side), -_bite_side, _facing < 0.0, hop)


func _step_hop(from: Vector2, to: Vector2, time: float, r: float) -> Tween:
	if _bite_tween:
		_bite_tween.kill()
	if _body_tween:
		_body_tween.kill()
	var t := create_tween()
	for i in BITE_HOP.size():
		t.tween_callback(func() -> void:
			_body.position = from.lerp(to, float(i + 1) / BITE_HOP.size()).round()
			_hop = BITE_HOP[i]
			if i * 2 >= BITE_HOP.size() - 1:
				_bite_r = r)
		t.tween_interval(time / BITE_HOP.size())
	return t


func _bite_spot(side: float) -> Vector2:
	return _bite_c + Vector2(side * (_bite_cur + 12.0), 0.0)


func bite_rows() -> void:
	_bite_rows.clear()
	var n := roundi(_bite_h / BITE_GAP) + 1
	var kind := &"spittle" if phase >= 3 else &"chip"
	for side in [-1.0, 1.0]:
		var row: Array = []
		for i in n:
			var y := _bite_c.y + (i - (n - 1) * 0.5) * BITE_GAP
			var b := _shoot(kind, 0.0, 0.0, Vector2(_bite_c.x + side * _bite_row, y), {delay = 999.0})
			b.attack_id = -1
			var k := i if _bite_hinge < 0.0 else n - 1 - i
			var lip := BITE_LIP[k - (n - 3)] if phase >= 3 and k >= n - 3 else 0.0
			row.append([b, y, lip])
		_bite_rows.append(row)
	_plate.rows(_bite_c, _bite_hinge, _bite_h, _bite_cur)


func bite_brace() -> void:
	_rebound = 2.0


func bite_close() -> void:
	_bite_t = 0.0
	_rebound = 0.0
	_plate.taut()


func _bite_pose() -> void:
	var a := absf(_bite_r) / (PI / 2.0)
	_pivot.scale = Vector2(_facing, 1.0)
	_pivot.rotation = _bite_r
	var mid := Vector2(PLATE_MID.x * _facing, PLATE_MID.y)
	_pivot.position = Vector2(0, 26).lerp(BITE_AT - mid.rotated(_bite_r), a).round() \
		+ Vector2(_bite_side * _rebound, -_hop)
	if _bite_t < 0.0:
		return
	_bite_t += get_process_delta_time() * tempo()
	var ramp := 0.15
	var v := _bite_row / (_bite_close - ramp * 0.5)
	var s := v * _bite_t * _bite_t / (2.0 * ramp) if _bite_t < ramp else v * (_bite_t - ramp * 0.5)
	_bite_cur = maxf(_bite_row - s, 0.0)
	_body.global_position = _bite_spot(_bite_side)
	_plate.follow(_bite_spot(-_bite_side), _bite_cur)
	if _bite_cur <= 0.0:
		bite_chomp()


func _physics_process(_delta: float) -> void:
	for r in _bite_rows.size():
		var side := -1.0 if r == 0 else 1.0
		for c: Array in _bite_rows[r]:
			var b: Variant = c[0]
			if is_instance_valid(b) and not b.is_queued_for_deletion() and not b.reflected:
				b.global_position = Vector2(_bite_c.x + side * maxf(_bite_cur - c[2], 0.0), c[1])


func bite_chomp() -> void:
	_bite_t = -1.0
	_pop_rows()
	Juice.hitstop(0.05)
	Juice.shake(0.5)
	Juice.kick(Vector2(-_bite_side, 0.0), 3.0)
	var spark := Juice.spawn(IMPACT, _bite_c.round())
	if spark:
		spark.z_index = -1
		spark.aim(Vector2(-_bite_side, 0.0), Color.WHITE)
	var d := Juice.spawn(DEBRIS, _bite_c) as CPUParticles2D
	if d:
		d.z_index = -1
		d.spread = 60.0
		d.burst(Vector2.UP, PackedColorArray(SEAM_DUST), 6)
	var t := create_tween()
	for step: Array in REBOUND:
		t.tween_callback(func() -> void: _rebound = step[0])
		if step[1] > 0.0:
			t.tween_interval(step[1])
	sfx("Chomp")
	_react(&"shout", 0.4)
	_plate.chomp()
	arena_react(&"thud")


func _pop_rows() -> void:
	for row: Array in _bite_rows:
		for c: Array in row:
			var b: Variant = c[0]
			if is_instance_valid(b) and not b.reflected:
				b.pop()
	_bite_rows.clear()


func bite_home() -> void:
	_bite_t = -1.0
	_pop_rows()
	var hop := 0.45 / tempo()
	_bite_tween = _step_hop(_body.position, Vector2.ZERO, hop, 0.0)
	_plate.home(_body.get_parent().global_position + JAW_MID, hop)


func bite_land() -> void:
	_soft_land = true
	_land_check()


func _land_check() -> void:
	if dead:
		_soft_land = false
		return
	if is_instance_valid(_player) and _player.global_position.distance_to(_body_hit.global_position) < LAND_CLEAR:
		return
	_soft_land = false
	_body_hit.set_deferred(&"disabled", false)


func bite_rehinge() -> void:
	_bite_on = false
	_bite_r = 0.0
	_plate.hide_plate()
	_muzzle(&"dust", _hinge, -PI / 2.0)


func _end_bite() -> void:
	if not _bite_on and not _plate.visible:
		return
	_bite_t = -1.0
	_pop_rows()
	if _bite_tween:
		_bite_tween.kill()
	_bite_on = false
	_bite_r = 0.0
	_rebound = 0.0
	_hop = 0.0
	_jaw.show()
	_plate.hide_plate()
	_flopping = false
	bite_land()


func front(on: bool) -> void:
	_turn_hop(1.0 if on else _facing, 1 if on else 0)


func _apply_front(on: bool) -> void:
	_front = on
	_upper.get_node(^"Key").visible = not on
	_spool.visible = not on
	_tongue.visible = not on
	_loose.visible = not on and phase >= 2
	_tangle.visible = not on and phase == 2
	if not on:
		_lick_want = [0.0, 0.0]
		_lick = [0.0, 0.0]


func grind(k: int) -> void:
	var side := 1.0
	if k == 0:
		side = 1.0 if _player.global_position.x >= _body.global_position.x else -1.0
	elif k <= _grinds.size():
		side = -_grinds[k - 1][1]
	if k == 0:
		_grinds.clear()
	_grinds.append([_player.global_position, side])
	_sparks.restart()
	_lick_want = [1.0 if side < 0.0 else 0.0, 1.0 if side > 0.0 else 0.0]


func _lick_pose(delta: float) -> void:
	for i in 2:
		var t := _licks[i]
		_lick[i] = move_toward(_lick[i], _lick_want[i], delta * tempo() / LICK_TIME)
		var e := ease(_lick[i], -2.0)
		t.visible = _front and _lick[i] > 0.0
		t.offset.x = roundf(lerpf(LICK_IN, LICK_OUT, e))
		var droop := snappedf(lerpf(LICK_DROOP[0], LICK_DROOP[1], e), 0.25)
		t.rotation = droop if i == 1 else -droop


func _lick_tip(side: float) -> Vector2:
	var t := _licks[1 if side > 0.0 else 0]
	var droop: float = LICK_DROOP[1] if side > 0.0 else -LICK_DROOP[1]
	var tip := Vector2(LICK_OUT + 11.0, 0.0) * t.scale
	return (t.get_parent() as Node2D).to_global(t.position + tip.rotated(droop))


func grind_roll(k: int) -> void:
	if k >= _grinds.size():
		return
	var g: Array = _grinds[k]
	var side: float = g[1]
	var from := _lick_tip(side)
	var to: Vector2 = (g[0] as Vector2).clamp(FLOOR.position + Vector2(12, 12), FLOOR.end - Vector2(12, 12))
	if from.distance_to(to) < 40.0:
		var d := from.direction_to(to) if to != from else Vector2(side, 0.0)
		to = from + d * 40.0
	var b := _bola(Bola.GROUND, from, from.direction_to(to), GROUND_SPEED, GROUND_STRAND)
	b.park_at = to
	b.spin_dir = side
	b.max_life = 6.0
	_fx.add_child(b)
	_puff_at(from, &"dust", Color.TRANSPARENT, from.direction_to(to).angle())
	if k == _grinds.size() - 1 and k >= 1 + 2 * _extra():
		_lick_want = [0.0, 0.0]


func grind_topple() -> void:
	_lick_want = [0.0, 0.0]
	for h in get_tree().get_nodes_in_group(&"chompers_hazard"):
		if h is Bola and h.attack_id == live_attack:
			h.topple()


func full_set() -> void:
	var f: FlossFrame = FRAME.instantiate()
	f.boss = self
	f.attack_id = live_attack
	f.target = _aim.clamp(FLOOR.position + Vector2.ONE * SET_MARGIN, FLOOR.end - Vector2.ONE * SET_MARGIN)
	f.size_max = 64.0 + 4.0 * tier
	f.tempo = tempo()
	var a := _tip.global_position.direction_to(f.target).angle()
	var from := _tip.global_position + Vector2.from_angle(a) * 6.0
	for i in 4:
		f.corners.append(_shoot(&"molar", 0.0, 0.0, from, {delay = 999.0}))
	_frame = f
	_fx.add_child(f)
	_puff_at(from, &"dust", Color.TRANSPARENT, a, -1)


func full_set_yank() -> void:
	if is_instance_valid(_frame):
		_frame.yank()


func intro_start() -> void:
	_facing = 1.0
	_apply_front(false)


func splash() -> void:
	_puff_at(GLASS_WATER, &"wet", FLOSS_TINT)
	_puff_at(GLASS_WATER + Vector2(3, -2), &"wet", Color.WHITE, -PI / 3.0)
	sfx("Splash")


func drips() -> void:
	for x in [-14.0, 12.0]:
		_puff_at(_body.global_position + Vector2(x, 20 + INTRO_DROP), &"wet", FLOSS_TINT, PI / 2.0)


func land_thud() -> void:
	Juice.shake(0.5)
	sfx("Thud")
	arena_react(&"thud")
	var d: Node2D = DUST_RING.instantiate()
	d.position = Vector2(0, 26 + INTRO_DROP)
	d.scale = Vector2(2, 2)
	_body.add_child(d)
	_body.move_child(d, _body.get_node(^"Shadow").get_index() + 1)


func hop_land() -> void:
	for x in [-14.0, 12.0]:
		_puff_at(_body.global_position + Vector2(x, 24), &"dust", Color.TRANSPARENT, 0.0 if x > 0.0 else PI)


func death_pop() -> void:
	var side := -1.0 if randf() < 0.5 else 1.0
	var c := _body.global_position + Vector2(side * randf_range(26, 30), randf_range(-14, 14))
	for i in 3:
		var a := (0.0 if side > 0.0 else PI) + randf_range(-1.0, 1.0)
		_puff_at(c + Vector2.from_angle(a) * 4.0, &"dust", TOOTH_TINT, a, -1)
	Juice.shake(0.3)


func countered_start() -> void:
	_wrap.visible = _wrap_next
	_wrap_next = false
	if phase == 2:
		var art: Node2D = _loose.get_node(^"Art")
		var t := create_tween()
		for st: Array in LOOSE_POP:
			t.tween_callback(func() -> void:
				art.position = Vector2(0, st[0])
				art.rotation = PI / 2.0 * st[1])
			t.tween_interval(STEP)
		t.tween_callback(func() -> void:
			art.position = Vector2.ZERO
			art.rotation = 0.0
			_loose_kick = 0.8
			sfx("Boing"))


func recoil() -> void:
	var away := -_body.global_position.direction_to(_player.global_position) if is_instance_valid(_player) \
		else Vector2.LEFT
	shove(away * 6.0, 0.15)


func wrap_off() -> void:
	_wrap.hide()


func form_fx() -> void:
	phase_beat()
	var c := _body.global_position + Vector2(0, -4)
	for o: Vector2 in [Vector2(-26, -2), Vector2(26, -6), Vector2(-14, 14), Vector2(16, 12)]:
		_puff_at(c + o, &"dust", TOOTH_TINT, o.angle(), -1 if o.y < 0.0 else 0)
	if phase >= 3:
		for o: Vector2 in [Vector2(-20, -12), Vector2(22, 4)]:
			_puff_at(c + o, &"wet", Color("f6757a"), o.angle(), -1 if o.y < 0.0 else 0)


func loosen() -> void:
	_loose_kick = 1.0
	_muzzle(&"dust", _loose, -PI / 2.0)


func teeth_fly() -> void:
	var t := create_tween()
	for i in 6:
		t.tween_callback(_tooth_prop.bind(_facing, 18.0 + 9.0 * i))
		t.tween_interval(0.03)


func death_tooth() -> void:
	_tooth_prop(_facing, randf_range(16.0, 40.0))


func _tooth_prop(side: float, dist: float) -> void:
	var p: Node2D = PROP.instantiate()
	var from := _mouth.global_position + Vector2(_facing * 6.0, 21)
	p.position = from
	_fx.add_child(p)
	var to := (from + Vector2(side * dist, randf_range(-8.0, 10.0))).clamp(FLOOR.position, FLOOR.end)
	var t := p.create_tween()
	for i in 6:
		t.tween_interval(STEP)
		t.tween_callback(func() -> void: p.position = from.lerp(to, ease(float(i + 1) / 6.0, 0.5)).round())
	sfx("Pop")


func topple(n: int) -> void:
	_topple = n


func _topple_pose() -> void:
	var st: Array = TOPPLE[clampi(_topple, 0, TOPPLE.size() - 1)]
	_pivot.scale = Vector2(_facing, 1.0)
	_pivot.rotation = -_facing * PI / 2.0 * float(st[0])
	_pivot.position = Vector2(0, st[1])
	_eye_mount.visible = int(st[0]) < 2
	_spool.visible = int(st[0]) < 2


func _far_side(at: Vector2) -> float:
	var away := _player.global_position.direction_to(at).angle() if is_instance_valid(_player) else 0.0
	for k: float in [0.0, 0.5, -0.5, 0.25, -0.25, 0.75, -0.75]:
		var a := away + k * PI
		if FLOOR.has_point(at + Vector2(0, 26) + Vector2.from_angle(a) * 60.0):
			return a
	return away


func dust() -> void:
	_dust_ring(10)
	Juice.shake(0.4)
	arena_react(&"thud")


func key_pop() -> void:
	var at := _key_art.global_transform * Vector2(-5.5, 0.5)
	_key_art.hide()
	if _remains:
		_remains.global_position = (at + Vector2(-_facing * 30.0, 26.0)).round()
		(_remains as Node2D).scale.x = _facing
	sfx("Pop")
	death_boom()
	var anim := _remains.get_node_or_null(^"Anim") as AnimationPlayer if _remains else null
	if anim:
		anim.advance(0.0)


func _puff_at(at: Vector2, kind: StringName, tint := Color.TRANSPARENT, angle := -PI / 2.0, z := 0) -> void:
	var look := Bullet.fx_for(kind)
	var m: Node2D = MUZZLE.instantiate()
	m.theme = look[0]
	m.tint = tint if tint.a > 0.0 else look[1]
	m.z_index = z
	_fx.add_child(m)
	m.global_position = at
	m.global_rotation = angle


func _on_phase(_p: int) -> void:
	get_tree().call_group(&"chompers_hazard", &"fizzle")


func _on_interrupt() -> void:
	var anim := String(_attack.current_animation)
	var cut := -1
	for p: int in unlocks:
		for a: StringName in unlocks[p]:
			if anim.begins_with(a):
				cut = _my_serial
	if is_instance_valid(_hand):
		_wrap_next = _hand.did_snap
	for h in get_tree().get_nodes_in_group(&"chompers_hazard"):
		if dead or h.get(&"attack_id") == cut:
			h.fizzle()
	_chip_timer.stop()
	_roll_left = 0.0
	_end_bite()
	_stop_turn()
	_apply_front(false)
	_sparks.emitting = false
	_spool_rate = 0.0
	_key_override = NAN
	_fold.hide()
	clear_floor()
	shove_home(0.2)
