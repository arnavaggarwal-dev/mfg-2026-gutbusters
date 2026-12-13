extends Boss

const BEAM := preload("res://scenes/bosses/old_sock/beam.tscn")
const FEET_Y := 26.0
const SPIN_FEET := Rect2(30, 70, 260, 98)
const SPIN_TIME := 2.2
const WALL_HOLD := 0.73
const BOMB_FUSE := 1.0
const BOMB_REACH := 84.0
const ORBIT := Vector2(34, 40)
const ORBIT_SPIN := 3.5
const ORBIT_GROW := 0.45
const BUBBLE_BRAKE := 1.4
const NEAR := 40.0
const FANS := [[0.0], [-28.0, 0.0, 28.0], [-32.0, 0.0, 32.0]]
const SWEEP := 12.0
const SPIN_RAMP := 0.2
const VIEWS := ["back", "up34", "side", "down34", "front"]
const VIEW_EDGES := [-62.0, -22.0, 22.0, 62.0]
const TURN := [["side", false], ["down34", false], ["front", false], ["down34", true], ["side", false],
	["up34", false], ["back", false], ["up34", true]]
const HOP_LIFT := 4.0
const MAX_LIFT := 30.0
const LOCK_HOLD := 0.75

@export var frame_list: Array = []
@export var anchors: Array = []

var _fresh := &""
var _orbit: Array = []
var _orbit_t := 0.0
var _orbit_angle := 0.0
var _fling_step := -1.0
var _fling_t := 0.0
var _spin_tween: Tween
var _spin_pts := PackedVector2Array()
var _drop_side := 1.0
var _last_drop := Vector2.ZERO
var _lean_at := Vector2.INF
var _aiming := false
var _aim_angle := 0.0
var _aim_spot := Vector2.ZERO
var _aim_off := 0.0
var _aim_tween: Tween
var _fan: Array = [0.0]
var _sweep := 0.0
var _wag := 0.0

var _facing := 1.0
var _tracking := false
var _keyed := 0
var _wrote := -1
var _over := ""
var _over_left := 0.0
var _after := ""
var _after_left := 0.0
var _lift := 0.0
var _index := {}
var _spinning := false
var _spin_i := 0

@onready var _worm: Worm = %Worm
@onready var _drop_timer: Timer = $DropTimer
@onready var _clods: CPUParticles2D = %WormClods
@onready var _worm_anim: AnimationPlayer = %WormAnim
@onready var _strand: Line2D = %Strand
@onready var _gaze: Marker2D = %Gaze
@onready var _rig: Node2D = %Visual.get_node(^"Rig")
@onready var _art: Sprite2D = _rig.get_node(^"Body/Art")
@onready var _head: Node2D = _rig.get_node(^"Body/Head")
@onready var _hurt_shape: CollisionShape2D = %Body.get_node(^"Hurtbox/Shape")
@onready var _hurt_x := _hurt_shape.position.x


func _ready() -> void:
	process_priority = 50
	for i in frame_list.size():
		_index[String(frame_list[i])] = i
	_attack.animation_started.connect(_on_clip_started)
	super()
	_draw_frame(0.0)


func _process(delta: float) -> void:
	super(delta)
	if not _orbit.is_empty():
		_step_orbit(delta)
	if _aiming:
		_gaze.global_position = _aim_point()
	_draw_frame(delta)
	_lay_strand()
	_worm.behind_y = _body.global_position.y + FEET_Y


func _draw_frame(delta: float) -> void:
	if _art.frame != _wrote:
		_keyed = _art.frame
	if delta > 0.0:
		_tick_over(delta)
	var want := String(frame_list[_keyed])
	if _over != "":
		want = _over
	elif _tracking:
		want = _toward(want)
	var idx: int = _index.get(want, _keyed)
	_art.frame = idx
	_wrote = idx
	_rig.transform = Transform2D(0.0, Vector2(_facing, 1.0), 0.0, Vector2(0.0, FEET_Y - _lift))
	var a: Array = anchors[idx]
	var eye: Vector2 = a[0]
	if _face:
		_face.visible = eye.x < 900.0
		if _face.visible:
			_head.position = eye
	var m: Vector2 = a[1]
	_mouth.position = _rig.position + Vector2(m.x * _facing, m.y)
	_hurt_shape.position.x = _hurt_x * _facing


