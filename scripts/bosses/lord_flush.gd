extends Boss

const ROLL_SPOTS: Array[Vector2] = [Vector2(-9.5, -3.5), Vector2(0.5, -4.5), Vector2(10.5, -3.5)]
const FEET := Vector2(0, 27)
const FLUSH_AREA := Rect2(48, 74, 224, 92)
const WALL_ROWS: Array[float] = [-10.0, 0.0, 10.0]
const WALL_LINES: Array[int] = [3, 2, 2]
const SWIRL_ACCEL := 45.0
const ROW_GAP := 24.0
const LEAN := Vector2(3.0, 1.0)
const ROWS: Array[StringName] = [&"rest", &"crouch", &"deep", &"stretch", &"lean_r", &"lean_l", &"swell",
	&"side_r", &"back", &"side_l"]
const ROW_PARTS := {^"Route/Follow/Body/Visual/Rig/Base/Art:frame": 1,
	^"Route/Follow/Body/Visual/Rig/Base/Bowl/Art:frame": 2,
	^"Route/Follow/Body/Visual/Rig/Base/Bowl/Water/Art:frame": 3}
const TANK_POS := ^"Route/Follow/Body/Visual/Rig/Base/Bowl/Tank:position"
const R_CROUCH := 1
const R_STRETCH := 3
const R_LEAN_R := 4
const R_LEAN_L := 5
const HOP_LIFT := 3.0
const HOP_LAND := 0.1
const LID := {&"idle": 0, &"angry": 1, &"effort": 0, &"smug": 1, &"worried": 0, &"rage": 2, &"hurt": 2,
	&"laugh": 2, &"dizzy": 2, &"dead": 2, &"shout": 2, &"glare": 1, &"spin": 2, &"hmph": 0}
const FLAP := {&"laugh": 6.0, &"rage": 4.0, &"spin": 3.0}
const R_TURN := 7
const ARM_FRONT := 11
const ARM_BEHIND := -1
const ARM_HOME := 14.0
const ROYAL_UP := Vector2(5, -13)
const ROYAL_DAMPING := 1.0
const ROYAL_SLAM := Vector2(9, 20)
const RIM := Vector2(22, 8)
const DROP_HEIGHT := 10.0
const SWIRL_FALL := 20.0
const TP_FALL := 40.0
const SPLASH := &"bubble"
const LAND_SPLASH := Vector2(14, 0)
const GEYSERS: Array[Vector2] = [Vector2(-0.5, -10), Vector2(0.25, 5), Vector2(0.0, 0), Vector2(-0.25, -5),
	Vector2(0.5, 10)]

@onready var _left: Arm = %PlungerL
@onready var _right: Arm = %PlungerR
@onready var _drip: CPUParticles2D = %Drip
@onready var _whirl_to: AnimatedSprite2D = %WhirlTo
@onready var _splash: Area2D = %Splash
@onready var _banks: Array[Node2D] = [$Props/PipesL as Node2D, $Props/PipesR as Node2D]
@onready var _cannons: Node2D = $Props/Cannons
@onready var _swirl_timer: Timer = $SwirlTimer
@onready var _jaw: Sprite2D = $Route/Follow/Body/Visual/Rig/Base/Bowl/Jaw/Art
@onready var _base: Sprite2D = $Route/Follow/Body/Visual/Rig/Base/Art
@onready var _tank: Node2D = $Route/Follow/Body/Visual/Rig/Base/Bowl/Tank
@onready var _rig: Node2D = $Route/Follow/Body/Visual/Rig
@onready var _rig_home: Vector2 = _rig.position
@onready var _puddle: Sprite2D = %Puddle
@onready var _duck_timer: Timer = $DuckTimer
@onready var _rolls: Sprite2D = $Route/Follow/Body/Visual/Rig/Base/Bowl/Tank/Rolls/Art
@onready var _squirts: Array[CPUParticles2D] = [$Props/JetL as CPUParticles2D, $Props/JetR as CPUParticles2D]
@onready var _splats: Array[Sprite2D] = [$Props/SplatL as Sprite2D, $Props/SplatR as Sprite2D]

