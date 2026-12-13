extends Boss

const PIN := preload("res://scenes/rolling_pin.tscn")
const MORTAR := preload("res://scenes/lob.tscn")
const DUST := preload("res://scenes/fx/dust_ring.tscn")
const FLOUR := Color("ffffff")
const SAUCE := Color("e43b44")
const DUST_TINT := Color("c0cbdc")
const HAND_FIST := 1
const HAND_SLAP := 2
const HAND_FLAT := 3
const CROSS_PX := 4.0
const ARM_BEHIND := -1
var _crossed := {}
const FLOOR := Rect2(20, 30, 280, 138)
const FEET := Vector2(0, 38)
const GRAB_COIL := Vector2(30.0, 8.0)
const POUND_COIL := Vector2(6.0, -40.0)
const LADLE_BOWL := Vector2(0, -15)
const LOB_HEIGHT := 35.0
const LEGS_STAND := 0
const LEGS_STEP: Array[int] = [3, 4]
const HOP_LIFT := 2.0
const CLAP_GAP := 30.0
const CLAP_SPEED := 40.0
const SKIPS: Array[float] = [34.0, 22.0]
const SKIP_FAN := 26.0
const NOODLE_SPEED := 70.0
const NOODLE_AMP := 8.0
const NOODLE_HZ := 1.5
const NOODLES := 8
const LANE_STEP_DEG := 22.0
const FORK_TURN := 14.0
const AIM_REACH := 0.35
const FORK_REACH := 0.15
const FORK_LEAN := 16.0
const RANG_PULL := 130.0
const RANG_CURL := 0.5
const RANG_SPREAD_DEG := 30.0
const SWEEP_TIME := 0.8
const SWEEP_HALF := 70.0
const SWEEP_MIN := 30.0
const SWEEP_FEEL := Vector2(1200.0, 0.6)
const KNEAD_CLEAR := Vector2(60.0, 54.0)
const KNEAD_PAST := 24.0
const KNEAD_REACH := Vector2(60.0, 120.0)
const KNEAD_SIDE := 9.0
const KNEAD_SQUEEZE := 65.0
const KNEAD_COIL := Vector2(0.85, 0.6)
var _clap: Array[Vector2] = []
var _clap_left := 0
var _kneading := false
var _march := Vector2.DOWN
var _spots: Array[Vector2] = []
var _pounded := 0
var _aim := Vector2.ZERO
var _lane_dirs: Array[Vector2] = []
var _lane_from := Vector2.ZERO
var _noodles_left := 0
var _slices: Array[Array] = []
var _sweeps: Array[Dictionary] = []
var _feel := {}
enum { FORK_UP, FORK_YOU, FORK_AIM }
var _fork_at := FORK_UP

@onready var _left: Arm = %ArmL
@onready var _right: Arm = %ArmR
@onready var _pot: Node2D = %Pot
@onready var _fork: Node2D = %Fork
@onready var _dough: Node2D = %Dough
@onready var _prints: Array[Sprite2D] = [%Print1, %Print2, %Print3, %Print4]
@onready var _noodle_timer: Timer = $NoodleTimer
@onready var _hands := [[_left, %IKHandL], [_right, %IKHandR]]
@onready var _rig: Node2D = _visual.get_node(^"Rig")
@onready var _rig_rest := _rig.position
@onready var _legs: Sprite2D = _rig.get_node(^"Root/Legs/Art")
@onready var _pin_held: Sprite2D = %PinHeld
var _foot := 0
var _hand_hold := {}
var _fork_jerk := false
@onready var _floor_toque: Sprite2D = %FloorToque


