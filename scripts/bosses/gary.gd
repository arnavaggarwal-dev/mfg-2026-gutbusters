extends Boss

const VENT := preload("res://scenes/eruption.tscn")
const GAS_WAVE := preload("res://scenes/bosses/gary/gas_wave.tscn")
const SHOCK_WAVE := preload("res://scenes/bosses/gary/shock_wave.tscn")
const DEBRIS := preload("res://scenes/fx/debris.tscn")
const TURF: Array[Color] = [Color("3e8948"), Color("265c42"), Color("733e39")]
const DEATH_Y := 70.0
const LAWN := Rect2(24, 36, 272, 128)
const FLOP_ZONE := Rect2(44, 70, 232, 92)
const FEET := Vector2(0, 28)
const FUSE_STEP := 22.0
const FUSE_BEAT := 0.08
const FLAME_LEAN := 0.12
const POINT_LEAN := 0.06
const POINT_FORE := 0.55
const POINT_ARM_OUT := 1.25
const LIDS := preload("res://assets/sprites/gary/rig/lids.png")
const LIDS_P2 := preload("res://assets/sprites/gary/rig/lids_p2.png")
const LIDS_RED := preload("res://assets/sprites/gary/rig/lids_red.png")
const RED_HEAD := 3
const HOP_LIFT := 4.0
const HOP_LEAN := 0.05
const GUT_FRONT := 0
const GUT_SQUASH := 3
const GUT_STRETCH := 4

var uncounterable: Array[StringName] = [&"flop"]
var flame_sweep := 0.0
var _sweep_a := 0.0
var _sweep_b := 0.0
var _spit_aim := 0.0
var _gaps := [0.0, 0.0]
var _flop_at := Vector2.ZERO
var _lean_tween: Tween
var _hop_tween: Tween
var _hop_side := 1.0
var _leak_turn := 0

@onready var _flame_timer: Timer = $FlameTimer
@onready var _flame: Node2D = %Flame
@onready var _fart: CPUParticles2D = %FartBurst
@onready var _leaks: Array[CPUParticles2D] = [%Leak, %Leak2, %Leak3]
@onready var _props: Array[CanvasItem] = [%ChiliProp]
@onready var _chin: Node2D = %Chin
@onready var _crater_anim: AnimationPlayer = $CraterAnim
@onready var _rig: Skeleton2D = _visual.get_node(^"Rig")
@onready var _rig_y := _rig.position.y
@onready var _head_art: Sprite2D = _rig.get_node(^"Belly/Head/Art")
@onready var _gut_art: Sprite2D = _rig.get_node(^"Belly/Gut/Art")
@onready var _lids: Sprite2D = %Face.get_node(^"Lids")
@onready var _arms := {"HandL": [_rig.get_node(^"Belly/ArmL"), _rig.get_node(^"Belly/ArmL/FistL")],
	"HandR": [_rig.get_node(^"Belly/ArmR"), _rig.get_node(^"Belly/ArmR/FistR")]}


func _process(delta: float) -> void:
	super(delta)
	_aim_arms()
	var lids: Texture2D = LIDS_RED if phase >= 3 or _head_art.frame == RED_HEAD else (LIDS_P2 if phase == 2 else LIDS)
	if _lids.texture != lids:
		_lids.texture = lids
	_lids.visible = not _face.hide_pupil_moods.has(String(_face.mood))


func _aim_arms() -> void:
	for hand: String in _arms:
		var w: float = _reach_now.get(hand, 0.0)
		if w <= 0.0 or not is_instance_valid(_player):
			continue
		var bones: Array = _arms[hand]
		var shoulder: Vector2 = bones[0].global_position
		var upper := shoulder.distance_to(bones[1].global_position)
		var lower := upper * 6.0 / 19.4
		var to := shoulder.direction_to(_player.global_position)
		var out := signf(shoulder.x - _body.global_position.x)
		var tip: Vector2
		if to.y > POINT_FORE:
			tip = _body.global_position + Vector2(out * 14.0, 2.0)
		else:
			var arm := to
			if to.x * out < sin(POINT_ARM_OUT):
				arm = Vector2(out * sin(POINT_ARM_OUT), cos(POINT_ARM_OUT))
			var elbow := shoulder + arm * upper
			tip = elbow + elbow.direction_to(_player.global_position) * lower
		var pair: Array = _reach[hand]
		pair[0].global_position = pair[1].global_position.lerp(tip, w)