var _cups: Array[Vector2] = [Vector2.INF, Vector2.INF]
var _late: Array[bool] = [false, false]
var _jet_side: Array[float] = [1.0, 1.0]
var _jets: Array[int] = [0, 0]
var _swirl := {}
var _swirl_angle := 0.0
var _tp_from := Vector2.ZERO
var _tp_dirs: Array[Vector2] = []
var _walls: Array[Node2D] = []
var _cork := 0
var _live: Array[Node2D] = []
var _aiming := false
var _dest := Vector2.ZERO
var _away := false
var _fx_rng := RandomNumberGenerator.new()
@export var head_d: PackedVector2Array
var _mirror := false
var _hop := -1.0
var _hop_air := 0.0
var _rows_on := false
var _lid := 0
var _tp_to: Array[Vector2] = []
var _ducks: Array[Array] = []
var _rests: Array[Vector2] = []
var _damping := 0.45


func _ready() -> void:
	super()
	_rests = [_left.rest, _right.rest]
	_damping = _right.damping


func _physics_process(_delta: float) -> void:
	if _aiming:
		for c in _live:
			_aim_cannon(c)


func _process(delta: float) -> void:
	super(delta)
	_rows(delta)
	var m: StringName = _face.mood if _face else &"idle"
	var want: int = LID.get(m, 0)
	if FLAP.has(m) and fmod(Time.get_ticks_msec() / 1000.0 * FLAP[m], 1.0) < 0.5:
		want = 1
	if _base.frame >= R_TURN:
		want = 0
	if on_step:
		_lid = clampi(_lid + signi(want - _lid), 0, 2)
	if _base.frame >= R_TURN:
		_lid = 0
	_jaw.frame = _base.frame * 3 + _lid
	for arm: Arm in [_left, _right]:
		arm.z_index = ARM_BEHIND if _arm_out(arm) else ARM_FRONT


func _arm_out(arm: Arm) -> bool:
	match arm._state:
		Arm.REST, Arm.WINDUP:
			return false
		Arm.RETRACT:
			var hand: Node2D = arm.get_node(^"Hand")
			return hand.global_position.distance_to(arm.to_global(arm.rest)) > ARM_HOME
	return true


func _rows(delta: float) -> void:
	var row := -1
	if _hop >= 0.0 and not String(_attack.current_animation).begins_with("idle"):
		_hop = -1.0
	if _hop >= 0.0:
		_hop += delta
		if _hop < _hop_air:
			row = R_STRETCH
		elif _hop < _hop_air + HOP_LAND:
			row = R_CROUCH
		else:
			_hop = -1.0
	_rig.position = _rig_home - Vector2(0, HOP_LIFT if row == R_STRETCH else 0.0)
	var on := _mirror or row >= 0
	if not on and not _rows_on:
		return
	_rows_on = on
	var src := -1
	for path: NodePath in ROW_PARTS:
		var per: int = ROW_PARTS[path]
		var art := get_node(NodePath(path.get_concatenated_names())) as Sprite2D
		var f: int = _keyed(path, art.frame)
		var r := int(f / float(per))
		src = r if src < 0 else src
		art.frame = _map_row(r, row) * per + f % per
	var p: Vector2 = _keyed(TANK_POS, _tank.position)
	_tank.position = p - head_d[src] + head_d[_map_row(src, row)]


func _map_row(r: int, hop: int) -> int:
	if hop >= 0:
		return hop
	if _mirror and (r == R_LEAN_R or r == R_LEAN_L):
		return R_LEAN_L if r == R_LEAN_R else R_LEAN_R
	return r


func _keyed(path: NodePath, fallback: Variant) -> Variant:
	var clip := _attack.current_animation
	if clip == &"":
		return fallback
	var a := _attack.get_animation(clip)
	var i := a.find_track(path, Animation.TYPE_VALUE)
	if i < 0 or a.track_get_key_count(i) == 0:
		return fallback
	return a.track_get_key_value(i, maxi(a.track_find_key(i, _attack.current_animation_position), 0))


func route_hop(air: float) -> void:
	if String(_attack.current_animation).begins_with("idle"):
		_hop = 0.0
		_hop_air = air


func plunger_punch() -> void:
	var p := _player.global_position
	_cups = [Vector2.INF, Vector2.INF]
	_late = [false, false]
	var i := 0 if p.x < _body.global_position.x else 1
	i = i if not _arm(i).busy else 1 - i
	_send(i, p, 1.6)
	_lean(-1.0 if p.x < _body.global_position.x else 1.0)