func _process(delta: float) -> void:
	super(delta)
	for pair: Array in _hands:
		var arm: Arm = pair[0]
		var at: Vector2 = pair[1].global_position
		if arm == _right and _fork_at == FORK_AIM:
			var pose: Vector2 = _reach["HandR"][1].global_position
			at = pose + (_aim - pose).limit_length(FORK_LEAN)
			if _fork_jerk:
				at -= pose.direction_to(_aim)
		arm.rest = arm.to_local(at)
		_tuck(arm)
	_fork_jerk = false
	if _pin_held.visible:
		var l: Vector2 = (_left.get_node(^"Hand") as Node2D).global_position
		var r: Vector2 = (_right.get_node(^"Hand") as Node2D).global_position
		_pin_held.global_position = ((l + r) * 0.5).round()
	for spr: Sprite2D in _hand_hold.keys():
		_hand_hold[spr][1] -= delta
		if _hand_hold[spr][1] <= 0.0:
			if is_instance_valid(spr) and spr.frame in [HAND_SLAP, HAND_FLAT]:
				spr.frame = _hand_hold[spr][0]
			_hand_hold.erase(spr)
	var turn := 0.0
	if _fork_at != FORK_UP:
		var at := _player.global_position if _fork_at == FORK_YOU else _aim
		turn = _fork.global_position.direction_to(at).angle() + PI / 2.0
	_fork.rotation = lerp_angle(_fork.rotation, turn, 1.0 - exp(-FORK_TURN * delta))


func _tuck(arm: Arm) -> void:
	var spr := arm.get_node(^"Hand/Squash/Sprite") as Sprite2D
	if not arm.busy and spr.frame == 0:
		spr.frame = HAND_FIST
	var mid := _body.global_position.x
	var side := signf(arm.global_position.x - mid)
	var crossed := arm.busy and ((arm.get_node(^"Hand") as Node2D).global_position.x - mid) * side < -CROSS_PX
	if crossed and not _crossed.has(arm):
		_crossed[arm] = arm.z_index
		arm.z_index = ARM_BEHIND
	elif not crossed and _crossed.has(arm):
		arm.z_index = _crossed[arm]
		_crossed.erase(arm)


func route_hop(air: float) -> void:
	if live_attack >= 0 or dead:
		return
	_legs.frame = LEGS_STEP[_foot]
	_rig.position = _rig_rest + Vector2(0.0, -HOP_LIFT)
	$StepTimer.start(maxf(air, 0.05))


func _on_step_timer_timeout() -> void:
	_rig.position = _rig_rest
	if live_attack >= 0 or dead:
		return
	_legs.frame = LEGS_STAND
	var side := -1.0 if _foot == 0 else 1.0
	_foot = 1 - _foot
	_puff_at(_body.global_position + Vector2(side * 12.0, FEET.y), &"dust", DUST_TINT, 0.0 if side > 0.0 else PI,
		0.1, get_tree().get_first_node_in_group(&"trails_layer"))
	sfx("Step")


func _physics_process(delta: float) -> void:
	for s in _slices.duplicate():
		s[1] -= delta
		var b = s[0]
		var live: bool = is_instance_valid(b) and not b.is_queued_for_deletion() and not b.reflected
		if live and s[1] > 0:
			continue
		_slices.erase(s)
		if live:
			b.pop()


func grab() -> void:
	_kneading = false
	var gap := CLAP_GAP - 3.0 * (phase - 1)
	var across := _body.global_position.direction_to(_player.global_position).orthogonal() * gap
	var room := FLOOR.grow_individual(-absf(across.x), -absf(across.y), -absf(across.x), -absf(across.y))
	var at := _player.global_position.clamp(room.position, room.end)
	_clap = [at - across, at + across]
	if _clap[0].x > _clap[1].x:
		_clap.reverse()
	_clap_left = 0
	for i in 2:
		var arm: Arm = _left if i == 0 else _right
		if not arm.busy:
			arm.punch(_clap[i], 0.7, 0.8, Vector2(GRAB_COIL.x * (-1.0 if arm == _left else 1.0), GRAB_COIL.y))
			_clap_left += 1