func _show(frame: String, seconds: float, then := "", then_s := 0.0) -> void:
	_over = frame
	_over_left = seconds
	_after = then
	_after_left = then_s


func _tick_over(delta: float) -> void:
	if _over == "" or _spinning:
		return
	_over_left -= delta
	if _over_left > 0.0:
		return
	_over = _after
	_over_left = _after_left
	_after = ""
	_lift = 0.0
	if _over == "squat":
		_on_land()


func _toward(anim: String) -> String:
	var cut := anim.rfind("_")
	if cut < 0 or not VIEWS.has(anim.substr(cut + 1)):
		return anim
	var feet := _body.global_position + Vector2(0, FEET_Y)
	var from := feet + Vector2(_facing * 12.0, -32.0)
	var v := _aim_target() - from
	if absf(v.x) > 6.0:
		_facing = signf(v.x)
	var b := _view(v)
	if _wag != 0.0 and _aiming:
		var mid := _view(_aim_spot - from)
		if b == mid:
			var side := Vector2.from_angle(_aim_angle + deg_to_rad(_aim_off))
			var mid_dir := Vector2.from_angle(_aim_angle)
			var step := int(signf(side.y - mid_dir.y))
			if step == 0 or mid + step < 0 or mid + step >= VIEWS.size():
				step = -1 if mid == VIEWS.size() - 1 else 1
				if absf(side.x - mid_dir.x) > 0.01:
					_facing = signf(side.x - mid_dir.x)
			b = mid + step
	return anim.substr(0, cut + 1) + VIEWS[b]


func _view(v: Vector2) -> int:
	var deg := rad_to_deg(atan2(v.y, maxf(absf(v.x), 0.001)))
	var b := 0
	while b < VIEW_EDGES.size() and deg > VIEW_EDGES[b]:
		b += 1
	return b


func _aim_target() -> Vector2:
	if _aiming:
		return _aim_point()
	if _lean_at != Vector2.INF:
		return _lean_at
	return _player.global_position if is_instance_valid(_player) else _body.global_position + Vector2(40, 0)


func track(on: bool) -> void:
	_tracking = on


func turn() -> void:
	_facing = -_facing


func face_you() -> void:
	if not is_instance_valid(_player):
		return
	var dx := _player.global_position.x - _body.global_position.x
	if absf(dx) > 6.0:
		_facing = signf(dx)


func _on_clip_started(_clip: StringName) -> void:
	_tracking = false
	_wag = 0.0
	if not _spinning:
		_show("", 0.0)
		_lift = 0.0
	face_you()


func _mouth_height() -> float:
	return clampf(_rig.position.y - _mouth.position.y, 0.0, MAX_LIFT)


func _from_mouth(kind: StringName, angle: float, speed: float, fall: float, mods := {}) -> Bullet:
	var h := _mouth_height()
	var m := mods.duplicate()
	if h > 0.0:
		m["height"] = h
		m["height_fall"] = fall
	return _shoot(kind, angle, speed, _mouth.global_position + Vector2(0, h), m)


func route_crouch() -> void:
	if _busy_drawing():
		return
	face_you()
	_show("squat", 0.1)


func route_hop(air: float) -> void:
	if _busy_drawing():
		return
	_lift = HOP_LIFT
	_show("hop", air, "squat", 0.09)


func _busy_drawing() -> bool:
	return dead or _spinning or live_attack != -1 or _flopping or _attack.current_animation in [&"intro",
		&"countered", &"stagger", &"phase_2", &"phase_3", &"death"]


func _on_land() -> void:
	var m := _puff(&"dust", _body.global_position + Vector2(-_facing * 6.0, FEET_Y), PI if _facing > 0.0 else 0.0)
	m.z_index = -1


func face(mood: String) -> void:
	super(mood)
	if not _aiming and _lean_at == Vector2.INF:
		_look(Vector2.INF)


func glance(side: float) -> void:
	if _aiming or _lean_at != Vector2.INF:
		return
	_look(Vector2.INF if side == 0.0 else _body.global_position + Vector2(side * 80.0, 6.0))


func _look(at: Vector2) -> void:
	if not _face:
		return
	if at == Vector2.INF:
		_face.watch(_player)
	else:
		_gaze.global_position = at
		_face.watch(_gaze)