func plunger_second() -> void:
	if phase < 3:
		return
	var a := 0 if _cups[0] != Vector2.INF else 1
	var at := _player.global_position
	if _cups[a] != Vector2.INF:
		var y := _cups[a].y
		if absf(at.y - y) < ROW_GAP:
			var b := Bullet.BOUNDS
			var s := signf(at.y - y) if at.y != y else (1.0 if y < b.get_center().y else -1.0)
			at.y = y + s * ROW_GAP
			if at.y < b.position.y or at.y > b.end.y:
				at.y = y - s * ROW_GAP
	if _send(1 - a, at, 1.0):
		_late[1 - a] = true


func _send(i: int, at: Vector2, hold: float) -> bool:
	var arm := _arm(i)
	if arm.busy:
		return false
	_cups[i] = at.clamp(Bullet.BOUNDS.position, Bullet.BOUNDS.end)
	_jets[i] = 0
	arm.punch(_cups[i], 0.7, hold)
	return true


func _lean(side: float) -> void:
	_mirror = side < 0.0
	if _body_tween:
		_body_tween.kill()
	_body_tween = step_tween(_body, ^"position", LEAN * Vector2(side, 1.0), 0.4 / tempo())


func plunger_rest() -> void:
	_mirror = false
	if _body_tween:
		_body_tween.kill()
	_body_tween = step_tween(_body, ^"position", Vector2.ZERO, 0.3 / tempo())


func _on_plunger_landed(at: Vector2) -> void:
	sfx("Splat")
	var i := _cups.find(at)
	var hand_l: Node2D = _left.get_node(^"Hand")
	var hand_r: Node2D = _right.get_node(^"Hand")
	var near := hand_l.global_position.distance_to(at) < hand_r.global_position.distance_to(at)
	var arm := i if i >= 0 else (0 if near else 1)
	var splat := _splats[arm]
	splat.global_position = at.round()
	var anim: AnimationPlayer = splat.get_node(^"Anim")
	anim.speed_scale = tempo()
	anim.stop()
	anim.play(&"splat")
	anim.advance(0.0)
	_splash_on($Props, ($Props as Node2D).to_local(at), -PI / 2.0, SPLASH).z_index = -1
	if i < 0:
		return
	_jet_side[i] = -1.0 if _player.global_position.x < at.x else 1.0


func plunger_pump(k: int) -> void:
	var pumped := false
	for i in 2:
		if not _stuck(i) or (k == 0 and _late[i]):
			continue
		var at := _cups[i]
		var side := _jet_side[i] * (1.0 if _jets[i] % 2 == 0 else -1.0)
		_jets[i] += 1
		var n := 2 if phase < 2 else 3
		var dir := 0.0 if side >= 0.0 else PI
		for j in n:
			_shoot(&"drop", dir, 50.0 + 15.0 * j, at)
		_squirt(i, at, dir, n)
		pumped = true
	if pumped:
		Juice.shake(0.12)
		sfx("Splash")


func _squirt(i: int, at: Vector2, dir: float, drops: int) -> void:
	var arm := _arm(i)
	arm._qv -= 22.0
	_out(SPLASH, arm.get_node(^"Hand"), dir)
	var k := (1.0 + 0.1 * (phase - 1)) * (1.0 + 0.08 * tier)
	var jet := _squirts[i]
	jet.global_position = at
	jet.rotation = dir
	jet.initial_velocity_min = 35.0 * k
	jet.initial_velocity_max = (50.0 + 15.0 * (drops - 1)) * k
	jet.restart()


func _stuck(i: int) -> bool:
	return _cups[i] != Vector2.INF and _arm(i).get_node(^"Hand/Hit").is_in_group(&"ground_hazard")


func swirly() -> void:
	_start_swirl(2, deg_to_rad(20.0 + 4.0 * phase), 56.0, 0.8 + 0.2 * phase, phase >= 2)


func stop_swirly() -> void:
	_swirl_timer.stop()


func _start_swirl(arms: int, step: float, speed: float, curve: float, mirror: bool) -> void:
	var base := _angle_to_player()
	_swirl = {arms = arms, step = step, speed = speed, curve = curve, mirror = mirror, base = base}
	_swirl_angle = base
	_swirl_timer.start()


func _on_swirl_timer_timeout() -> void:
	for k: int in _swirl.arms:
		var a: float = _swirl_angle + TAU * k / _swirl.arms
		_rim_drop(a, _swirl.curve)
		if _swirl.mirror:
			_rim_drop(2.0 * _swirl.base - a, -_swirl.curve)
	_swirl_angle += _swirl.step