func _clap_landed(at: Vector2) -> void:
	var to := _clap[1] if at.distance_squared_to(_clap[0]) < at.distance_squared_to(_clap[1]) else _clap[0]
	var a := (to - at).angle()
	_shoot(&"sauce", 0.0, 0.0, at)
	_puff_at(at, &"wet", SAUCE)
	_hand_frame(at, HAND_SLAP, 0.066)
	var ring := Juice.spawn(DUST, at, &"trails_layer")
	if ring:
		ring.modulate = SAUCE
	sfx("Splat")
	for i in 1 + phase:
		_shoot(&"chunk", a, CLAP_SPEED + 10.0 * i, at)
	_clap_left -= 1
	if _clap_left <= 0:
		Juice.shake(0.3)
		Juice.kick(Vector2.from_angle(a), 2.0)
		arena_react(&"thud")
		sfx("Bonk")


func _hand_frame(at: Vector2, frame: int, hold: float) -> void:
	var l: Vector2 = _left.get_node(^"Hand").global_position
	var r: Vector2 = _right.get_node(^"Hand").global_position
	var arm: Arm = _left if l.distance_squared_to(at) <= r.distance_squared_to(at) else _right
	var spr := arm.get_node(^"Hand/Squash/Sprite") as Sprite2D
	(arm.get_node(^"Hand/Ball") as Node2D).hide()
	if not _hand_hold.has(spr):
		_hand_hold[spr] = [spr.frame, hold]
	else:
		_hand_hold[spr][1] = hold
	spr.frame = frame


func _on_hand_landed(at: Vector2) -> void:
	if dead:
		return
	if _kneading:
		_pound_landed(at)
	else:
		_clap_landed(at)


func toss(i: int) -> void:
	if i >= 1 + phase:
		return
	var bowl: Vector2 = (_right.get_node(^"Hand") as Node2D).global_position + LADLE_BOWL
	var from := Vector2(bowl.x, _body.global_position.y + FEET.y)
	var to := _player.global_position
	var fan := SKIP_FAN * ceili(i / 2.0) * (1.0 if i % 2 else -1.0)
	var dir := from.direction_to(to).rotated(deg_to_rad(fan))
	var dist := maxf(from.distance_to(to) - SKIPS[0], 36.0) + (rng.randf_range(-14.0, 14.0) if i > 0 else 0.0)
	var m: Lob = MORTAR.instantiate()
	m.from = from
	m.position = _on_floor(from + dir * dist)
	m.flight = 0.95
	m.height = LOB_HEIGHT
	m.lift = from.y - bowl.y
	m.attack_id = live_attack
	var at := m.position
	var hops := PackedVector2Array()
	for skip in SKIPS:
		at += dir * skip
		if not FLOOR.has_point(at):
			break
		hops.append(at)
	m.hops = hops
	m.landed.connect(_crack.bind(dir, live_attack))
	_fx.add_child(m)
	sfx("Whoosh")


func _crack(at: Vector2, dir: Vector2, attack: int) -> void:
	if dead:
		return
	for s in [-0.45, 0.45]:
		_shoot(&"chunk", dir.angle() + s, 44.0, at).attack_id = attack


func noodle_track() -> void:
	_move.pause()
	reach("HandR", FORK_REACH)
	_fork_at = FORK_YOU


func noodle_lanes() -> void:
	reach("HandR", 0.0)
	_aim = _player.global_position
	_fork_at = FORK_AIM


func spaghetti() -> void:
	_lane_from = %Tip.global_position
	var n := 2 + phase
	var step := deg_to_rad(LANE_STEP_DEG)
	var base := _lane_from.direction_to(_aim).angle()
	if n % 2 == 0:
		base += step * (0.5 if rng.randf() < 0.5 else -0.5)
	_lane_dirs.clear()
	for i in n:
		_lane_dirs.append(Vector2.from_angle(base + (i - (n - 1) * 0.5) * step))
	_noodles_left = NOODLES
	_noodle_timer.start(0.13 / tempo())
	_on_noodle_timer_timeout()