func _aim_point() -> Vector2:
	return _mouth.global_position + Vector2.from_angle(_aim_angle + deg_to_rad(_aim_off)) * 100.0


func _choose() -> StringName:
	if _fresh != &"":
		var f := _fresh
		_fresh = &""
		return f
	var pick := super()
	for i in 8:
		if pick != &"yarn_worm" or not _worm.busy():
			return pick
		pick = super()
	return signature


func _on_phase(p: int) -> void:
	_fresh = &"yarn_worm" if p == 2 else &"spin_cycle"
	_worm.stop()
	get_tree().call_group(&"stink_beam", &"cut")


func _on_interrupt() -> void:
	if _attack.current_animation == &"yarn_worm" or dead:
		_worm.stop()
	get_tree().call_group(&"stink_beam", &"cut")
	_clear_orbit()
	_drop_timer.stop()
	for t: Tween in [_spin_tween, _aim_tween]:
		if t:
			t.kill()
	_spin_tween = null
	_aim_tween = null
	_spinning = false
	_tracking = false
	_wag = 0.0
	_show("", 0.0)
	_lift = 0.0
	_aiming = false
	_lean_at = Vector2.INF
	_look(Vector2.INF)
	for n: CanvasItem in [%Fumes, %Foam]:
		n.hide()
	%SpinDust.emitting = false
	%Visual.get_node(^"Static").emitting = false
	_flopping = false
	if not dead:
		shove_home(0.3)
	_move.play()


func _puff(kind: StringName, at: Vector2, angle: float) -> Node2D:
	var m := _muzzle(kind, _fx as Node2D, angle)
	m.position = at
	if kind == &"lint":
		sfx("Pop")
	return m


func _floor_dust(n: int) -> void:
	var feet := _body.global_position + Vector2(0, FEET_Y)
	for i in n:
		var a := TAU * (i + 0.5) / n
		var m := _puff(&"dust", feet + Vector2(cos(a) * 18.0, sin(a) * 5.0), a)
		if sin(a) < 0.0:
			m.z_index = -1


func _pace() -> float:
	return (1.0 + 0.1 * (phase - 1)) * (1.0 + 0.08 * tier)


func stink_aim() -> void:
	_move.pause()
	_aiming = false
	_lean_at = Vector2.INF


func stink_lock() -> void:
	_aim_angle = _angle_to_player()
	_aim_spot = _player.global_position
	_aim_off = 0.0
	_aiming = true
	_look(_aim_point())
	stare(LOCK_HOLD / tempo())
	_fan = FANS[clampi(phase - 1, 0, FANS.size() - 1)]
	_sweep = 0.0
	if phase >= 3:
		_sweep = (SWEEP if rng.randf() < 0.5 else -SWEEP) / Beam.FIRE_TIME
	if _aim_tween:
		_aim_tween.kill()
	_aim_tween = null


func wag(side: float) -> void:
	if not _aiming or _fan.size() < 2:
		return
	_wag = side
	_aim_off = 0.0
	if side < 0.0:
		_aim_off = _fan[0]
	elif side > 0.0:
		_aim_off = _fan[_fan.size() - 1]
	elif _sweep != 0.0:
		_aim_off = -signf(_sweep) * 10.0
	_look(_aim_point())


func peeew() -> void:
	_wag = 0.0
	_aim_off = 0.0
	_aim_angle = _mouth.global_position.direction_to(_aim_spot).angle()
	for off: float in _fan:
		var b: Beam = BEAM.instantiate()
		b.anchor = _mouth
		b.sweep = _sweep
		b.tempo = tempo()
		b.attack_id = live_attack
		b.rotation = _aim_angle + deg_to_rad(off)
		b.position = _mouth.global_position
		b.faded.connect(_on_beam_faded)
		_fx.add_child(b)
	if _sweep != 0.0:
		_aim_tween = step_tween(self, ^"_aim_off", _sweep * Beam.FIRE_TIME, Beam.FIRE_TIME / tempo())
	Juice.kick(Vector2.from_angle(_aim_angle + PI), 2.0)