func _rim_drop(a: float, curve: float) -> void:
	var rim := _mouth.global_position + Vector2(cos(a), sin(a)) * RIM
	_shoot(&"drop", a, _swirl.speed, rim.round() + Vector2(0, DROP_HEIGHT),
		{curve = curve, accel = SWIRL_ACCEL, height = DROP_HEIGHT, height_fall = SWIRL_FALL})


func tp_aim() -> void:
	_tp_from = _feet()
	_tp_dirs.clear()
	var p := _player.global_position
	var b := Bullet.BOUNDS
	var targets: Array[Vector2] = [Vector2(2.0 * b.position.x - p.x, p.y), Vector2(2.0 * b.end.x - p.x, p.y),
		Vector2(p.x, 2.0 * b.end.y - p.y)]
	if phase >= 3:
		targets.append(_tp_fourth(p, targets))
	_tp_to = targets
	for q in targets:
		_tp_dirs.append(_tp_from.direction_to(q))


func _tp_fourth(p: Vector2, banks: Array[Vector2]) -> Vector2:
	var b := Bullet.BOUNDS
	var right := p.x > _tp_from.x
	var far := 2.0 * (b.position.x if right else b.end.x) - p.x
	var near := 2.0 * (b.end.x if right else b.position.x) - p.x
	var low := 2.0 * b.end.y - p.y
	for t: Vector2 in [p, Vector2(far, low), Vector2(near, low)]:
		var d := _tp_from.direction_to(t)
		if banks.all(func(q: Vector2) -> bool: return absf(d.angle_to(_tp_from.direction_to(q))) >= deg_to_rad(8.0)):
			return t
	return p


func tp_toss() -> void:
	var order := range(_tp_dirs.size())
	order.sort_custom(func(a: int, b: int) -> bool: return _tp_dirs[a].x < _tp_dirs[b].x)
	var last := maxi(_tp_dirs.size() - 1, 1)
	var floor_y := _feet().y
	for i in _tp_dirs.size():
		var spot := _rolls.to_global(ROLL_SPOTS[roundi(order.find(i) * 2.0 / last)]).round()
		var from := Vector2(spot.x, floor_y)
		_shoot(&"tp", from.direction_to(_tp_to[i]).angle(), 78.0, from,
			{bounces = 2, height = floor_y - spot.y, height_fall = TP_FALL})
	_out(&"tp", %TankTop, -PI / 2.0).z_index = 8
	Juice.shake(0.15)
	sfx("Whoosh")


func _feet() -> Vector2:
	return _body.global_position + FEET


func pipes_rise() -> void:
	_walls.clear()
	if phase == 2:
		_walls.assign(_banks)
	else:
		_walls.append(_banks[_far_bank()])
	_cork = _pick_cork(-1)
	for bank in _walls:
		for i in bank.get_child_count():
			var pipe := bank.get_child(i)
			_play(pipe, &"rise")
			_queue(pipe, &"cork" if i == _cork else &"idle")
	sfx("Clank")


func pipes_gurgle(wave: int) -> void:
	if wave > 0 and phase < 3:
		return
	for bank in _walls:
		for i in bank.get_child_count():
			if i != _cork:
				_play(bank.get_child(i), &"gurgle")
	sfx("Splash")


func pipes_fire(wave: int, line: int) -> void:
	var lines := WALL_LINES[clampi(phase - 1, 0, WALL_LINES.size() - 1)]
	if (wave > 0 and phase < 3) or line >= lines:
		return
	for bank in _walls:
		var dir := 0.0 if bank == _banks[0] else PI
		for i in bank.get_child_count():
			if i == _cork:
				continue
			var pipe := bank.get_child(i)
			var spout := _spout(pipe)
			for dy in WALL_ROWS:
				_shoot(&"drop", dir, 70.0, spout + Vector2(0, dy))
			(pipe.get_node(^"Spout/Gush") as Sprite2D).flip_v = _fx_rng.randf() < 0.5
			_play(pipe, &"spray")
			_queue(pipe, &"gurgle" if line < lines - 1 else &"idle")
	Juice.shake(0.2)
	sfx("Splash")


func pipes_recork() -> void:
	if phase < 3:
		return
	var old := _cork
	_cork = _pick_cork(old)
	for bank in _walls:
		_play(bank.get_child(old), &"uncork")
		_play(bank.get_child(_cork), &"cork")
	sfx("Splat")


func pipes_sink() -> void:
	for bank in _walls:
		for pipe in bank.get_children():
			_play(pipe, &"sink")
	_walls.clear()


