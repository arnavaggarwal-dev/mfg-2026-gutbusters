extends Boss

const FEET := Vector2(0, 34)
const HIT_AT := Vector2(0, 22)
const HIT_R := 14.0
const RALLY_R := 26.0
const FLOOR := Rect2(34, 96, 252, 66)
const WALL_L := 22.0
const WALL_R := 298.0
const WALL_B := 162.0
const WALL_T := 32.0
const ARC_TIME := 0.35
const ARC_PEAK := 24.0
const CHASE_TIME := 0.6
const ROLL_STEP := 10.6
const ROLL_FRAMES := 8
const RIDE_H := 20.0
const RIDE_SLIP := 6.0
const RIDE_TOP := 106.0
const WHOLE := [&"roll0", &"roll1", &"roll2", &"roll3", &"roll4", &"roll5", &"roll6", &"roll7", &"curl", &"hit",
	&"back_a", &"back_b", &"back_still", &"dead", &"kip", &"rock"]
const LEG_STAND := 0
const LEG_BACK_KICK := 2
const LEG_FOLD := 3
const LEG_TUCK := 4
const HOP_PEAK := 4.0
const LAND_CLEAR := 72.0
const KICK: Array[float] = [170.0, 185.0, 200.0]
const BOWL: Array[float] = [165.0, 165.0, 180.0]
const RALLY: Array[float] = [120.0, 140.0, 160.0, 180.0]
const RALLY_LOOP := Vector2(1.6, 5.8)
const RALLY_OUT := 6.0
const HOME_KEY := {&"roll_out": 3.8, &"roll_out_chase": 2.8, &"chop": 4.0, &"strike": 3.0, &"rally": 6.0}
const BALL_ATTACKS: Array[StringName] = [&"roll_out", &"chop", &"strike", &"rally"]
const SLOTS := [[0, 0.0, 92.0], [1, -20.0, 85.0], [1, 20.0, 85.0], [2, -42.0, 78.0], [2, 0.0, 66.0],
	[2, 42.0, 78.0], [3, -62.0, 70.0], [3, -18.0, 70.0], [3, 18.0, 70.0], [3, 62.0, 70.0]]
const PIN_GAP := 14.0
const SHOULDER: Array[Vector2] = [Vector2(-10, -20), Vector2(10, -20)]
const UPPER := 11.0
const FORE := 12.0
const DUST_TINT := Color("c28569")
const NUGGET_TINT := Color("ead4aa")
const CLOD_TINT := Color("b86f50")
const PEBBLE_TINT := Color("e4a672")
const TURN_TIME := 0.14
const KICK_STOP := 0.04
const KICK_PUSH := 2.0
const BOWL_STOP := 0.03
const BOWL_PUSH := 1.5
const CHOP_STOP := 0.05
const CHOP_PUSH := 2.0
const CHOP_FLASH := 0.03
const SPARK_TINT := Color("fee761")
const UNDER_BALL := DungRoller.UNDER
const IMPACT := preload("res://scenes/fx/impact.tscn")
const BONK_SPEED := 150.0
const BONK_PUSH := 2.0
const STRIKE_STOP := 0.05
const STRIKE_PUSH := 2.0
const RALLY_SHAKE := Vector2(0.15, 0.07)
const RALLY_SHAKE_CAP := 0.35
const RALLY_KICK_CAP := 3.0
const WORD_TINT := Color("fee761")

var uncounterable: Array[StringName] = []

var _form := 0
var _mirror := 1.0
var _mirror_want := 1.0
var _lift := 0.0
var _airborne := false
var _riding := false
var _ride_at := Vector2.ZERO
var _whole_name: StringName = &""
var _whole_flip := false
var _legs := [LEG_STAND, LEG_STAND]
var _shell := 0
var _waited := 0.0
var _ball_spot := Vector2.ZERO
var _aim := Vector2.ZERO
var _kick_at := Vector2.ZERO
var _wall := 0.0
var _chasing := false
var _lag_on := false
var _jab := {"HandL": 0.0, "HandR": 0.0}
var _jab_at := {}
const JAB := 6.0
var _flurry_n := 0
var _chop_id := -1
var _chop_in := Vector2.RIGHT
var _rack: Array = []
var _rack_slots: Array = []
var _strike_dir := Vector2.DOWN
var _clumps := {}
var _rally := false
var _rally_live := false
var _guard := 1.0
var _guard_frozen := false
var _returns := 0
var _since_punch := 0.0
var _loop_acc := 0.0

@onready var _ball: DungBall = %Ball
@onready var _rig: Node2D = _visual.get_node(^"Rig")
@onready var _rig_rest := _rig.position
@onready var _bone: Node2D = _rig.get_node(^"Body")
@onready var _whole: Sprite2D = %Whole
@onready var _flutter: AnimationPlayer = %Flutter
@onready var _buzz: AnimationPlayer = $Buzz
@onready var _eye_glow: AnimationPlayer = $EyeGlow
@onready var _loop_players: Array[AnimationPlayer] = [_flutter, _buzz, _eye_glow]
@onready var _loop_fx: Array[CPUParticles2D] = [%Sweat, %Stink]
@onready var _lag: Marker2D = %LagAim
@onready var _aim_mark: Marker2D = %AimMark
@onready var _walls: Array[Marker2D] = [%WallMarkA, %WallMarkB, %WallMarkC]
@onready var _body_hit: CollisionShape2D = _body.get_node(^"BodyHit/Shape")
@onready var _face_tex := [preload("res://assets/sprites/dung_fu/rig/face.png"),
	preload("res://assets/sprites/dung_fu/rig/face_3.png")]
@onready var _lid_tex := [preload("res://assets/sprites/dung_fu/rig/lids_1.png"),
	preload("res://assets/sprites/dung_fu/rig/lids_2.png"), preload("res://assets/sprites/dung_fu/rig/lids_3.png")]