func _on_noodle_timer_timeout() -> void:
	for dir in _lane_dirs:
		_shoot(&"noodle", dir.angle(), NOODLE_SPEED, _lane_from, {wave_amp = NOODLE_AMP, wave_hz = NOODLE_HZ})
	_fork_jerk = true
	_noodles_left -= 1
	if _noodles_left <= 0:
		_noodle_timer.stop()


func rang_track() -> void:
	_move.pause()
	reach("HandL", AIM_REACH)


func rang_aim() -> void:
	reach("HandL", 0.0)
	_aim = _player.global_position


func pizza() -> void:
	var from := _dough.global_position
	var n := 1 + phase
	var pull := RANG_PULL + 15.0 * (phase - 1)
	var base := from.direction_to(_aim).angle()
	var speed := sqrt(2.0 * pull * clampf(from.distance_to(_aim), 50.0, 130.0))
	var spread := deg_to_rad(RANG_SPREAD_DEG - 2.0 * n)
	var m := _speed_mult()
	for i in n:
		var off := i - (n - 1) * 0.5
		var a := base + off * spread
		var curl := RANG_CURL * signf(off)
		var b := _shoot(&"pizza", a, speed / m, from + Vector2.from_angle(a) * 3.0, {boomerang = pull, curve = curl})
		_slices.append([b, _rang_life(a, speed, curl, pull)])
	_prop_puff(_dough, get_tree().get_first_node_in_group(&"trails_layer"), 0.05)
	sfx("Whoosh")


func _rang_life(angle: float, speed: float, curl: float, pull: float) -> float:
	var v := Vector2.from_angle(angle) * speed
	var back := -v.normalized()
	var p := Vector2.ZERO
	var dt := 1.0 / Engine.physics_ticks_per_second
	for i in 240:
		v = v.rotated(curl * dt)
		v += back * pull * dt
		p += v * dt
		if p.dot(back) > 0.0:
			return (i + 1) * dt
	return 240 * dt


func backhand_aim() -> void:
	_move.pause()
	_sweeps.clear()
	var arm := _free_arm(_left if _player.global_position.x < _body.global_position.x else _right)
	if not arm:
		return
	var r := _add_sweep(arm, 0.0)
	if phase >= 3 and not _other(arm).busy:
		_add_sweep(_other(arm), 30.0 if r + 30.0 <= 116.0 else -30.0)


func _add_sweep(arm: Arm, shift: float) -> float:
	var at := arm.global_position
	var to := _player.global_position
	var r := clampf(at.distance_to(to) + shift, 40.0, 116.0)
	var mid := rad_to_deg(at.direction_to(to).angle())
	if mid < -90.0:
		mid += 360.0
	var way := 1.0 if arm == _left else -1.0
	_sweeps.append({arm = arm, from = _swing_end(at, r, mid, way), to = _swing_end(at, r, mid, -way), r = r})
	return r


func _swing_end(at: Vector2, r: float, mid: float, way: float) -> float:
	var room := FLOOR.grow(-6.0)
	var k := SWEEP_MIN
	while k < SWEEP_HALF and room.has_point(at + Vector2.from_angle(deg_to_rad(mid + way * (k + 2.0))) * r):
		k += 2.0
	return mid + way * k


func backhand() -> void:
	for s in _sweeps:
		var arm: Arm = s.arm
		if not _feel.has(arm):
			_feel[arm] = Vector2(arm.stiffness, arm.damping)
		arm.stiffness = SWEEP_FEEL.x
		arm.damping = SWEEP_FEEL.y
		arm.sweep(s.from, s.to, s.r, SWEEP_TIME)