func _far_bank() -> int:
	var x := _player.global_position.x
	if absf(x - 160.0) < 30.0:
		return rng.randi() % 2
	return 1 if x < 160.0 else 0


func _pick_cork(avoid: int) -> int:
	var y := _player.global_position.y
	var near: Array[int] = []
	var ok: Array[int] = []
	for i in _banks[0].get_child_count():
		if i == avoid or (avoid >= 0 and absi(i - avoid) > 2):
			continue
		ok.append(i)
		var d := absf(_spout(_banks[0].get_child(i)).y - y)
		if d >= 24.0 and d <= 80.0:
			near.append(i)
	return rng_pick(near) if not near.is_empty() else rng_pick(ok)


func _spout(pipe: Node) -> Vector2:
	return (pipe.get_node(^"Spout") as Node2D).global_position


func cannons_rise() -> void:
	var p := _player.global_position
	var spots: Array[Node2D] = []
	for c: Node2D in _cannons.get_children():
		if c.global_position.distance_to(p) >= 40.0:
			spots.append(c)
	spots.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return a.global_position.distance_squared_to(p) > b.global_position.distance_squared_to(p))
	_live.assign(spots.slice(0, clampi(1 + phase, 2, 4)))
	for c in _live:
		_play(c, &"rise")
	sfx("Clank")


func cannons_aim(min_phase := 1) -> void:
	if phase < min_phase:
		return
	_aiming = true
	for c in _live:
		_aim_cannon(c)
		_play(c, &"aim")


func cannons_lock(min_phase := 1) -> void:
	if phase < min_phase:
		return
	_aiming = false
	for c in _live:
		_play(c, &"lock")


func cannons_fire(min_phase := 1) -> void:
	if phase < min_phase:
		cannons_sink()
		return
	var n := 2 if phase < 2 else 3
	_ducks.clear()
	for i in range(n - 1, -1, -1):
		for c in _live:
			var pivot: Node2D = c.get_node(^"Pivot")
			var at := (pivot.get_node(^"Muzzle") as Node2D).global_position
			var kind := &"duck" if cos(pivot.rotation) >= 0.0 else &"duck_l"
			_ducks.append([c, at, kind, pivot.rotation, 40.0 + 10.0 * i])
	_on_duck_timer_timeout()
	_duck_timer.start(0.12 / tempo())
	Juice.shake(0.15)
	sfx("Boom")


func _on_duck_timer_timeout() -> void:
	var fired := {}
	while not _ducks.is_empty() and not fired.has(_ducks[0][0]):
		var d: Array = _ducks.pop_front()
		var c: Node2D = d[0]
		fired[c] = true
		_shoot(d[2], d[3], d[4], d[1], {wave_amp = 1.5, wave_hz = 2.0})
		_play(c, &"fire")
		_blast(c)
	if _ducks.is_empty():
		_duck_timer.stop()


func royal_raise() -> void:
	_right.damping = ROYAL_DAMPING
	_right.rest = ROYAL_UP


func royal_slam() -> void:
	_right.rest = ROYAL_SLAM


func royal_rest() -> void:
	_left.rest = _rests[0]
	_right.rest = _rests[1]
	_right.damping = _damping


func _blast(c: Node2D) -> void:
	var pivot: Node2D = c.get_node(^"Pivot")
	_out(&"wet", pivot.get_node(^"Muzzle"), pivot.rotation)
	var barrel: Node2D = c.get_node(^"Barrel")
	var home := pivot.position
	barrel.position = home - (Vector2.from_angle(pivot.rotation) * 2.0).round()
	var t := barrel.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(barrel, ^"position", home, 0.2 / tempo())


func cannons_sink() -> void:
	_aiming = false
	_ducks.clear()
	_duck_timer.stop()
	for c in _live:
		_play(c, &"sink")
	_live.clear()


func _aim_cannon(c: Node2D) -> void:
	var pivot: Node2D = c.get_node(^"Pivot")
	pivot.rotation = pivot.global_position.direction_to(_player.global_position).angle()
	(c.get_node(^"Barrel") as Sprite2D).frame = wrapi(roundi(pivot.rotation / (PI / 4.0)), 0, 8)


func flush_mark() -> void:
	_flopping = true
	_move.pause()
	_left.reset()
	_right.reset()
	_dest = _player.global_position.clamp(FLUSH_AREA.position, FLUSH_AREA.end)
	_whirl_to.global_position = _dest
	_splash.global_position = _dest