func route_hop(air: float) -> void:
	if _flopping or dead or not String(_attack.current_animation).begins_with("idle"):
		return
	if _hop_tween:
		_hop_tween.kill()
	_hop_side = -_hop_side
	var up := maxf(air, DRAW_STEP * 2.0)
	_hop_tween = create_tween()
	_hop_tween.tween_callback(_hop_pose.bind(-HOP_LIFT, HOP_LEAN * _hop_side, GUT_STRETCH))
	_hop_tween.tween_interval(up * 0.5)
	_hop_tween.tween_callback(_hop_pose.bind(-HOP_LIFT * 0.5, HOP_LEAN * _hop_side, GUT_STRETCH))
	_hop_tween.tween_interval(up * 0.5)
	_hop_tween.tween_callback(_hop_pose.bind(1.0, 0.0, GUT_SQUASH))
	_hop_tween.tween_interval(DRAW_STEP * 2.0)
	_hop_tween.tween_callback(_hop_pose.bind(0.0, 0.0, GUT_FRONT))


func _hop_pose(y: float, lean: float, gut: int) -> void:
	_rig.position.y = _rig_y + roundf(y)
	_rig.rotation = lean
	if String(_attack.current_animation).begins_with("idle") and phase < 3:
		_gut_art.frame = gut


func _hop_stop() -> void:
	if _hop_tween:
		_hop_tween.kill()
	_rig.position.y = _rig_y
	_rig.rotation = 0.0


func _idle_anim() -> StringName:
	if phase <= 1 and _attack.has_animation(&"idle_alt") and _attack.current_animation != &"idle_alt" \
			and rng.randf() < 0.3:
		return &"idle_alt"
	return super()


func _angle_to_player() -> float:
	return (_mouth.global_position + Vector2(0, launch_height)).direction_to(_player.global_position).angle()


func point(weight: float) -> void:
	var side := 1.0 if _player.global_position.x >= _body.global_position.x else -1.0
	if weight <= 0.0:
		reach("HandL", 0.0)
		reach("HandR", 0.0)
	else:
		reach("HandR" if side > 0.0 else "HandL", weight)
	_lean(POINT_LEAN * side if weight > 0.0 else 0.0, 0.25)


func counter(id: int, at: Vector2) -> void:
	if StringName(_attack.current_animation) in uncounterable:
		return
	super(id, at)


func bean_spit(beat: int) -> void:
	var n := 3 + 2 * phase
	var step := deg_to_rad(44.0 + 12.0 * phase) / (n - 1)
	if beat == 0:
		_spit_aim = _angle_to_player()
	var base := _spit_aim + (step * 0.5 if beat == 1 else 0.0)
	for i in n:
		_shoot(&"bean", base + (i - (n - 1) * 0.5) * step, 80.0)
	_muzzle(&"", _chin)
	sfx("Gas")


func flame_aim() -> void:
	var half := deg_to_rad(_per_phase(PackedFloat32Array([30.0, 40.0, 48.0])))
	var aim := _angle_to_player()
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	_sweep_a = aim - half * side
	_sweep_b = aim + half * side
	_lean(FLAME_LEAN * cos(_sweep_a), 0.5)
	_flame.aim = (Vector2.from_angle(_sweep_a) + Vector2(0, -1.6)).angle()


func flame_start() -> void:
	_flame.start()
	_flame_timer.start(_per_phase(PackedFloat32Array([0.075, 0.06, 0.05])))
	_on_flame_timer_timeout()
	glow("fire", 0.0, "Route/Follow/Body/Visual/Rig/Belly/Head/Flame")
	sfx("Sizzle")


func flame_stop() -> void:
	_flame_timer.stop()
	_flame.stop()
	glow_off()
	_lean(0.0, 0.2)


func _on_flame_timer_timeout() -> void:
	if _attack.current_animation != &"flamethrower":
		_flame_timer.stop()
		_flame.stop()
		return
	var a := lerp_angle(_sweep_a, _sweep_b, flame_sweep)
	_lean(FLAME_LEAN * cos(a), 0.05)
	_flame.add(_shoot(&"bean", a + rng.randf_range(-0.05, 0.05), 105.0))


func _lean(to: float, time: float) -> void:
	if _lean_tween:
		_lean_tween.kill()
	_lean_tween = step_tween(_visual, ^"rotation", to, time / _attack.speed_scale)


func chili_eat() -> void:
	sfx("Chomp")
	Juice.shake(0.1)


func chili_hot() -> void:
	Juice.shake(0.25)
	sfx("Sizzle")


func chili_shot(beat: int) -> void:
	var aim := _angle_to_player()
	if beat == 0 or phase >= 3:
		_shoot(&"chili", aim, 44.0)
		if phase >= 2:
			for side: float in [-1.0, 1.0]:
				_shoot(&"bean", aim + side * deg_to_rad(26.0), 70.0)
		Juice.shake(0.2)
		sfx("Sizzle")
	else:
		for i in 3:
			_shoot(&"bean", aim + deg_to_rad(16.0) * (i - 1), 74.0)
		sfx("Gas")
	_muzzle(&"", _chin)