func _on_beam_faded(beam: Beam) -> void:
	if dead:
		return
	if get_tree().get_nodes_in_group(&"stink_beam").all(func(b: Beam) -> bool: return b.spent):
		_aiming = false
		_look(Vector2.INF)
		if not _flopping:
			_move.play()
	var along := Vector2.from_angle(beam.rotation)
	var spots := [45.0, 80.0, 115.0, 150.0] if phase < 2 else [55.0, 100.0]
	for d: float in spots:
		var at := beam.global_position + along * (d + rng.randf_range(-8.0, 8.0))
		if not Bullet.BOUNDS.grow(-6.0).has_point(at) or at.distance_to(_player.global_position) < NEAR:
			continue
		_puff(&"lint", at, beam.rotation)
		for side: float in [-1.0, 1.0]:
			var l := _shoot(&"lint", beam.rotation + side * deg_to_rad(70.0) + rng.randf_range(-0.2, 0.2),
				26.0 * rng.randf_range(0.85, 1.15), at, {wave_amp = 2.0, wave_hz = rng.randf_range(0.8, 1.3)})
			l.attack_id = beam.attack_id


func cough_bomb() -> void:
	var h := _mouth_height()
	var from := _mouth.global_position + Vector2(0, h)
	var to := _player.global_position
	var reach_px := clampf(from.distance_to(to) - 24.0, 30.0, BOMB_REACH)
	var v0 := 2.0 * reach_px / BOMB_FUSE
	var b := _from_mouth(&"lint_bomb", 0.0, 0.0, reach_px, {
		burst_count = 8 + 2 * phase, burst_speed = 34.0 * _pace()})
	b.velocity = from.direction_to(to) * v0
	b.accel = -v0 / BOMB_FUSE
	_muzzle(&"dust", null, from.direction_to(to).angle())
	Juice.shake(0.2)
	sfx("Gas")


func cling_start() -> void:
	_clear_orbit()
	for i in 4 + 2 * phase:
		var b := _shoot(&"toenail", 0.0, 0.0, _orbit_center())
		b.delay = 3600.0
		_orbit.append(b)
	_orbit_t = 0.0
	_orbit_angle = rng.randf() * TAU
	Juice.shake(0.15)


func cling_fling() -> void:
	_fling_step = 0.05 if phase >= 3 else 0.0
	_fling_t = 0.0
	Juice.shake(0.25)
	sfx("Whoosh")


func lunge_hop(px: float) -> void:
	_lift = 3.0
	_show("lunge", DRAW_STEP)
	var at := Vector2(_facing, 0.0)
	if is_instance_valid(_player):
		at = _body.global_position.direction_to(_player.global_position)
		if absf(at.x) > 0.1:
			_facing = signf(at.x)
	shove(at * px, 0.1)


func lunge_home() -> void:
	_lift = 2.0
	_show("hop", DRAW_STEP, "squat", DRAW_STEP)
	shove_home(0.2)


func _orbit_center() -> Vector2:
	return _body.global_position + Vector2(0, -2)


func _held(b) -> bool:
	return is_instance_valid(b) and not b.reflected and not b.is_queued_for_deletion()


func _step_orbit(delta: float) -> void:
	_orbit_t += delta
	_orbit_angle += ORBIT_SPIN * tempo() * delta
	var grow := minf(_orbit_t / ORBIT_GROW, 1.0)
	for i in _orbit.size():
		var b = _orbit[i]
		if not _held(b):
			continue
		var a := _orbit_angle + TAU * i / _orbit.size()
		var p := _orbit_center() + Vector2(cos(a) * ORBIT.x, sin(a) * ORBIT.y) * grow
		b.position = p
		b._base = p
		b._sprite.rotation = a + PI * 0.5
		b.z_index = -1 if sin(a) < 0.0 else 0
	if _fling_step < 0.0:
		return
	_fling_t -= delta
	while _fling_t <= 0.0:
		var b = _next_held()
		if b == null:
			_orbit.clear()
			_fling_step = -1.0
			return
		b.velocity = b.position.direction_to(_player.global_position) * 92.0 * _pace()
		b.delay = 0.0
		b.z_index = 0
		_fling_t += _fling_step


func _next_held():
	for i in _orbit.size():
		if _held(_orbit[i]):
			var b = _orbit[i]
			_orbit[i] = null
			return b
	return null


func _clear_orbit() -> void:
	for b in _orbit:
		if _held(b):
			b.pop()
	_orbit.clear()
	_fling_step = -1.0