func _ready() -> void:
	super()
	_ball.shoved.connect(_on_ball_shoved)
	_ball.met.connect(_on_ball_met)
	_apply_form()
	_flutter.advance(0.0)


func _process(delta: float) -> void:
	super(delta)
	_loops(delta)
	if _lag_on and is_instance_valid(_player):
		_lag.global_position += (_player.global_position - _lag.global_position) * (1.0 - exp(-3.0 * delta))
	for hand: String in _jab:
		if _jab[hand] > 0.0 and _reach.has(hand):
			var pair: Array = _reach[hand]
			var to: Vector2 = _jab_at.get(hand, _player.global_position)
			var d: Vector2 = to - pair[1].global_position
			pair[0].global_position += (Vector2(d.x, d.y * 0.4).normalized() * JAB * _jab[hand]).round()
	if _rally and not _guard_frozen and is_instance_valid(_player):
		var dx := _player.global_position.x - _body.global_position.x
		if absf(dx) >= 8.0 and signf(dx) != _guard:
			_guard = signf(dx)
			sfx("Counter")
			_mirror_want = -_guard
	_mirror = _mirror_want
	_ride()
	_pose_rig()
	_bend_arms()
	var feet_y := _body.global_position.y + FEET.y
	for r in _ball.pieces():
		if _riding and r == _ball.whole:
			r.z_index = -4
		elif r.global_position.y + 9.0 > feet_y - 2.0:
			r.z_index = 6
		else:
			r.z_index = -4


func _loops(delta: float) -> void:
	_loop_acc += maxf(delta, 0.0)
	var tick: bool = DisplayServer.get_name() == "headless" or bool(_rig.call(&"will_tick_after", delta))
	for fx in _loop_fx:
		fx.speed_scale = _loop_acc / delta if tick and delta > 0.0 else 0.0
	if not tick:
		return
	for p in _loop_players:
		p.advance(_loop_acc)
	_loop_acc = 0.0


func _pose_rig() -> void:
	var up := Vector2(0.0, -_lift).round()
	_rig.transform = Transform2D(0.0, Vector2(_mirror, 1.0), 0.0, _rig_rest + up)
	_whole.position = up
	_whole.flip_h = _whole_flip


func _bend_arms() -> void:
	var stack := (_rig as Skeleton2D).get_modification_stack()
	if not stack:
		return
	for i in 2:
		var hand := "HandL" if i == 0 else "HandR"
		if not _reach.has(hand):
			continue
		var s := SHOULDER[i]
		var d: Vector2 = (_reach[hand][0] as Node2D).position - s
		var length := clampf(d.length(), absf(UPPER - FORE) + 0.01, UPPER + FORE - 0.001)
		var a := acos(clampf((UPPER * UPPER + length * length - FORE * FORE) / (2.0 * UPPER * length), -1.0, 1.0))
		var out := -1.0 if i == 0 else 1.0
		var best := Vector2.ZERO
		var score := -INF
		for k in [a, -a]:
			var e := Vector2.from_angle(d.angle() + k) * UPPER
			var sc := e.y + 0.5 * out * e.x
			if sc > score + 0.000001:
				score = sc
				best = e
		var flip := (d.x * best.y - d.y * best.x > 0.0) != (_mirror < 0.0)
		var mod := stack.get_modification(i) as SkeletonModification2DTwoBoneIK
		if mod.flip_bend_direction != flip:
			mod.flip_bend_direction = flip


func _physics_process(delta: float) -> void:
	if dead or _attack.current_animation == &"intro":
		return
	var me := _body.global_position + HIT_AT
	for r in _ball.pieces():
		if _rally_live and r == _ball.whole:
			continue
		if _airborne or r.boss_cooldown > 0.0 or r.velocity == Vector2.ZERO:
			continue
		var to := me - r.global_position
		if to.length() > r.radius() + HIT_R or r.velocity.dot(to) <= 0.0:
			continue
		if r.mine and r.speed() >= DungRoller.HARM:
			_ball_hits_me(r, 1.0)
		elif not r.mine and not r.on_rail() and r.grace <= 0.0:
			r.trap()
			r.boss_cooldown = 0.3
			Juice.sfx(&"Thud")
	_ball.check_meet()
	_check_rack()
	if _rally_live:
		_rally_step(delta)


func _ball_hits_me(r: DungRoller, mult: float) -> void:
	var s := r.speed()
	var at := r.global_position
	var id := r.attack_id
	var away := (_body.global_position + HIT_AT).direction_to(at)
	r.velocity = away * s * 0.4
	r.mine = false
	r.grace = DungRoller.GRACE
	r.boss_cooldown = 0.4
	r.smack(_body.global_position + HIT_AT)
	var was := _reel_id
	counter(id, at)
	var countered_now := id >= 0 and _reel_id == id and was != id
	take_damage((20.0 + 0.3 * s) * mult * (0.6 if r.half else 1.0), at, -away, s >= 150.0)
	sfx("Thud")
	Juice.sfx(&"Thud")
	for k: float in [-0.6, 0.6]:
		_puff_at(at, NUGGET_TINT, away.angle() + k, true).z_index = UNDER_BALL
	Juice.kick(-away, BONK_PUSH)
	if s >= BONK_SPEED and not countered_now and not dead:
		sfx("Bonk")


func _on_gap_timer_timeout() -> void:
	if dead:
		return
	var w := _ball.whole
	if w.visible and not w.mine and w.speed() >= DungRoller.HARM and _waited < 1.2:
		_waited += 0.2
		_face.watch(w)
		face("smug")
		_gap.start(0.2)
		return
	_waited = 0.0
	var pick := _choose()
	if pick == &"":
		_gap.start(0.3)
		return
	if _face:
		_face.watch(null)
	start_attack(pick)