func rumble() -> void:
	Juice.shake(0.3)
	sfx("Buzz")


func braaap_aim(beat: int) -> void:
	var from := _body.global_position + Vector2(0, 22)
	var to_you := from.direction_to(_player.global_position).angle()
	var swing := rng.randf_range(35.0, 55.0) if beat == 0 else rng.randf_range(60.0, 80.0)
	_gaps[beat] = (to_you if beat == 0 else _gaps[0]) + deg_to_rad(swing) * (1.0 if rng.randf() < 0.5 else -1.0)


func leak(beat: int) -> void:
	if beat == 1 and phase < 3:
		return
	var squirt := _leaks[_leak_turn]
	_leak_turn = (_leak_turn + 1) % _leaks.size()
	squirt.position = Vector2(0, 14)
	squirt.direction = Vector2.from_angle(_gaps[beat])
	squirt.restart()
	sfx("Splash")


func braaap(beat: int) -> void:
	var from := _body.global_position + Vector2(0, 22)
	if beat == 0 or phase >= 3:
		var w: Node2D = GAS_WAVE.instantiate()
		w.position = from
		w.gap_at = _gaps[beat]
		_fx.add_child(w)
		w.launch()
	_fart.restart()
	Juice.shake(0.35)
	Juice.kick(Vector2.DOWN, 2.0)
	sfx("Gas")
	var aim := from.direction_to(_player.global_position).angle()
	for i in 2 + beat:
		_shoot(&"puff", aim + deg_to_rad(rng.randf_range(-40.0, 40.0)), rng.randf_range(30.0, 40.0), from,
			{wave_amp = 3.0, wave_hz = 1.2})
	_muzzle(&"puff", %Butt, aim, 0.0, true)
	_ring_puffs(8, Vector2(22, 6), Color("63c74d"), -7)


func vents() -> void:
	Juice.hitstop(0.05)
	Juice.kick(Vector2.DOWN, 2.0)
	Juice.shake(0.35)
	sfx("Buzz")
	var feet := _body.global_position + FEET
	var you := _player.global_position + Vector2(0, 3)
	var aim := feet.direction_to(you).angle()
	_fuse(feet, aim, feet.distance_to(you), 0.0)
	if phase >= 3:
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		_fuse(feet, aim + side * deg_to_rad(rng.randf_range(30.0, 40.0)), 24.0, 0.12)
	_dust_ring(10)
	_chunks(feet, TURF, 8, 80.0)
	arena_react(&"thud")


func _fuse(from: Vector2, angle: float, on: float, delay: float) -> void:
	var dir := Vector2.from_angle(angle)
	var d := 24.0 + fposmod(on - 24.0, FUSE_STEP)
	for k in 9:
		var at := from + dir * (d + FUSE_STEP * k)
		if not LAWN.has_point(at):
			break
		var v: Eruption = VENT.instantiate()
		v.burst_count = 2
		v.burst_dir = dir.orthogonal()
		v.burst_speed = 46.0 * (1.0 + 0.1 * (phase - 1))
		v.wait = delay + FUSE_BEAT * k
		v.attack_id = live_attack
		v.position = at
		_fx.add_child(v)


func flop_up() -> void:
	_flopping = true
	_move.pause()
	_flop_at = _player.global_position.clamp(FLOP_ZONE.position, FLOP_ZONE.end)
	_tween_body().tween_property(_body, ^"global_position", _flop_at - FEET, 0.9 / _attack.speed_scale) \
		.set_trans(Tween.TRANS_SINE)
	sfx("Whoosh")


func flop_slam() -> void:
	Juice.hitstop(0.06)
	Juice.shake(0.6)
	Juice.kick(Vector2.DOWN, 3.0)
	sfx("Thud")
	_dust_ring(12)
	_chunks(_flop_at, TURF, 10, 70.0)
	%Crater.global_position = _flop_at.round()
	_crater_anim.stop()
	_crater_anim.play(&"crater")
	arena_react(&"thud")


func flop_ring(beat: int) -> void:
	Juice.shake(0.3)
	if beat == 0:
		_shockwave(_flop_at, 82.0, 100.0)
	else:
		_shockwave(_flop_at, 58.0, 84.0)


func flop_spit() -> void:
	var n := 2 + phase
	var step := deg_to_rad(60.0) / (n - 1)
	var aim := _angle_to_player()
	for i in n:
		_shoot(&"bean", aim + (i - (n - 1) * 0.5) * step, 66.0)
	_muzzle(&"", _chin)
	sfx("Gas")