func rolling_pin() -> void:
	var pin: RollingPin = PIN.instantiate()
	pin.back = phase >= 3
	pin.tempo = tempo()
	pin.attack_id = live_attack
	pin.position = Vector2(pin.position.x, _body.global_position.y + FEET.y + 6.0)
	_fx.add_child(pin)


func stomp() -> void:
	var feet := _body.global_position + FEET
	if dead or feet.distance_to(_player.global_position) < 40.0:
		return
	var aim := feet.direction_to(_player.global_position).angle()
	for i in 3:
		_shoot(&"chunk", aim + (i - 1) * 0.3 + rng.randf_range(-0.1, 0.1), rng.randf_range(36.0, 48.0), feet)
	_puff_at(feet, &"dust", DUST_TINT)
	sfx("Thud")


func knead_aim() -> void:
	_kneading = true
	_pounded = 0
	var from := _body.global_position
	var to := _player.global_position
	_march = from.direction_to(to)
	var start := minf(KNEAD_CLEAR.x / maxf(absf(_march.x), 0.01), KNEAD_CLEAR.y / maxf(absf(_march.y), 0.01))
	var span := clampf(from.distance_to(to) + KNEAD_PAST - start, KNEAD_REACH.x, KNEAD_REACH.y)
	var spots: Array[Vector2] = []
	var on_you := from.distance_to(to) < start
	if not on_you:
		for i in _prints.size():
			spots.append(from + _march * (start + span * i / 3.0))
	else:
		var you := _on_floor(to)
		if FLOOR.has_point(you + _march * KNEAD_REACH.x):
			for i in _prints.size():
				spots.append(you + _march * (KNEAD_REACH.x * i / 3.0))
		else:
			var dx := you.x - from.x
			var dir := signf(dx) if absf(dx) > 1.0 else (1.0 if you.x < FLOOR.get_center().x else -1.0)
			var first := maxf(KNEAD_CLEAR.x, absf(dx) + KNEAD_REACH.x / 3.0)
			if not FLOOR.has_point(Vector2(from.x + dir * (first + KNEAD_REACH.x * 2.0 / 3.0), you.y)):
				dir = -dir
				first = KNEAD_CLEAR.x
			_march = Vector2(dir, 0.0)
			spots.append(you)
			for i in range(1, _prints.size()):
				spots.append(Vector2(from.x + dir * (first + KNEAD_REACH.x * (i - 1) / 3.0), you.y))
	var side := _march.orthogonal() * KNEAD_SIDE
	_spots.clear()
	for i in _prints.size():
		var off := 0.0 if on_you and i == 0 else (1.0 if i % 2 else -1.0)
		_spots.append(_on_floor(spots[i] + side * off))


func pound(i: int) -> void:
	var arm := _free_arm(_right if i % 2 else _left)
	if arm:
		arm.punch(_spots[i], KNEAD_COIL.x if i == 0 else KNEAD_COIL.y, 0.25,
			Vector2(POUND_COIL.x * (-1.0 if arm == _left else 1.0), POUND_COIL.y))


func _pound_landed(at: Vector2) -> void:
	if _pounded < _prints.size():
		_prints[_pounded].global_position = at
		_prints[_pounded].show()
		_pounded += 1
	for s in [-1.0, 1.0]:
		_shoot(&"chunk", _march.angle() + s * deg_to_rad(KNEAD_SQUEEZE), 44.0, at)
	Juice.spawn(DUST, at, &"trails_layer")
	_puff_at(at, &"dust", FLOUR)
	_hand_frame(at, HAND_FLAT, 2.0 / 60.0)
	Juice.shake(0.25 if _pounded >= _prints.size() else 0.15)
	Juice.kick(Vector2.DOWN, 1.0)
	if _pounded >= _prints.size():
		arena_react(&"thud")
	sfx("Thud")


func hat_pop() -> void:
	Juice.shake(0.35)
	Juice.kick(Vector2.UP, 3.0)
	sfx("Pop")