func _choose() -> StringName:
	var busy := _ball.speed() >= DungRoller.HARM or _ball.split_now()
	if signature != &"" and not busy and not _history.slice(-(signature_every - 1)).has(signature):
		return signature
	var pool: Array = []
	for p: int in unlocks:
		if phase >= p:
			for a: StringName in unlocks[p]:
				if not (busy and a in BALL_ATTACKS):
					pool.append(a)
	if pool.size() > 1 and not _history.is_empty():
		pool.erase(_history.back())
	return &"" if pool.is_empty() else rng_pick(pool)


func stop_route() -> void:
	_move.pause()


func whole(pose: StringName, flip: Variant = null) -> void:
	_whole_name = pose
	var on := pose != &"" and pose != &"-"
	_rig.visible = pose == &""
	_whole.visible = on
	if on:
		_whole.frame = _form * WHOLE.size() + maxi(WHOLE.find(pose), 0)
	_whole_flip = (flip as bool) if flip != null else _mirror < 0.0
	_whole.flip_h = _whole_flip


func fetch(mode: String) -> void:
	_fetch(mode, ARC_TIME)


func _fetch(mode: String, time: float) -> void:
	_move.pause()
	var ball := _ball.predict(time / tempo())
	var you := _player.global_position
	var away := signf(ball.x - you.x) if absf(ball.x - you.x) > 1.0 else 1.0
	var off := Vector2.ZERO
	match mode:
		"side":
			ball.y = maxf(ball.y, RIDE_TOP)
			off = Vector2(away * 22.0, 6.0)
		"over":
			off = Vector2(away * 22.0, 29.0)
		"rally":
			off = Vector2(-away * 22.0, 11.0)
		_:
			off = you.direction_to(ball) * 20.0 + Vector2(0, 6)
	var feet := _on_floor(ball + off)
	if feet.distance_to(you) < LAND_CLEAR:
		feet = _on_floor(you + you.direction_to(feet) * LAND_CLEAR)
		if feet.distance_to(you) < LAND_CLEAR:
			feet = _on_floor(you + Vector2(signf(feet.x - you.x + 0.01), -0.6).normalized() * LAND_CLEAR)
	_ball_spot = (feet - off).clamp(Vector2(WALL_L + 2, WALL_T + 2), Vector2(WALL_R - 2, WALL_B - 2))
	var face_you := signf(you.x - feet.x) if absf(you.x - feet.x) > 1.0 else 1.0
	_travel(feet - FEET, time, 0.0, _landed.bind(mode), face_you)


func _landed(_mode: String) -> void:
	var w := _ball.whole
	if not w.visible or (w.mine and w.speed() >= DungRoller.HARM):
		return
	w.trap()
	Juice.sfx(&"Thud")
	w.attack_id = live_attack
	if w.global_position.distance_to(_ball_spot) > 1.5:
		w.nudge(_ball_spot - w.global_position, 0.12)
		sfx("Step")


func _travel(to: Vector2, time: float, peak: float, done: Callable, turn := 1.0) -> void:
	var from := _body.position
	var dest: Vector2 = (_body.get_parent() as Node2D).to_local(to)
	var dir := -1.0 if dest.x < from.x else 1.0
	var dur := time / tempo()
	var span := from.distance_to(dest)
	_airborne = true
	_riding = false
	_body_hit.set_deferred(&"disabled", true)
	sfx("Whoosh")
	whole(&"roll0", dir < 0.0)
	var tw := _tween_body()
	var shown := [-1]
	tw.tween_method(func(t: float) -> void:
		var e := smoothstep(0.0, 1.0, t)
		_body.position = from.lerp(dest, e)
		var tick := floori(t * dur / DRAW_STEP)
		if tick != shown[0]:
			shown[0] = tick
			var held := minf(tick * DRAW_STEP / dur, 1.0)
			_lift = roundf(sin(PI * held) * peak)
			var k := (tick * 2) if peak > 0.0 else floori(span * smoothstep(0.0, 1.0, held) / ROLL_STEP)
			whole(WHOLE[k % ROLL_FRAMES], dir < 0.0)
		, 0.0, 1.0, dur)
	tw.tween_callback(_land_travel.bind(done, turn))


func _land_travel(done: Callable, turn: float) -> void:
	_lift = 0.0
	_airborne = false
	_mirror_want = turn
	_mirror = turn
	whole(&"")
	sfx("Thud")
	Juice.shake(0.15)
	_dust_ring(6)
	get_tree().create_timer(0.1).timeout.connect(func() -> void:
		if not _airborne:
			_body_hit.set_deferred(&"disabled", false))
	done.call()


func flip_home() -> void:
	_riding = false
	if _body.position.length() < 1.0:
		_mirror_want = 1.0
		return
	_travel(_body.get_parent().global_position, ARC_TIME, ARC_PEAK, func() -> void:
		if not dead and (live_attack == -1 or not _attack.is_playing()):
			_move.play(), 1.0)


func flip_home_if_away() -> void:
	if _body.position.length() >= 2.0:
		flip_home()
	elif not dead:
		_move.play()


func clear_floor() -> void:
	if _face:
		_face.watch(null)
	if not dead and not _airborne:
		_move.play()


func route_hop(air: float) -> void:
	if _airborne or _riding or _attack.is_playing() and _attack.current_animation != _idle_anim():
		return
	var dur := maxf(air, DRAW_STEP * 2.0)
	legs(LEG_TUCK, LEG_TUCK)
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		_lift = roundf(sin(PI * floorf(t / DRAW_STEP) * DRAW_STEP / dur) * HOP_PEAK), 0.0, dur, dur)
	tw.tween_callback(func() -> void:
		_lift = 0.0
		legs(LEG_STAND, LEG_STAND))


func legs(l: int, r: int) -> void:
	_legs = [l, r]
	_apply_form()


func shell(i: int) -> void:
	_shell = i
	_apply_form()