func flop_back() -> void:
	_tween_body().tween_property(_body, ^"position", Vector2.ZERO, 0.8 / _attack.speed_scale) \
		.set_trans(Tween.TRANS_SINE)


func flop_done() -> void:
	_flopping = false
	_move.play()


func _dust_ring(n: int) -> void:
	var k := roundi(n * 0.5)
	for i in k:
		var a := TAU * (i + 0.25) / k
		var m := _muzzle(&"dust", _fx, a)
		m.global_position = _body.global_position + Vector2.from_angle(a) * Vector2(24, 7) + Vector2(0, 27)
		if sin(a) < 0.0:
			m.z_index = -1


func _ring_puffs(n: int, radius: Vector2, tint: Color, z: int) -> void:
	var feet := _body.global_position + FEET
	for i in n:
		var a := TAU * (i + 0.5) / n
		var m: Node2D = MUZZLE.instantiate()
		m.theme = &"dust"
		m.tint = tint
		m.z_index = z
		_fx.add_child(m)
		m.global_position = (feet + Vector2.from_angle(a) * radius).round()
		m.global_rotation = a


func _chunks(at: Vector2, colors: Array[Color], count: int, spread: float, z := -1, speed := Vector2(30, 70)) -> void:
	var d := Juice.spawn(DEBRIS, at) as CPUParticles2D
	if not d:
		return
	d.z_index = z
	d.spread = spread
	d.initial_velocity_min = speed.x
	d.initial_velocity_max = speed.y
	d.burst(Vector2.UP, PackedColorArray(colors), count)


func _shockwave(at: Vector2, speed: float, reach_px: float) -> void:
	var w: Node2D = SHOCK_WAVE.instantiate()
	w.position = at
	w.speed = speed
	w.reach = reach_px
	_fx.add_child(w)
	w.launch()


func phase_fx() -> void:
	if _attack.current_animation == &"phase_3":
		burst_theme = &"dust"
		burst_tint = Color("ffffff")
	elif _attack.current_animation == &"phase_2":
		burst_theme = &"gas"
		burst_tint = Color("63c74d")
	phase_beat()
	burst_ring(4, 14.0)


func recoil() -> void:
	var away := _player.global_position.direction_to(_body.global_position) if is_instance_valid(_player) \
		else Vector2.UP
	shove(away * 8.0, 0.12)
	for i in 3:
		for x: float in [-10.0, 10.0]:
			var m := _muzzle(&"dust", _fx, (-away).angle())
			m.global_position = (_body.global_position + Vector2(x, FEET.y) + away * 3.0 * i).round()
			m.z_index = -1
	sfx("Step")


func death_settle() -> void:
	_hop_stop()
	burst_theme = &"gas"
	burst_tint = Color("63c74d")
	var from := _body.position.y
	var to := from + maxf(DEATH_Y - _body.global_position.y, 0.0)
	_tween_body().tween_method(func(v: float) -> void: _body.position.y = roundf(v), from, to, 1.0) \
		.set_trans(Tween.TRANS_SINE)


func death_burst() -> void:
	death_boom()
	_fart.restart()
	_chunks(_body.global_position + FEET, TURF, 8, 50.0)


func death_leak() -> void:
	var squirt := _leaks[_leak_turn]
	_leak_turn = (_leak_turn + 1) % _leaks.size()
	squirt.position = (_visual.position + Vector2(0, 22)).round()
	squirt.direction = Vector2.from_angle(PI * 0.5 + 0.6 * _hop_side)
	_hop_side = -_hop_side
	squirt.restart()
	sfx("Splash")


func phase_fart() -> void:
	_fart.restart()
	Juice.shake(0.4)
	sfx("Gas")


func _on_phase(p: int) -> void:
	burst_theme = &"gas" if p == 2 else &"dust"
	burst_tint = Color("63c74d") if p == 2 else Color("ffffff")
	%GasAura.emitting = p == 2
	if p == 2:
		_aura.emitting = false
	_hold_route(true)
	if p >= 3:
		_route_scale = 1.4


func _on_interrupt() -> void:
	_hop_stop()
	_flame_timer.stop()
	_flame.stop()
	create_tween().tween_property(_flame, ^"pilot", 0.0, 0.1)
	_lean(0.0, 0.12)
	shove_home(0.2)
	%SlamShape.set_deferred(&"disabled", true)
	%ChiliSteam.emitting = false
	for squirt in _leaks:
		squirt.emitting = false
	for n in _props:
		n.hide()
	get_tree().call_group(&"gary_hazard", &"fizzle")