func blow_bubble(nth: int) -> void:
	var count := 2 if (nth == 2 and phase >= 2) or (nth == 1 and phase >= 3) else 1
	var at := _mouth.global_position + Vector2(0, _mouth_height())
	var base := at.direction_to(_player.global_position).angle()
	var room := at.distance_to(_player.global_position) - 36.0
	for i in count:
		var off := 0.0 if count == 1 else (i - 0.5) * 0.9
		var reach_px := clampf(room * rng.randf_range(0.7, 1.0), 28.0, 80.0)
		var v0 := 2.0 * reach_px / BUBBLE_BRAKE
		var b := _from_mouth(&"bubble", 0.0, 0.0, reach_px, {wave_amp = 3.0, wave_hz = rng.randf_range(0.6, 0.9)})
		b.velocity = Vector2.from_angle(base + off + rng.randf_range(-0.25, 0.25)) * v0
		b.accel = -v0 / BUBBLE_BRAKE
	sfx("Splash")


func _on_worm_emerged(at: Vector2) -> void:
	_clods.global_position = at.round()
	_clods.restart()
	%WormRim.global_position = at.round()
	_worm_anim.stop()
	_worm_anim.play(&"emerge")


func worm_dig() -> void:
	_worm.dig(_hole_spot(), 3.5 + phase, 48.0 + 6.0 * phase)


func _hole_spot() -> Vector2:
	var me := _player.global_position
	var spot := me
	for i in 10:
		spot = me + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(50.0, 64.0)
		if Worm.FLOOR.grow(-8.0).has_point(spot) and spot.distance_to(_body.global_position) > 48.0:
			break
	return spot


func _lay_strand() -> void:
	var on := not dead and _worm.busy()
	_strand.visible = on
	if not on:
		return
	var heel: Vector2 = anchors[_wrote][2]
	var from := _rig.global_position + Vector2(heel.x * _facing, heel.y)
	var floor_at := _body.global_position + Vector2(-_facing * 10.0, FEET_Y - 1.0)
	_strand.points = PackedVector2Array([from.round(), floor_at.round(), _worm.tail().round()])


func spin_aim() -> void:
	_flopping = true
	_move.pause()
	var from := _body.global_position
	var lo := SPIN_FEET.position - Vector2(0, FEET_Y)
	var box := Rect2(lo, SPIN_FEET.size)
	var start := from.clamp(box.position, box.end)
	var dir := start.direction_to(_player.global_position).rotated(rng.randf_range(-0.12, 0.12))
	dir.x = signf(dir.x if dir.x != 0.0 else 1.0) * maxf(absf(dir.x), 0.3)
	dir.y = signf(dir.y if dir.y != 0.0 else 1.0) * maxf(absf(dir.y), 0.3)
	dir = dir.normalized()
	_spin_pts = _ricochet(start, dir, 3, box)
	_spin_pts[0] = from
	_spin_pts.append(from)
	_lean_at = _spin_pts[1] + Vector2(0, FEET_Y - 20.0)
	_look(_spin_pts[1])


func _ricochet(from: Vector2, dir: Vector2, bounces: int, box: Rect2) -> PackedVector2Array:
	var pts := PackedVector2Array([from])
	var p := from
	for i in bounces:
		var tx := INF
		var ty := INF
		if dir.x != 0.0:
			tx = ((box.end.x if dir.x > 0.0 else box.position.x) - p.x) / dir.x
		if dir.y != 0.0:
			ty = ((box.end.y if dir.y > 0.0 else box.position.y) - p.y) / dir.y
		p += dir * minf(tx, ty)
		pts.append(p)
		if tx < ty:
			dir.x = -dir.x
		else:
			dir.y = -dir.y
	return pts


func spin_launch() -> void:
	var pts := _spin_pts
	var total := 0.0
	for i in range(1, pts.size()):
		total += pts[i - 1].distance_to(pts[i])
	var t := 1.0 / tempo()
	if _spin_tween:
		_spin_tween.kill()
	_spin_tween = create_tween()
	for i in range(1, pts.size()):
		_spin_tween.tween_callback(_spin_go)
		_spin_tween.tween_method(_spin_leg.bind(pts[i - 1], pts[i]), 0.0, 1.0,
			SPIN_TIME * t * pts[i - 1].distance_to(pts[i]) / maxf(total, 1.0))
		if i < pts.size() - 1:
			_spin_tween.tween_callback(_spin_bounce.bind(pts[i], pts[i + 1]))
			_spin_tween.tween_interval(WALL_HOLD * t)
	_last_drop = _body.global_position
	_drop_timer.start()
	Juice.shake(0.3)