func _ball_ready() -> bool:
	var w := _ball.whole
	return w.visible and not w.mine and w.speed() < DungRoller.HARM \
		and w.global_position.distance_to(_body.global_position + FEET) < 46.0


func _whiff() -> void:
	_react(&"worried", 0.4)
	ribbons(true)
	if _face:
		_face.watch(null)
	var t: float = HOME_KEY.get(_attack.current_animation, -1.0)
	if t > 0.0:
		_attack.seek(t - 0.02, true)


func shake(i: int) -> void:
	sfx("Clank")
	var w := _ball.whole
	if _ball_ready():
		w.nudge(w.global_position.direction_to(_player.global_position) * 3.0, 0.08)
	if i == 0 and phase == 2:
		var ball := w.global_position
		_wall = WALL_L if _player.global_position.x < ball.x else WALL_R
		_walls[0].global_position = Vector2(_wall, (ball.y + _player.global_position.y) / 2.0)
		_face.watch(_walls[0])
	if i == 2 or i == 4:
		_face.watch(_aim_mark)


func roll_aim() -> void:
	ribbons(false)
	_aim = _player.global_position
	_aim_mark.global_position = _aim
	_face.watch(_aim_mark)
	_kick_at = _aim
	if phase == 2 and not _chasing:
		_kick_at = Vector2(2.0 * _wall - _aim.x, _aim.y)


func mount() -> void:
	if not _ball_ready():
		return
	var w := _ball.whole
	_ride_at = w.global_position
	_riding = true
	sfx("Step")
	var from := _body.global_position
	var to := w.global_position + Vector2(0, DungRoller.RADIUS) - FEET
	var tw := _tween_body()
	var dur := 0.1 / tempo()
	tw.tween_method(func(t: float) -> void:
		var k := floorf(t / DRAW_STEP) * DRAW_STEP / dur if t < dur else 1.0
		_body.global_position = from.lerp(to, k).round()
		_lift = roundf(RIDE_H * k + 6.0 * sin(PI * k)), 0.0, dur, dur)


func _ride() -> void:
	if not _riding:
		return
	var w := _ball.whole
	if not w.visible or w.speed() >= DungRoller.HARM or w.global_position.distance_to(_ride_at) > RIDE_SLIP:
		_riding = false
		_lift = 0.0
		return
	_ride_at = w.global_position
	if not (_body_tween and _body_tween.is_running()):
		_body.global_position = (w.global_position + Vector2(0, DungRoller.RADIUS) - FEET).round()
		_lift = RIDE_H


func kick() -> void:
	if not _ball_ready():
		_riding = false
		_lift = 0.0
		_whiff()
		return
	var w := _ball.whole
	var dir := w.global_position.direction_to(_kick_at)
	_riding = false
	var from := _body.position
	var dest := from - Vector2(dir.x, dir.y * 0.5).normalized() * 24.0
	dest = (_body.get_parent() as Node2D).to_local(_on_floor((_body.get_parent() as Node2D).to_global(dest) + FEET) - FEET)
	var dur := 0.34 / tempo()
	var tw := _tween_body()
	tw.tween_method(func(t: float) -> void:
		var k := floorf(t / DRAW_STEP) * DRAW_STEP / dur if t < dur else 1.0
		_body.position = from.lerp(dest, k).round()
		_lift = roundf(RIDE_H * (1.0 - k) + 10.0 * sin(PI * k)), 0.0, dur, dur)
	tw.tween_callback(func() -> void: _lift = 0.0)
	w.kick(dir * KICK[phase - 1], live_attack)
	sfx("Bonk")
	sfx("Shout")
	Juice.shake(0.3)
	Juice.hitstop(KICK_STOP)
	Juice.kick(dir, KICK_PUSH)
	_spark(w.global_position - dir * w.radius(), dir)
	_puff_at(w.global_position - dir * 6.0, DUST_TINT, dir.angle())
	_face.watch(w)


func chase_or_watch() -> void:
	if phase >= 3:
		_chasing = true
		_attack.play(&"roll_out_chase")
	else:
		_face.watch(_ball.whole)


func chase() -> void:
	_fetch("side", CHASE_TIME)


func flurry_stance() -> void:
	_lag_on = true
	_lag.global_position = _player.global_position
	_face.watch(_lag)
	_flurry_n = 4 + 2 * (phase - 1) + tier


func punch(i: int) -> void:
	var hand := "HandL" if i % 2 == 0 else "HandR"
	_jab_at[hand] = _lag.global_position
	_jab_for(hand, 0.075)
	sfx("Bonk")
	if i >= _flurry_n:
		return
	var knuckle: Node2D = get_node(^"%KnuckleL" if i % 2 == 0 else ^"%KnuckleR")
	var from := knuckle.global_position
	var ang := from.direction_to(_lag.global_position).angle()
	var side := Vector2.from_angle(ang).orthogonal()
	if side.dot(from - _body.global_position) < 0.0:
		side = -side
	_shoot(&"nugget", ang, 82.0, from + side * 3.5)
	_puff(NUGGET_TINT, knuckle, ang, 0.05)


func flurry_end() -> void:
	_lag_on = false
	_face.watch(null)


func chop_aim() -> void:
	var b := _ball.whole.global_position
	var p := _player.global_position
	var banks := []
	for strict in [true, false]:
		banks = []
		for wall in ["L", "R", "B"]:
			var k := _bank(b, p, wall, strict)
			if k != Vector2.INF:
				banks.append(k)
		if banks.size() >= 1 or not strict:
			break
	if banks.size() > 2:
		var best := [banks[0], banks[1]]
		var gap := -1.0
		for i in banks.size():
			for j in range(i + 1, banks.size()):
				var g := absf(b.direction_to(banks[i]).angle_to(b.direction_to(banks[j])))
				if g > gap:
					gap = g
					best = [banks[i], banks[j]]
		banks = best
	var first_left := _mirror >= 0.0
	banks.sort_custom(func(a: Vector2, c: Vector2) -> bool: return a.x < c.x if first_left else a.x > c.x)
	var paths := []
	for k: Vector2 in banks:
		paths.append(PackedVector2Array([k, p]))
	if paths.size() < 2 or phase >= 3:
		paths.append(PackedVector2Array([p]))
	paths = paths.slice(0, 3)
	_chop_in = (p - (paths[0][0] if paths[0].size() > 1 else b)).normalized()
	for i in 3:
		_walls[i].global_position = paths[i][0] if i < paths.size() else p
	_chop_paths = paths
	_aim_mark.global_position = p