func toque_down() -> void:
	var t := _visual.get_node(^"Toque") as Sprite2D
	_floor_toque.global_position = t.global_position.round()
	_floor_toque.offset = Vector2.ZERO
	_floor_toque.show()
	sfx("Thud")


func recoil() -> void:
	shove(_player.global_position.direction_to(_body.global_position) * 6.0, 0.15)


func fork_rest() -> void:
	_fork_at = FORK_UP


func clear_floor() -> void:
	_fork_at = FORK_UP
	for arm: Arm in _feel:
		arm.stiffness = _feel[arm].x
		arm.damping = _feel[arm].y
	_feel.clear()
	if not dead:
		_move.play()


func _on_phase(_p: int) -> void:
	get_tree().call_group(&"chef_hazard", &"fizzle")


func _on_interrupt() -> void:
	for p: Sprite2D in [_pot, _fork, _dough, %Ladle, _pin_held]:
		if p.is_visible_in_tree() and p.self_modulate.a > 0.0:
			_prop_puff(p, _fx)
	var cut := _my_serial if unlocks.values().any(func(a: Array) -> bool: return a.has(_attack.current_animation)) \
		else -1
	for h in get_tree().get_nodes_in_group(&"chef_hazard"):
		if dead or h.get(&"attack_id") == cut:
			h.fizzle()
	_noodle_timer.stop()
	for arm: Arm in [_left, _right]:
		var spr := arm.get_node(^"Hand/Squash/Sprite") as Sprite2D
		if spr.frame == HAND_FIST:
			spr.frame = 0
	_left.reset()
	_right.reset()
	for p in _prints:
		p.hide()
	clear_floor()
	shove_home(0.2)


func pot_down() -> void:
	_puff_at(_pot.global_position + Vector2(0, 9), &"dust", DUST_TINT, -PI / 2.0, 0.05,
		get_tree().get_first_node_in_group(&"trails_layer"))


func _prop_puff(p: Sprite2D, parent: Node = null, left_skip := 0.1) -> void:
	var size := p.texture.get_size() / Vector2(p.hframes, p.vframes)
	var along := Vector2(size.x / 4.0, 0.0) if size.x >= size.y else Vector2(0.0, size.y / 4.0)
	for k in [-1.0, 0.0, 1.0]:
		var mid: bool = k == 0.0
		var skip := (left_skip if parent else 0.1 if mid else 0.05) + randf() * 0.03
		var at := p.to_global(p.offset + along * k) + (Vector2(0, -2) if mid else Vector2.ZERO)
		_puff_at(at, &"dust", FLOUR, -PI / 2.0, skip, parent if parent else p)


func _puff_at(at: Vector2, kind: StringName, tint := Color.TRANSPARENT, angle := -PI / 2.0, skip := 0.0,
		parent: Node = null) -> void:
	var look := Bullet.fx_for(kind)
	var m: Node2D = MUZZLE.instantiate()
	m.theme = look[0]
	m.tint = tint if tint.a > 0.0 else look[1]
	(parent if parent else _fx).add_child(m)
	if parent and parent.is_in_group(&"trails_layer"):
		m.z_index = -1
	m.global_position = at
	m.global_rotation = angle + randf_range(-0.3, 0.3)
	(m.get_node(^"Puff") as Sprite2D).flip_v = randf() < 0.5
	if skip > 0.0:
		(m.get_node(^"Anim") as AnimationPlayer).advance(skip)


func _speed_mult() -> float:
	return (1.0 + 0.1 * (phase - 1)) * (1.0 + 0.08 * tier)


func _on_floor(p: Vector2) -> Vector2:
	return p.clamp(FLOOR.position, FLOOR.end)


func _free_arm(arm: Arm) -> Arm:
	if not arm.busy:
		return arm
	return null if _other(arm).busy else _other(arm)


func _other(arm: Arm) -> Arm:
	return _right if arm == _left else _left