func flush_jump() -> void:
	_body.global_position = _dest - FEET
	_away = true


func flush_pop() -> void:
	_flopping = false
	Juice.shake(0.45)
	sfx("Splash")
	_start_swirl(4, deg_to_rad(25.0), 46.0, 1.6, false)


func flush_mark_home() -> void:
	_flopping = true
	_whirl_to.global_position = (_body.get_parent() as Node2D).global_position + FEET


func flush_home() -> void:
	_body.position = Vector2.ZERO
	_away = false


func flush_land() -> void:
	Juice.shake(0.25)
	sfx("Splash")
	_splash_on(_body, FEET, -PI / 2.0, SPLASH)
	for side: float in [-1.0, 1.0]:
		_splash_on(_body, FEET + LAND_SPLASH * side, -PI / 2.0 + 0.6 * side, SPLASH)


func flush_end() -> void:
	_flopping = false
	_move.play()


func clog_up() -> void:
	_drip.emitting = true
	_puddle.frame = 0
	_puddle.show()
	create_tween().tween_property(_puddle, ^"frame", 2, 0.5)
	for c in _cannons.get_children():
		_play(c, &"reveal")


func overflow() -> void:
	%Steam.emitting = true


func slosh() -> void:
	sfx("Splash")
	for side: float in [-1.0, 1.0]:
		_splash_on(_body, Vector2(8.0 * side, 1.0), -PI / 2.0 + 1.0 * side, SPLASH)
	if not _drip.emitting:
		_drip.emitting = true
		get_tree().create_timer(0.3, false).timeout.connect(func() -> void:
			if phase < 2:
				_drip.emitting = false)


func geyser(k: int) -> void:
	var g := GEYSERS[k]
	_splash_on(_body, FEET + Vector2(g.y, 0), -PI / 2.0 + g.x, SPLASH)
	if k == 0:
		sfx("Splash")


func _on_interrupt() -> void:
	_left.reset()
	_right.reset()
	_swirl_timer.stop()
	pipes_sink()
	cannons_sink()
	_tp_dirs.clear()
	_cups = [Vector2.INF, Vector2.INF]
	_late = [false, false]
	if _away and not _flopping:
		_out(SPLASH, _splash, -PI / 2.0)
		_body.position = Vector2.ZERO
		_away = false
		_move.play()
	if not _flopping:
		shove_home(0.2)
	_mirror = false
	_hop = -1.0
	royal_rest()
	for d: Node2D in [%Ripple, %WhirlFrom, _whirl_to, _splash.get_node(^"Sprite")]:
		if d.visible:
			var t := d.create_tween().set_parallel()
			t.tween_property(d, ^"self_modulate:a", 0.0, 0.2)
			var home := d.scale
			t.tween_property(d, ^"scale", home * 0.4, 0.2).set_ease(Tween.EASE_IN)
			t.chain().tween_callback(func() -> void:
				d.hide()
				d.scale = home)
	_splash.get_node(^"Shape").set_deferred(&"disabled", true)
	_body.get_node(^"Shadow").show()
	(_body.get_node(^"Shadow") as CanvasItem).self_modulate = Color.WHITE
	_visual.show()
	_rolls.show()
	$Route/Follow/Body/Visual/Rig/Base/Bowl/Water/Spray.emitting = false


func _play(prop: Node, clip: StringName) -> void:
	var anim: AnimationPlayer = prop.get_node(^"Anim")
	anim.speed_scale = tempo()
	anim.clear_queue()
	anim.play(clip)
	anim.advance(0.0)


func _out(kind: StringName, at: Node2D, angle: float) -> Node2D:
	var m := _muzzle(kind, at, angle)
	(m.get_node(^"Anim") as AnimationPlayer).advance(0.0)
	return m


func _splash_on(parent: Node2D, pos: Vector2, angle: float, kind: StringName) -> Node2D:
	var look := Bullet.fx_for(kind)
	var m: Node2D = MUZZLE.instantiate()
	m.theme = look[0]
	m.tint = look[1]
	m.position = pos.round()
	m.z_index = 0
	parent.add_child(m)
	m.global_rotation = angle
	(m.get_node(^"Anim") as AnimationPlayer).advance(0.0)
	return m


func _queue(prop: Node, clip: StringName) -> void:
	(prop.get_node(^"Anim") as AnimationPlayer).queue(clip)


func _arm(i: int) -> Arm:
	return _left if i == 0 else _right