var _chop_paths: Array = []


func _bank(b: Vector2, p: Vector2, wall: String, strict: bool) -> Vector2:
	var m := p
	match wall:
		"L": m.x = 2.0 * WALL_L - p.x
		"R": m.x = 2.0 * WALL_R - p.x
		_: m.y = 2.0 * WALL_B - p.y
	var d := m - b
	var t := 0.0
	if wall == "B":
		if absf(d.y) < 0.01:
			return Vector2.INF
		t = (WALL_B - b.y) / d.y
	else:
		if absf(d.x) < 0.01:
			return Vector2.INF
		t = ((WALL_L if wall == "L" else WALL_R) - b.x) / d.x
	if t <= 0.0 or t >= 1.0:
		return Vector2.INF
	var k := b + d * t
	var span_ok := (k.x > WALL_L + 12.0 and k.x < WALL_R - 12.0) if wall == "B" \
		else (k.y > WALL_T + 12.0 and k.y < WALL_B - 12.0)
	var along := Vector2.RIGHT if wall == "B" else Vector2.DOWN
	var steep := absf(sin(d.angle_to(along))) > sin(deg_to_rad(20.0))
	var length := b.distance_to(k) + k.distance_to(p)
	if strict and not (span_ok and steep and length <= 400.0):
		return Vector2.INF
	if not span_ok and wall == "B":
		return Vector2.INF
	return k.clamp(Vector2(WALL_L, WALL_T), Vector2(WALL_R, WALL_B))


func look(i: int, p3: bool) -> void:
	if (phase >= 3) != p3 or not _face:
		return
	_face.watch(_walls[i])


func chop() -> void:
	_face.watch(null)
	if not _ball_ready() or _chop_paths.is_empty():
		_whiff()
		return
	_face.watch(_aim_mark)
	var b := _ball.whole.global_position
	var longest := 0.0
	for path: PackedVector2Array in _chop_paths:
		var length := 0.0
		var from := b
		for q in path:
			length += from.distance_to(q)
			from = q
		longest = maxf(longest, length)
	_chop_id = live_attack
	_ball.split(_chop_paths, clampf(longest / 170.0, 1.2, 1.9), live_attack)
	sfx("Shout")
	sfx("Bonk")
	sfx("Crack")
	Juice.shake(0.35)
	Juice.hitstop(CHOP_STOP)
	_hit_react.impact_frame(CHOP_FLASH)
	Juice.kick(Vector2.DOWN, CHOP_PUSH)
	_spark(b + Vector2(0, -_ball.whole.radius()), Vector2.DOWN)
	_puff_at(b, DUST_TINT)


func _on_ball_met(at: Vector2) -> void:
	if dead:
		return
	if _face and _attack.current_animation == &"chop":
		_face.watch(_ball.whole)
	var n := 2 + _extra()
	var across := _chop_in.orthogonal()
	for i in n:
		var fan := across if i % 2 == 0 else -across
		var k := int(i / 2.0)
		var per := int((n + 1 - i % 2) / 2.0)
		var off := 0.0 if per <= 1 else lerpf(-22.0, 22.0, float(k) / float(per - 1))
		var b := _shoot(&"nugget", fan.angle() + deg_to_rad(off), 50.0, at + fan * 6.0)
		b.attack_id = _chop_id
	_puff_at(at, DUST_TINT)
	sfx("Bonk")
	Juice.shake(0.25)
	Juice.kick(_chop_in.orthogonal(), 1.0)
	var ring := Juice.spawn(DUST_RING, at.round(), &"trails_layer")
	if ring:
		ring.scale = Vector2(2, 2)
		ring.modulate = DUST_TINT
		ring.z_index = UNDER_BALL


func rack() -> void:
	var w := _ball.whole
	var b := w.global_position
	var p := _player.global_position
	_strike_dir = b.direction_to(p) if b.distance_to(p) > 1.0 else Vector2.DOWN
	var d := _strike_dir
	var n := d.orthogonal()
	var rows := 4 if phase >= 3 else 3
	var h := PIN_GAP * sqrt(3.0) / 2.0
	var apex := p - d * 16.0
	var spots: Array[Vector2] = []
	for s: Array in SLOTS:
		if s[0] >= rows:
			break
		var row: int = s[0]
		var j := SLOTS.filter(func(q: Array) -> bool: return q[0] == row).find(s)
		spots.append(apex + d * h * row + n * (j - row / 2.0) * PIN_GAP)
	var shift := Vector2.ZERO
	var room := Rect2(WALL_L, WALL_T, WALL_R - WALL_L, WALL_B - WALL_T).grow(-4.0)
	for q in spots:
		shift += q.clamp(room.position, room.end) - q
	shift = shift.limit_length(40.0)
	if shift.length() > 12.0:
		shift = Vector2.ZERO
		for i in spots.size():
			spots[i] = spots[i].clamp(room.position, room.end)
	_rack_slots = []
	for i in spots.size():
		_rack_slots.append([spots[i] + shift, i])
	_face.watch(_walls[0])
	_walls[0].global_position = p
	if _ball_ready():
		w.nudge(_body.global_position + FEET + Vector2(18.0 * _mirror, -14.0) - w.global_position, 0.15)