func _spin_leg(u: float, from: Vector2, to: Vector2) -> void:
	var top := 1.0 / (1.0 - SPIN_RAMP)
	var d := top * (u - SPIN_RAMP * 0.5)
	if u < SPIN_RAMP:
		d = top * u * u / (2.0 * SPIN_RAMP)
	elif u > 1.0 - SPIN_RAMP:
		d = 1.0 - top * (1.0 - u) * (1.0 - u) / (2.0 * SPIN_RAMP)
	_body.global_position = from.lerp(to, d)
	_step_spin()


func _step_spin() -> void:
	if not _spinning or not on_step:
		return
	_spin_i = (_spin_i + 1) % TURN.size()
	var step: Array = TURN[_spin_i]
	if step[1]:
		_facing = -_facing
	_over = "spin_" + String(step[0])


func _spin_go() -> void:
	_lean_at = Vector2.INF
	_look(Vector2.INF)
	face("rage")
	_spinning = true
	_spin_i = 0
	_over = "spin_side"


func _spin_bounce(at: Vector2, next: Vector2) -> void:
	_spinning = false
	_show("", 0.0)
	_lean_at = next + Vector2(0, FEET_Y - 20.0)
	face("lock")
	_look(next)
	var lo := SPIN_FEET.position.y - FEET_Y
	var skid := absf(at.y - lo) < 1.0
	var inward := at.direction_to(SPIN_FEET.get_center() - Vector2(0, FEET_Y))
	var feet := at + Vector2(0, FEET_Y)
	for i in 3:
		_shoot(&"toenail", inward.angle() + rng.randf_range(-0.9, 0.9), rng.randf_range(40.0, 55.0), at)
	_puff(&"toenail", at, inward.angle())
	if skid:
		_puff(&"dust", feet, inward.angle() + PI)
		Juice.shake(0.15)
	else:
		_show("squat", 0.12 / tempo())
		Juice.shake(0.35)
		Juice.kick(-inward, 3.0)
		_floor_dust(6)
		arena_react(&"thud")
	sfx("Whoosh")


func _on_drop_timer_timeout() -> void:
	var here := _body.global_position
	var dir := _last_drop.direction_to(here)
	_last_drop = here
	if dir == Vector2.ZERO:
		return
	_drop_side = -_drop_side
	_shoot(&"toenail", (dir.orthogonal() * _drop_side).angle() + rng.randf_range(-0.3, 0.3), 30.0, here)
	_puff(&"toenail", here, _last_shot[1])


func spin_land() -> void:
	_drop_timer.stop()
	if _spin_tween:
		_spin_tween.kill()
		_spin_tween = null
	_spinning = false
	_show("", 0.0)
	_body.position = Vector2.ZERO
	_lean_at = Vector2.INF
	_look(Vector2.INF)
	Juice.shake(0.35)
	Juice.kick(Vector2.DOWN, 2.0)
	_floor_dust(10)
	arena_react(&"thud")
	sfx("Thud")


func spin_end() -> void:
	if _spin_tween:
		_spin_tween.kill()
		_spin_tween = null
	_flopping = false
	_move.play()


func counter_shove() -> void:
	shove(Vector2(-_facing * 6.0, 0.0), 0.12)


func phase_pop(n: int) -> void:
	Juice.shake(0.3)
	if n > 0:
		burst_ring(n, 8.0)


func reveal() -> void:
	phase_beat()


func swap_beat() -> void:
	Juice.shake(0.3)


func death_land() -> void:
	_dust_ring(10)
	Juice.shake(0.3)
	arena_react(&"thud")
	sfx("Thud")


func cycle_done() -> void:
	death_boom()
	_muzzle(&"dust", null, -PI / 2.0)
	var bubbles := _body.get_node(^"DeathBubbles") as CPUParticles2D
	bubbles.global_position = _mouth.global_position
	bubbles.restart()
	sfx("Ding")