func pin_row(r: int) -> void:
	var any := false
	for s: Array in _rack_slots:
		if SLOTS[s[1]][0] != r:
			continue
		var b := _shoot(&"pin", _strike_dir.angle(), 0.0, s[0], {"collision_layer": 0})
		b.velocity = Vector2.ZERO
		b.add_to_group(&"dung_pin_standing")
		_rack.append([b, s[1]])
		_puff_at(s[0] + Vector2(0, 3), DUST_TINT)
		any = true
	if any:
		sfx("Pop")


func step(_i: int) -> void:
	sfx("Step")
	_body.position = (_body.position + _strike_dir * 2.0).round()


func bowl() -> void:
	if not _ball_ready():
		_whiff()
		return
	var w := _ball.whole
	var dir := w.global_position.direction_to(_walls[0].global_position)
	w.kick(dir * BOWL[phase - 1], live_attack)
	sfx("Whoosh")
	Juice.shake(0.25)
	Juice.hitstop(BOWL_STOP)
	Juice.kick(dir, BOWL_PUSH)
	_puff_at(w.global_position - dir * 6.0, DUST_TINT, dir.angle())


func _check_rack() -> void:
	if _rack.is_empty():
		return
	for r in _ball.pieces():
		if r.speed() < DungRoller.HARM:
			continue
		for s: Array in _standing():
			if s[0].global_position.distance_to(r.global_position) <= r.radius() + 4.0:
				_break_rack(r.velocity.normalized(), r.mine)
				r.velocity *= 0.7
				Juice.sfx(&"Bonk")
				return


func _break_rack(dir: Vector2, mine: bool) -> void:
	var pins := _standing()
	_rack.clear()
	Juice.shake(0.3)
	if mine:
		Juice.hitstop(STRIKE_STOP)
		Juice.kick(dir, STRIKE_PUSH)
	for s: Array in pins:
		var b: Bullet = s[0]
		var slot: Array = SLOTS[s[1]]
		var v := dir.rotated(deg_to_rad(slot[1]))
		var go := func() -> void:
			if not is_instance_valid(b) or b.reflected:
				return
			b.remove_from_group(&"dung_pin_standing")
			(b.get_node(^"Sprite") as AnimatedSprite2D).play(&"pin_fly")
			b.spin = 14.0 * signf(slot[1] + 0.01)
			if mine:
				b.reflect(v, false, 0.5)
			else:
				b.collision_layer = 4
				b.velocity = v * slot[2] * _speed_mult()
		if slot[0] == 0:
			go.call()
		else:
			b.create_tween().tween_callback(go).set_delay(0.04 * slot[0])


func pins_sink() -> void:
	for s: Array in _standing():
		s[0].pop()
	_rack.clear()


func _standing() -> Array:
	return _rack.filter(func(s: Array) -> bool:
		return is_instance_valid(s[0]) and not s[0].is_queued_for_deletion() and not s[0].reflected)


func view(v: int) -> void:
	_view = v
	if v >= 2 and is_instance_valid(_player):
		var dx := _player.global_position.x - _body.global_position.x
		if absf(dx) >= 1.0:
			_mirror_want = signf(dx)
	elif v == 0:
		_mirror_want = 1.0
	_apply_form()


var _view := 0
var _kicking := [false, false]


func back_kick(i: int) -> void:
	var n := 3 + _extra()
	var left := i % 2 == 0
	_kick_leg(0 if left else 1)
	sfx("Thud")
	(get_node(^"%RoosterL" if left else ^"%RoosterR") as CPUParticles2D).restart()
	if i >= n:
		return
	var toe: Node2D = get_node(^"%ToeL" if left else ^"%ToeR")
	var from := toe.global_position
	var to := _player.global_position
	var d := maxf(from.distance_to(to), 8.0)
	var v := 100.0 * _speed_mult()
	var c := -1.1 if left else 1.1
	var k := d * absf(c) / (2.0 * v)
	if k > 0.8:
		c = signf(c) * 0.8 * 2.0 * v / d
		k = 0.8
	var ang := from.direction_to(to).angle() - signf(c) * asin(k)
	_clumps[i] = [ang, c, from]
	_shoot(&"clod", ang, 100.0, from, {"curve": c})
	_puff(CLOD_TINT, toe, ang, 0.05)


func grit(i: int, _j: int) -> void:
	if not _clumps.has(i):
		return
	var s: Array = _clumps[i]
	_shoot(&"grit", s[0], 100.0, s[2], {"curve": s[1]})


func _kick_leg(leg: int) -> void:
	_kicking[leg] = true
	_apply_form()
	get_tree().create_timer(0.08 / tempo(), false).timeout.connect(func() -> void:
		_kicking[leg] = false
		_apply_form())


func pebble() -> void:
	_clumps.clear()
	var prop: Node2D = _rig.get_node(^"Body/UpperArmR/ForearmR/FistR/PebbleProp")
	var from := prop.global_position
	var ang := from.direction_to(_player.global_position).angle()
	_shoot(&"pebble", ang, 40.0, from, {"spin": 4.0})
	_puff(PEBBLE_TINT, prop.get_parent(), ang, 0.05)
	sfx("Pop")


func rally_stance() -> void:
	_rally = true
	_guard_frozen = false
	_returns = 0
	var dx := _player.global_position.x - _body.global_position.x
	_guard = signf(dx) if absf(dx) >= 1.0 else 1.0
	_mirror_want = -_guard
	sfx("Counter")
	_face.watch(_ball.whole)


func serve() -> void:
	if not _ball_ready():
		_whiff()
		return
	_rally_punch()
	_rally_live = true


func _rally_punch() -> void:
	var w := _ball.whole
	var dist := w.global_position.distance_to(_player.global_position)
	var s := minf(RALLY[mini(_returns, 3)], maxf(dist / 0.45, 90.0))
	w.kick(w.global_position.direction_to(_player.global_position) * s, live_attack)
	_since_punch = 0.0
	_guard_frozen = false
	if _returns > 0:
		_jab_at["HandL"] = w.global_position
		_jab_for("HandL", 0.083)
	_react(&"shout", 0.25)
	sfx("Bonk" if _returns > 0 else "Bonk")
	Juice.shake(minf(RALLY_SHAKE.x + RALLY_SHAKE.y * _returns, RALLY_SHAKE_CAP))
	Juice.kick(w.global_position.direction_to(_player.global_position), minf(1.0 + _returns, RALLY_KICK_CAP))


func _rally_step(delta: float) -> void:
	_since_punch += delta
	var w := _ball.whole
	var me := _body.global_position + HIT_AT
	var to := me - w.global_position
	if w.mine:
		if w.speed() < DungRoller.HARM or w.velocity.dot(to) < 0.0:
			_end_rally()
		elif to.length() <= RALLY_R:
			var dir := w.velocity.normalized()
			var near := w.global_position + dir * dir.dot(to)
			var dx := near.x - me.x
			var side := _guard if absf(dx) < 4.0 else signf(dx)
			if side == _guard:
				_returns += 1
				_rally_punch()
				if _returns >= 4:
					_end_rally()
			else:
				_slam(w)
	elif w.speed() < DungRoller.HARM or _since_punch > 1.6:
		_end_rally()


func _slam(w: DungRoller) -> void:
	var at := w.global_position
	var id := w.attack_id
	w.trap()
	w.nudge((_body.global_position + FEET + Vector2(-_guard * 16.0, 0)) - at, 0.2)
	_rally_live = false
	_rally = false
	counter(id, at)
	take_damage(120.0, at, Vector2(-_guard, 0), true)
	sfx("Thud")
	arena_react(&"jolt")


func _end_rally() -> void:
	_rally_live = false
	if _attack.current_animation == &"rally" and _attack.current_animation_position < RALLY_OUT:
		_attack.seek(RALLY_OUT - 0.01, true)


func rally_loop() -> void:
	if _rally_live:
		_attack.seek(RALLY_LOOP.x, true)


func rally_out() -> void:
	_rally_live = false
	_rally = false
	_guard_frozen = false
	_mirror_want = 1.0
	_face.watch(null)


func _on_ball_shoved(r: DungRoller) -> void:
	if _riding and r == _ball.whole:
		_riding = false
		_lift = 0.0
		if r.global_position.distance_to(_ride_at) <= RIDE_SLIP:
			_ball_hits_me.call_deferred(r, 1.0)
			return
	if _rally_live:
		_guard_frozen = true
		_react(&"effort", 0.2)


func glance_ball(seconds: float) -> void:
	if not _face:
		return
	_face.watch(_ball.whole)
	get_tree().create_timer(seconds / tempo(), false).timeout.connect(func() -> void:
		if _attack.current_animation == &"idle":
			_face.watch(null))


func point_ball() -> void:
	_face.watch(_ball.whole)


func intro_roll() -> void:
	_move.pause()
	_ball.intro_roll()


func ball_calm() -> void:
	_ball.calm()


func ribbons(on: bool) -> void:
	var clip := StringName(("flutter_%d" if on else "still_%d") % (_form + 1))
	if _flutter.current_animation != clip:
		_flutter.play(clip)
		_flutter.advance(0.0)


func fallen() -> void:
	_view = 0
	_kicking = [false, false]
	_legs = [LEG_STAND, LEG_STAND]
	_riding = false
	_apply_form()
	_lag_on = false
	if _face:
		_face.watch(null)
	if dead and _form == 2:
		_eye_glow.play(&"off")


func recoil() -> void:
	var from := _player.global_position if is_instance_valid(_player) else _body.global_position + Vector2.DOWN
	_tween_body().tween_property(_body, ^"position", _body.position + from.direction_to(_body.global_position) * 6.0,
		0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func face_back() -> void:
	_mirror_want = 1.0
	face("rage" if phase >= 3 else "squint")


func death_bump() -> void:
	var w := _ball.whole
	if w.visible:
		w.nudge(w.global_position.direction_to(_body.global_position + FEET) * 20.0, 0.5)
	Juice.hitstop(0.08)
	Juice.shake(0.5)
	_react(&"dizzy", 60.0)
	sfx("Boom")
	arena_react(&"jolt")


var _pops := 0


func death_pop() -> void:
	var at := _body.global_position + Vector2((1.0 if _pops % 2 == 0 else -1.0) * 26.0, randf_range(4.0, 24.0))
	_puff_at(at.round(), DUST_TINT if _pops % 2 == 0 else NUGGET_TINT, -PI / 2.0, _pops % 2 == 0)
	_pops += 1
	Juice.shake(0.2)


func sand_ring() -> void:
	_fan(7, 0.0, TAU, [DUST_TINT], Vector2(30, 18))


func form(f: int) -> void:
	_form = f
	if f < 2:
		_shell = 0
	elif _attack.current_animation != &"phase_3":
		_shell = 2
	_apply_form()
	if _whole_name != &"" and _whole_name != &"-":
		whole(_whole_name, _whole_flip)
	ribbons(true)
	if f == 2:
		_eye_glow.play(&"on")
		_eye_glow.queue(&"pulse")


func _apply_form() -> void:
	var f := _form
	var back := _view == 1 or _view == 2
	var b := "Body/"
	_art("Body").frame = f + (3 if back else 6 if _view == 3 else 0)
	_art(b + "Head").frame = f + (3 if _view == 1 else 6 if _view >= 2 else 0)
	_art(b + "Head/Horn").frame = f
	_art(b + "Head/Horn").z_index = 0 if back else 6
	_art(b + "Head/Headband").frame = f + (3 if f == 1 else 0)
	_art(b + "Head/Headband").z_index = -1 if back else 5
	_art(b + "Head/Ribbon").z_index = 3 if back else 0
	for s in ["L", "R"]:
		var i := 0 if s == "L" else 1
		_art(b + "Elytron" + s).frame = f if _shell == 0 or f < 2 else 2 + _shell
		_art(b + "Elytron" + s).z_index = 1 if back else -2
		_art(b + "Wing" + s).visible = f == 2 and _shell == 2
		_art(b + "UpperArm" + s).frame = f
		_art(b + "UpperArm" + s + "/Forearm" + s).frame = f
		_art(b + "UpperArm" + s).z_index = -4 if back else 5
		_art(b + "UpperArm" + s + "/Forearm" + s).z_index = -4 if back else 6
		_art(b + "UpperArm" + s + "/Forearm" + s + "/Fist" + s).z_index = -4 if back else 7
		_art(b + "Mid" + s).frame = f + (3 if _legs[i] == LEG_TUCK else 0)
		var mode: int = LEG_BACK_KICK if back and _kicking[i] else _legs[i]
		_art(b + "Hind" + s).frame = f + 3 * mode
		_art(b + "Hind" + s).z_index = 2 if back or mode == LEG_FOLD else -1
	if _face:
		_face.visible = _view == 0
		_face.get_node(^"Features").texture = _face_tex[1 if f == 2 else 0]
		_face.get_node(^"Lids").texture = _lid_tex[f]
	(get_node(^"%Sweat") as CPUParticles2D).emitting = f == 1
	(get_node(^"%Stink") as CPUParticles2D).emitting = f == 2
	if f == 2 and _shell == 2:
		if not _buzz.is_playing():
			_buzz.play(&"buzz")
	elif _buzz.is_playing():
		_buzz.stop()


func _art(bone: String) -> Sprite2D:
	return _rig.get_node(bone + "/Art")


func _can_stagger() -> bool:
	return super() and _attack.current_animation != &"countered"


func _on_phase(_p: int) -> void:
	_mirror_want = 1.0
	arena_react(&"puff")


func _on_interrupt() -> void:
	if _body_tween:
		_body_tween.kill()
	_lift = 0.0
	_airborne = false
	_riding = false
	_legs = [LEG_STAND, LEG_STAND]
	whole(&"")
	_body_hit.set_deferred(&"disabled", false)
	_lag_on = false
	_jab = {"HandL": 0.0, "HandR": 0.0}
	_chasing = false
	_rally = false
	_rally_live = false
	_guard_frozen = false
	_clumps.clear()
	_view = 0
	_kicking = [false, false]
	_apply_form()
	ribbons(true)
	if _face:
		_face.watch(null)
	_ball.reassemble()
	if dead:
		_ball.calm()
		for r in [_ball.whole] + _ball.halves:
			r.grace = 60.0
	pins_sink()
	for s in ["%RoosterL", "%RoosterR"]:
		(get_node(NodePath(s)) as CPUParticles2D).emitting = false


func _on_floor(p: Vector2) -> Vector2:
	return p.clamp(FLOOR.position, FLOOR.end)


func _speed_mult() -> float:
	return (1.0 + 0.1 * (phase - 1)) * (1.0 + 0.08 * tier)


func _puff_at(at: Vector2, tint: Color, angle := -PI / 2.0, wide := false) -> Node2D:
	var m: Node2D = MUZZLE.instantiate()
	m.theme = &"dust"
	m.tint = tint
	m.wide = wide
	_fx.add_child(m)
	m.global_position = at
	m.global_rotation = angle
	return m


func _spark(at: Vector2, dir: Vector2) -> void:
	var spark := Juice.spawn(IMPACT, at.round(), &"trails_layer")
	if spark:
		spark.z_index = UNDER_BALL
		spark.aim(dir, SPARK_TINT)


func _puff(tint: Color, at: Node2D, angle: float, skip := 0.0) -> void:
	var m: Node2D = MUZZLE.instantiate()
	m.theme = &"dust"
	m.tint = tint
	m.skip = skip
	at.add_child(m)
	m.global_rotation = angle


func phase_fx() -> void:
	phase_beat()
	_fan(7, -0.35, PI + 0.35, [DUST_TINT, NUGGET_TINT], Vector2(28, 20))


func _fan(n: int, from: float, to: float, tints: Array, r: Vector2) -> void:
	var mid := _body.global_position + Vector2(0, 14)
	for i in n:
		var a := lerpf(from, to, i / float(n - 1 if to - from < TAU else n)) + randf_range(-0.1, 0.1)
		_puff_at((mid + Vector2.from_angle(a) * r).round(), tints[i % tints.size()], a)


func sand_glow(seconds: float) -> void:
	var m: Node2D = MUZZLE.instantiate()
	m.tint = WORD_TINT
	m.hold(seconds / tempo())
	_bone.add_child(m)
	_glows.append(m)
	sfx("Rise")


func ball_tremble(seconds: float) -> void:
	_ball.whole.tremble(seconds / tempo())


func shell_dust() -> void:
	_sand_ring(16.0)


func kip_land() -> void:
	_dust_ring(6)
	Juice.shake(0.2)


func _dust_ring(_n: int) -> void:
	_sand_ring(12.0)


func _sand_ring(dx: float) -> void:
	var shadow := _body.get_node(^"Shadow")
	for s: float in [-1.0, 1.0]:
		var m: Node2D = MUZZLE.instantiate()
		m.theme = &"dust"
		m.tint = DUST_TINT
		m.z_index = -5
		m.position = Vector2(dx * s, FEET.y - 1.0)
		m.rotation = 0.0 if s > 0.0 else PI
		_body.add_child(m)
		_body.move_child(m, shadow.get_index() + 1)


func _jab_for(hand: String, hold: float) -> void:
	if not is_inside_tree():
		return
	_jab[hand] = 1.0
	get_tree().create_timer(hold / tempo(), false).timeout.connect(func() -> void: _jab[hand] = 0.0)
