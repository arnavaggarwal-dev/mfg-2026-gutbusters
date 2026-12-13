extends Boss

const STEM := preload("res://scenes/bosses/one_armed_bandit/fx_stem.tscn")
const UNZIP := preload("res://scenes/bosses/one_armed_bandit/fx_unzip.tscn")
const SHRED := preload("res://scenes/bosses/one_armed_bandit/fx_bag_shred.tscn")
const LAMP_SHARDS := preload("res://scenes/bosses/one_armed_bandit/fx_lamp_shards.tscn")
const GLASS_SHARDS := preload("res://scenes/bosses/one_armed_bandit/fx_glass_shards.tscn")
const WISP := preload("res://scenes/bosses/one_armed_bandit/fx_wisp.tscn")
const HICCUP := preload("res://scenes/bosses/one_armed_bandit/fx_hiccup.tscn")
const COIN_POP := preload("res://scenes/bosses/one_armed_bandit/fx_coin_pop.tscn")
const ROLL_LOB := preload("res://scenes/bosses/one_armed_bandit/roll_lob.tscn")
const BAG_LOB := preload("res://scenes/bosses/one_armed_bandit/bag_lob.tscn")
const DUST := preload("res://scenes/fx/dust_ring.tscn")

const FLOOR := Rect2(20, 30, 280, 138)
const GOLD := Color("feae34")
const GAS_TINT := Color("63c74d")
const SAWDUST := Color("c28569")
const SOLE_Y := 36.0

const L1 := 9.0
const L2 := 14.0
const TUBE_MAX := 20.0

const CHERRY_N: Array[int] = [2, 3, 3]
const LEMON_N: Array[int] = [3, 3, 4]
const GRAPES_N: Array[int] = [4, 5, 5]
const GAS_N := 4
const CHERRY_SPEED := 64.0
const LEMON_SPEED := 58.0
const BUNCH_SPEED := 76.0
const GRAPE_SPEED := 70.0
const GAS_SPEED := 34.0
const FORK_BEFORE := 20.0
const FORK_DEG := 24.0
const LEMON_CURVE := 1.2
const BUNCH_SHORT := 36.0
const BUNCH_SWELL := 0.3
const GRAPE_CONE := 28.0
const DRIBBLE := 0.1
const BAR2_GAP := 18.0
const BAR3_DEG := 20.0

const ROLL_SHEET: Array[int] = [3, 4, 5]
const ROLL_COIN_SPEED := 62.0
const DRAW_SPEED := 110.0
const FAN_SPEED := 90.0
const DRAW_WAIT := 1.8

const BAG_FRUIT: Array[int] = [2, 3]
const BAG_GRAPES: Array[int] = [5, 6]
const BAG_GAP := 50.0
const BAG_FORK := 20.0

const BAR_STRIKE := 12.0
const BAR_HURT := 20.0
const BAR_FAST := 150.0
const BAR_MAX := 170.0

const SEVEN_COINS := 7
const SEVEN_SPEED := 100.0
const SEVEN_GAP := 0.06

const BUST_PILE: Array[int] = [10, 12, 14]
const CHEATER_PILE := 20

const HAT_ANG: Array[float] = [0.0, -0.3, -0.2, -0.1, 0.1, 0.2, 0.3]
const HAT_TILT_P2 := 0.1
const TOPPER_REST := Vector2(0, -6)
const HOP_CROUCH := 0.1
const LIFT_FALL := 20.0
const REEL_HANG: Array[int] = [4, 7, 5]
const BEAT_DRAW := 1.0 / 12.0
const LIE_AT := Vector2(-26, 4)
const POINT_REACH := 24.0
const POINT_WINDOW := Vector2(19, -8)

var uncounterable: Array[StringName] = [&"rigged"]

var hat_tip := false:
	set(v):
		hat_tip = v
		_form_frames()
var bandana_drop := false:
	set(v):
		bandana_drop = v
		_form_frames()
var hat_ang := 0.0:
	set(v):
		hat_ang = v
		_form_frames()
var hat_squash := false:
	set(v):
		hat_squash = v
		_form_frames()

var _syms: Array[StringName] = [&"cherry", &"bar", &"bell"]
var _cocked := false
var _held := false
var _busting := false
var _cheater := false
var _respin: Array[int] = []
var _respun := false
var _lemon_side := 1.0
var _pending: Array[Dictionary] = []
var _kinks: Array[Dictionary] = []
var _columns: Array[float] = [0.0, 0.0, 0.0]
var _bust_coins: Array = []
var _draw_coin: Bullet
var _draw_left := 0.0
var _blows := 0
var _bag_fruit: Array[StringName] = []
var _bag_fat: Array[float] = []
var _bag_spots: Array[Vector2] = []
var _bags: Array = [null, null, null]
var _bag_u := Vector2.DOWN
var _bar_dir := Vector2.DOWN
var _bar_stop := Vector2.ZERO
var _bars: Array[Dictionary] = []
var _bars_cut := false
var _cab_form := 1
var _hat_form := 1
var _band_form := 1
var _hops: Tween
var _takeoffs: PackedFloat32Array = []
var _crouched_for := -1.0
var _lift := 0.0
var _point_at := Vector2.INF

@onready var _rig: Skeleton2D = _visual.get_node(^"Rig")
@onready var _topple: Sprite2D = _visual.get_node(^"Topple")
@onready var _bone_body: Bone2D = _rig.get_node(^"Body")
@onready var _upper: Bone2D = _rig.get_node(^"Body/LeverUpper")
@onready var _rod: Bone2D = _upper.get_node(^"LeverRod")
@onready var _rod_art: Sprite2D = _rod.get_node(^"Art")
@onready var _ik_lever: Node2D = _bone_body.get_node(^"IKLever")
@onready var _tele: Node2D = %Telescope
@onready var _tube: Sprite2D = %Tube
@onready var _knob: Sprite2D = %Knob
@onready var _lever_knob: Marker2D = %LeverKnob
@onready var _window: ReelWindow = %ReelWindow
@onready var _reels: Array[Bone2D] = [_bone_body.get_node(^"Reel1"), _bone_body.get_node(^"Reel2"),
	_bone_body.get_node(^"Reel3")]
@onready var _reel_rest: Array[Vector2] = [_reels[0].position, _reels[1].position, _reels[2].position]
@onready var _hat: Bone2D = _bone_body.get_node(^"Marquee/Hat")
@onready var _hat_rest := _hat.position
@onready var _hat_art: Sprite2D = _hat.get_node(^"Art")
@onready var _topper: Bone2D = _hat.get_node(^"Topper")
@onready var _topper_rest := _topper.position
@onready var _hop: AnimationPlayer = %HopAnim
@onready var _boot_dust: Array[CPUParticles2D] = [%BootDustL, %BootDustR]
@onready var _marquee_art: Sprite2D = _bone_body.get_node(^"Marquee/Art")
@onready var _cab_art: Sprite2D = _bone_body.get_node(^"Art")
@onready var _mustache: Sprite2D = _bone_body.get_node(^"Marquee/Mustache/Art")
@onready var _door_art: Sprite2D = _bone_body.get_node(^"Door/Art")
@onready var _tally_art: Sprite2D = _bone_body.get_node(^"Door/GasTally")
@onready var _glass: Sprite2D = %Glass
@onready var _aim: Marker2D = %AimMark
@onready var _look: Marker2D = %LookMark
@onready var _siren: AnimationPlayer = %Siren
@onready var _slot: AnimationPlayer = %SlotAnim
@onready var _bunny: AnimationPlayer = %BunnyAnim
@onready var _sparks: CPUParticles2D = %Sparks
@onready var _leak: CPUParticles2D = %Leak
@onready var _fountain: CPUParticles2D = %Fountain
@onready var _confetti: CPUParticles2D = %Confetti
@onready var _lamps: Array[Sprite2D] = [_bone_body.get_node(^"HoldLamp1"), _bone_body.get_node(^"HoldLamp2"),
	_bone_body.get_node(^"HoldLamp3")]


func _ready() -> void:
	super()
	process_priority = 50
	var stack := _rig.get_modification_stack()
	if stack:
		stack.enabled = false
	_form_frames()
	_lever()
	var route := _move.get_animation(&"route")
	for track in route.get_track_count():
		if route.track_get_type(track) == Animation.TYPE_METHOD:
			for k in route.track_get_key_count(track):
				_takeoffs.append(route.track_get_key_time(track, k))


func _process(delta: float) -> void:
	super(delta)
	if _point_at != Vector2.INF:
		var sh := _upper.global_position
		var at := _bone_body.to_local(sh + sh.direction_to(_point_at) * POINT_REACH)
		if absf(at.x) < POINT_WINDOW.x and at.y < POINT_WINDOW.y:
			at.y = POINT_WINDOW.y
		_ik_lever.global_position = _bone_body.to_global(at).round()
	_lever()
	_tally_art.visible = _door_art.frame == 0
	_crouch_ahead()


func _lever() -> void:
	var t := _bone_body.to_local(_ik_lever.global_position)
	var s := _upper.position
	var to := t - s
	var d := to.length()
	var a := to.angle()
	var e := s + Vector2.from_angle(a) * L1
	if d < L1 + L2 - 0.01 and d > absf(L2 - L1) + 0.01:
		var off := acos(clampf((L1 * L1 + d * d - L2 * L2) / (2.0 * L1 * d), -1.0, 1.0))
		var e1 := s + Vector2.from_angle(a + off) * L1
		var e2 := s + Vector2.from_angle(a - off) * L1
		e = e1 if e1.x - e1.y * 0.25 >= e2.x - e2.y * 0.25 else e2
	_upper.rotation = (e - s).angle()
	_rod.rotation = (t - e).angle() + PI / 2.0 - _upper.rotation
	var tube := roundf(clampf(d - L1 - L2, 0.0, TUBE_MAX))
	_tele.position = Vector2(0, -L2 - tube)
	_tube.visible = tube >= 1.0
	if _tube.visible:
		_tube.region_rect = Rect2(0, 0, 3, tube)
		_tube.offset = Vector2(-1, -tube)
	_knob.rotation = -(_upper.rotation + _rod.rotation)


func _crouch_ahead() -> void:
	if dead or _move.speed_scale == 0.0 or not _move.is_playing() or _hop.is_playing():
		return
	var at := _move.current_animation_position
	for t in _takeoffs:
		if t > at and t - at <= HOP_CROUCH and t != _crouched_for:
			_crouched_for = t
			_hop.play(&"crouch")
			return


func route_hop(_air: float) -> void:
	if dead or _attack.current_animation in [&"death", &"intro"]:
		return
	_hop.stop()
	_hop.play(&"hop")


func hop_land() -> void:
	for d in _boot_dust:
		d.restart()
	sfx("Clank")


func plant() -> void:
	_move.pause()


func clear_floor() -> void:
	reach("Lever", 0.0)
	_point_at = Vector2.INF
	_face_watch(null)
	if not dead:
		_move.play()


func idle_tick() -> void:
	_window.idle_tick()


func crank() -> void:
	sfx("Whirr")


func cock(on: bool) -> void:
	_cocked = on
	if on and not _lever_knob.is_in_group(&"toot_target"):
		_lever_knob.add_to_group(&"toot_target")
	elif not on and _lever_knob.is_in_group(&"toot_target"):
		_lever_knob.remove_from_group(&"toot_target")


func tooted(dir: Vector2, _charge: float) -> int:
	if not _cocked or dead:
		return 0
	boing(dir)
	return 1


func boing(dir := Vector2.UP) -> void:
	var at := _lever_knob.global_position
	cock(false)
	sfx("Boing")
	_react(&"hurt", 0.4)
	take_damage(30.0, at, dir, true)
	counter(live_attack, at)


func yank() -> void:
	cock(false)
	_held = false
	_window.spin(_roll_stops())
	sfx("Boing")
	sfx("Whirr")
	Juice.shake(0.12)
	Juice.kick(Vector2.DOWN, 1.0)


func reel_slow(k: int) -> void:
	_window.slow(k)


func reel_clunk(k: int) -> void:
	_syms[k] = _window.clunk(k)
	_clunk_beat(k)
	_read(k)
	if k == 2:
		Juice.kick(Vector2.DOWN, 1.0)


func _clunk_beat(k: int) -> void:
	sfx("Clank")
	_face_watch(null)
	_reels[k].position += Vector2(0, 1)
	_tick()
	create_tween().tween_callback(_unjolt.bind(k)).set_delay(BEAT_DRAW)


func _unjolt(k: int) -> void:
	var hung := (_reels[k].get_node(^"Spring") as CanvasItem).visible
	_reels[k].position = _reel_rest[k] + Vector2(0, REEL_HANG[k] if hung else 0)
	_tick()


func _read(k: int) -> void:
	var sym := _syms[k]
	if k == 0:
		var mood: StringName = {&"cherry": &"chew", &"lemon": &"sour", &"grape": &"puff", &"gas": &"queasy",
			&"star": &"grin"}.get(sym, &"idle")
		face(mood)
		if sym == &"star":
			get_tree().create_timer(0.35, false).timeout.connect(func() -> void:
				if _syms[0] == &"star" and not dead:
					face("puff"))
	elif k == 1:
		_mustache.frame = {&"bar": 0, &"bar2": 1, &"bar3": 2, &"gas": 3, &"star": 2}.get(sym, 0)


func reads_off() -> void:
	_mustache.frame = 0
	_hat.position = _hat_rest
	_face_watch(null)


func _roll_stops() -> Array:
	return [rng.randi_range(0, 11), rng.randi_range(0, 11), rng.randi_range(0, 11)]


func pull_resolve() -> void:
	_lock()
	var gas := _syms.count(&"gas")
	var stars := _syms.count(&"star")
	if gas == 3:
		_attack.play(&"pull_bust")
	elif phase >= 2 and not _held and (gas == 1 or stars == 2):
		_held = true
		_attack.play(&"pull_hold")
	elif stars == 3:
		_attack.play(&"pull_jackpot")
	else:
		_attack.play(&"pull_fire")


func hat_read() -> void:
	var sym := _syms[2]
	if _hops:
		_hops.kill()
	_hat.position = _hat_rest
	if sym == &"gas":
		_hat.position = _hat_rest + Vector2(0, 2)
		sfx("Ding")
		return
	_hop_hat(_count(sym), 3, true)
	if sym == &"star":
		_flash_topper(0.4)


func volley(i: int) -> void:
	var n := _count(_syms[2])
	if i >= n:
		return
	_fire_recipe(_syms[0], _syms[1], _syms[2], _aim.global_position)
	_lock()
	if i == n - 1 and _attack.current_animation == &"pull_fire":
		_skip(2.39)


func jack_volley(_i: int) -> void:
	_fire_recipe(&"grape", &"bar3", &"bell3", _aim.global_position)
	_lock()


func jackpot() -> void:
	_siren.play(&"spin")
	_confetti.restart()
	sfx("Buzz")
	_hop_hat(3)
	Juice.shake(0.25)
	Juice.kick(Vector2.UP, 2.0)


func lock() -> void:
	_lock()


func whoop() -> void:
	_lock()
	_hop_hat(1, 5)


func _lock() -> void:
	if is_instance_valid(_player):
		_aim.global_position = _player.global_position


func hold() -> void:
	var free := 2
	var worst := 99
	for k in 3:
		var r := _window.rank(_syms[k])
		if r <= worst:
			worst = r
			free = k
	var keep := [true, true, true]
	keep[free] = false
	_respin = [free]
	_respun = false
	_window.hold(keep)
	sfx("Clank")


func respin() -> void:
	cock(false)
	_respun = true
	for k in _respin:
		_window.spin_one(k, rng.randi_range(0, 11))
	sfx("Boing")
	sfx("Whirr")
	Juice.kick(Vector2.DOWN, 1.0)


func hold_slow(i: int) -> void:
	if i == 0:
		_window.close_hold()
	if i < _respin.size():
		_window.slow(_respin[i], i == 0)


func hold_clunk(i: int) -> void:
	if i < _respin.size():
		var k := _respin[i]
		_syms[k] = _window.clunk(k)
		_clunk_beat(k)
		_read(k)


func hold_resolve(i: int) -> void:
	if i == _respin.size() - 1:
		_window.lamps_off()
		pull_resolve()


func _on_lamp_broken(k: int) -> void:
	sfx("Pop")
	Juice.spawn(LAMP_SHARDS, _lamps[k].global_position + Vector2(3, 2))
	_react(&"worried", 0.5)
	if k in _respin:
		return
	_respin.append(k)
	if _respun:
		_window.spin_one(k, rng.randi_range(0, 11))


func _on_reel_nudged(_k: int, before: StringName, after: StringName) -> void:
	sfx("Clank")
	if after == &"gas" or _window.rank(after) < _window.rank(before):
		_react(&"worried", 0.4)


func _on_reel_teetering(_k: int, sym: StringName) -> void:
	_face_watch(_window)
	if sym == &"gas":
		_react(&"worried", 0.3)
	elif sym == &"star" or _window.rank(sym) >= 3:
		_react(&"smug", 0.3)


func _on_reel_foiled(k: int) -> void:
	_window.land_on(k, &"gas")
	sfx("Clank")
	_react(&"worried", 0.5)


func feed() -> void:
	if dead:
		return
	var k := _window.feed()
	if k < 0:
		_slot.play(&"burp")
		return
	_slot.play(&"gulp")
	sfx("Chomp")
	_puff_at(_reels[k].get_node(^"Mark").global_position, GAS_TINT, -PI / 2.0, 0.05)


func _count(sym: StringName) -> int:
	return {&"bell": 1, &"bell2": 2, &"bell3": 3, &"star": 3, &"gas": 1}.get(sym, 1)


func _fire_recipe(what: StringName, spread: StringName, count: StringName, aim: Vector2) -> void:
	if what == &"star":
		what = &"grape"
	if spread == &"star":
		spread = &"bar3"
	var mouth := _from_floor(_mouth.global_position)
	_lift = mouth.y - _mouth.global_position.y
	var to := aim - mouth
	if to.length() < 8.0:
		to = Vector2.DOWN * 8.0
	var slow := (0.6 if spread == &"gas" else 1.0) * (0.5 if count == &"gas" else 1.0)
	var files: Array = []
	match spread:
		&"bar2":
			var side := to.normalized().orthogonal()
			files = [[mouth - side * 5.0, aim - side * BAR2_GAP, -1.0], [mouth + side * 5.0, aim + side * BAR2_GAP, 1.0]]
		&"bar3":
			for k in [-1.0, 0.0, 1.0]:
				files.append([mouth, mouth + to.rotated(deg_to_rad(BAR3_DEG) * k), k])
		_:
			files = [[mouth, aim, 0.0]]
	if files.size() != 2:
		_lemon_side = -_lemon_side
	var idx := clampi(phase - 1, 0, 2)
	var first_angle := NAN
	for f: Array in files:
		var from: Vector2 = f[0]
		var at: Vector2 = f[1]
		var side: float = f[2]
		var a := from.direction_to(at).angle()
		if is_nan(first_angle):
			first_angle = a
		var d := from.distance_to(at)
		match what:
			&"cherry":
				for i in CHERRY_N[idx]:
					var b := _shoot(&"cherry_pair", a, maxf(CHERRY_SPEED * slow, 28.0), from, _m({delay = DRIBBLE * i}))
					var fork := d - FORK_BEFORE if d >= 2.0 * FORK_BEFORE else d * 0.5
					_at_point(b, from + from.direction_to(at) * fork, &"fork")
			&"lemon":
				var c := LEMON_CURVE * (signf(side) if side != 0.0 else _lemon_side)
				for i in LEMON_N[idx]:
					_lemon(from, at, c, maxf(LEMON_SPEED * slow, 28.0), DRIBBLE * i)
			&"grape":
				_bunch(from, at, maxf(BUNCH_SPEED * slow, 28.0))
			_:
				for i in GAS_N:
					_shoot(&"gas", a, maxf(GAS_SPEED * slow, 20.0), from,
						_m({delay = DRIBBLE * i, wave_amp = 2.0, wave_hz = 1.5}))
	_lift = 0.0
	_spout({&"cherry": &"cherry", &"lemon": &"lemon", &"grape": &"grape"}.get(what, &"gas"), _mouth, first_angle)
	sfx("Gas")
	Juice.kick(Vector2.from_angle(first_angle), 1.5)


func _lemon(from: Vector2, at: Vector2, c: float, speed: float, delay: float) -> Bullet:
	var v := speed * _speed_mult()
	var d := from.distance_to(at)
	var lead := minf(asin(clampf(d * absf(c) / (2.0 * v), 0.0, 1.0)), 0.8)
	var b := _shoot(&"lemon", from.direction_to(at).angle() - signf(c) * lead, speed, from,
		_m({curve = c, delay = delay}))
	(b.get_node(^"Sprite") as AnimatedSprite2D).flip_v = c < 0.0
	return b


func _bunch(from: Vector2, at: Vector2, speed: float) -> void:
	var d := from.distance_to(at)
	var stop := d - BUNCH_SHORT if d >= 50.0 else d * 0.5
	var b := _shoot(&"grape_bunch", from.direction_to(at).angle(), speed, from, _m({}))
	var v := b.velocity.length()
	b.accel = -v * v / (2.0 * maxf(stop, 4.0))
	_at_point(b, from + from.direction_to(at) * maxf(stop, 4.0), &"stop", at)


func _physics_process(delta: float) -> void:
	_draw_left -= delta
	_run_pending(delta)
	_run_kinks()
	_run_bars()


func _run_pending(delta: float) -> void:
	for p: Dictionary in _pending.duplicate():
		var b = p.b
		if not is_instance_valid(b) or b.is_queued_for_deletion() or b.reflected:
			_pending.erase(p)
			continue
		if p.has(&"t"):
			p.t -= delta
			if p.t > 0.0:
				continue
		elif (p.at - b.global_position).dot(p.dir) > 0.0:
			continue
		_pending.erase(p)
		match p.what:
			&"fork":
				_fork(b, FORK_DEG, p.at)
			&"stop":
				b.velocity = Vector2.ZERO
				b.accel = 0.0
				b._base = p.at.round()
				b.position = b._base
				(b.get_node(^"Sprite") as AnimatedSprite2D).play(&"grape_bunch_swell")
				_pending.append({b = b, t = BUNCH_SWELL, what = &"pop", aim = p.aim})
			&"pop":
				_pop_bunch(b, p.aim)


func _at_point(b: Bullet, at: Vector2, what: StringName, aim := Vector2.ZERO) -> void:
	_pending.append({b = b, at = at, dir = b.velocity.normalized(), what = what, aim = aim})


func _fork(b: Bullet, deg: float, at: Vector2) -> void:
	var v := b.velocity
	var id := b.attack_id
	Juice.spawn(STEM, at.round())
	b.pop()
	for s in [-1.0, 1.0]:
		var c := _shoot(&"cherry", v.angle() + deg_to_rad(deg) * s, v.length() / _speed_mult(), at)
		c.attack_id = id


func _pop_bunch(b: Bullet, aim: Vector2) -> void:
	var at := b.global_position
	var id := b.attack_id
	var n: int = GRAPES_N[clampi(phase - 1, 0, 2)]
	var a := at.direction_to(aim).angle() if at.distance_to(aim) > 1.0 else PI / 2.0
	b.pop()
	_grape_cone(at, a, n, id)


func _grape_cone(at: Vector2, a: float, n: int, id: int) -> void:
	var cone := deg_to_rad(GRAPE_CONE)
	for i in n:
		var g := _shoot(&"grape", a - cone + 2.0 * cone * i / maxf(n - 1, 1), GRAPE_SPEED, at)
		g.attack_id = id
	_spout(&"grape", _fx, a, 0.05, at)


func bust() -> void:
	_busting = true
	sfx("Gas")


func bust_spew() -> void:
	sfx("Ding")
	Juice.shake(0.2)
	Juice.kick(Vector2.DOWN, 1.5)
	var n := CHEATER_PILE if _cheater else BUST_PILE[clampi(phase - 1, 0, 2)]
	var mouth := _mouth.global_position
	var me := _player.global_position if is_instance_valid(_player) else mouth + Vector2(0, 60)
	var toward := mouth.direction_to(me).angle()
	var room := FLOOR.grow(-6.0)
	for i in n:
		var land := mouth
		for tries in 8:
			var a := toward + deg_to_rad(lerpf(-50.0, 50.0, (i + rng.randf()) / n))
			land = (mouth + Vector2.from_angle(a) * rng.randf_range(24.0, 64.0)).clamp(room.position, room.end)
			if land.distance_to(me) >= 10.0:
				break
		var b := _shoot(&"bust_coin", 0.0, 0.0, mouth)
		b.attack_id = -1
		b.delay = 0.3 + 0.02 * i
		b._base = land.round()
		_bust_coins.append(b)
		_hop_coin(b, mouth, land.round(), 0.02 * i)
	_spout(&"coin", _mouth, toward, 0.05)


func _hop_coin(b: Bullet, from: Vector2, to: Vector2, wait: float) -> void:
	var tw := b.create_tween()
	if wait > 0.0:
		tw.tween_interval(wait)
	tw.tween_method(func(t: float) -> void:
		if not b.reflected:
			b.position = (from.lerp(to, t) + Vector2(0, -14.0 * 4.0 * t * (1.0 - t))).round(), 0.0, 1.0, 0.25)


func bust_collect() -> void:
	_busting = false
	_cheater = false
	_clear_bust_coins()
	_slot.play(&"burp")


func _clear_bust_coins() -> void:
	for b in _bust_coins:
		if is_instance_valid(b) and not b.reflected:
			Juice.spawn(COIN_POP, b.global_position.round())
			b.pop()
	_bust_coins.clear()


func _can_stagger() -> bool:
	return super() and not _busting


func roll_grab() -> void:
	sfx("Step")


func bonk() -> void:
	sfx("Bonk")
	Juice.shake(0.1)
	Juice.kick(Vector2.DOWN, 1.0)


func roll_cock() -> void:
	reach("Lever", 0.0)
	_face_watch(null)


func roll_throw() -> void:
	reach("Lever", 0.0)
	var from := _lever_knob.global_position
	var to := _on_floor(_player.global_position)
	var u := from.direction_to(to) if from.distance_to(to) > 1.0 else Vector2.DOWN
	var lob: BanditLob = ROLL_LOB.instantiate()
	lob.kind = &"roll"
	_release(lob, from)
	lob.position = to
	lob.flight = 0.9
	lob.height = 20.0
	lob.dir = u
	lob.attack_id = live_attack
	lob.landed.connect(_unzip.bind(u, live_attack))
	_fx.add_child(lob)
	_face_watch(lob.get_node(^"Sprite"))
	_spout(&"coin", _lever_knob, u.angle())
	sfx("Whoosh")


func _unzip(at: Vector2, u: Vector2, attack: int) -> void:
	if dead:
		return
	_face_watch(null)
	var fx := Juice.spawn(UNZIP, at.round())
	if fx:
		fx.rotation = roundf(u.angle() / (PI / 2.0)) * (PI / 2.0)
	sfx("Crack")
	var k: int = ROLL_SHEET[clampi(phase - 1, 0, 2)]
	var n := u.orthogonal()
	for s in [-1.0, 1.0]:
		for i in k:
			var off := lerpf(-8.0, 8.0, float(i) / maxf(k - 1, 1))
			var turn := deg_to_rad(off / 8.0 * 12.0)
			var dir: Vector2 = (n * s * cos(turn) + u * sin(turn)).normalized()
			var c := _shoot(&"coin", dir.angle(), ROLL_COIN_SPEED, at + u * off + n * s * 3.0)
			c.attack_id = attack


func square_up() -> void:
	_bunny.play(&"tumble")
	_bunny.seek(0.0, true)
	sfx("Thud")


func twitch(_i: int) -> void:
	sfx("Step")


func draw_aim() -> void:
	_lock()
	_face_watch(_aim)


func draw() -> void:
	var knob := _lever_knob.global_position
	var from := _from_floor(knob)
	var a := from.direction_to(_aim.global_position).angle()
	_lift = from.y - knob.y
	_draw_coin = _shoot(&"draw_coin", a, DRAW_SPEED, from, _m({}))
	_lift = 0.0
	_draw_left = DRAW_WAIT
	_blows = 0
	_spout(&"coin", _lever_knob, a)
	sfx("Click")
	Juice.kick(Vector2.from_angle(a), 1.5)


func blow() -> void:
	var w := Juice.spawn(WISP, _lever_knob.global_position.round() + Vector2(0, -5))
	if w:
		w.z_index = 9


func draw_wait() -> void:
	var out := is_instance_valid(_draw_coin) and not _draw_coin.is_queued_for_deletion()
	if out and _draw_left > 0.0:
		_blows += 1
		if _blows % 2 == 0:
			blow()
		_skip(2.85, true)


func fan(i: int) -> void:
	var n := 3 + phase
	if i >= n:
		return
	var knob := _lever_knob.global_position
	var from := _from_floor(knob)
	var base := from.direction_to(_aim.global_position).angle()
	var a := base + deg_to_rad(-24.0 + 48.0 * i / (n - 1))
	_lift = from.y - knob.y
	_shoot(&"coin", a, FAN_SPEED, from, _m({}))
	_lift = 0.0
	_spout(&"coin", _lever_knob, a)
	sfx("Whirr")


func holster() -> void:
	reach("Lever", 0.0)
	_face_watch(null)


func hat_off(at: Vector2) -> void:
	if dead:
		return
	take_damage(60.0, at, Vector2.UP, true)
	if _attack.current_animation == &"countered":
		_attack.play(&"countered_hat")


func hat_thud() -> void:
	var d := Juice.spawn(DUST, _hat.global_position.round(), &"trails_layer")
	if d:
		d.modulate = SAWDUST
	Juice.shake(0.12)


func bags_roll() -> void:
	var fruits: Array[StringName] = [&"cherry", &"lemon", &"grape"]
	_bag_fruit.clear()
	_bag_fat.clear()
	for i in 3:
		_bag_fruit.append(rng_pick(fruits))
		_bag_fat.append(-1.0 if rng.randf() < 0.5 else 1.0)
	if _bag_fruit[0] == _bag_fruit[1] and _bag_fruit[1] == _bag_fruit[2]:
		var others := fruits.filter(func(f: StringName) -> bool: return f != _bag_fruit[0])
		_bag_fruit[2] = rng_pick(others)
	_bags = [null, null, null]


func bag_haul(_k: int) -> void:
	sfx("Step")


func bag_lob(k: int) -> void:
	if _bag_fruit.size() < 3:
		bags_roll()
	if k == 0:
		var p := _on_floor(_player.global_position)
		var mouth := _mouth.global_position
		_bag_u = mouth.direction_to(p) if mouth.distance_to(p) > 1.0 else Vector2.DOWN
		var r := _bag_u.orthogonal()
		var room := FLOOR.grow(-10.0)
		var spots: Array[Vector2] = [p - r * BAG_GAP, p, p + r * BAG_GAP]
		for i in 40:
			var push := Vector2.ZERO
			for s in spots:
				push += s.clamp(room.position, room.end) - s
			if push.is_zero_approx():
				break
			var along := r * signf(push.dot(r)) * 2.0
			for j in 3:
				spots[j] += along
		for j in 3:
			spots[j] = spots[j].clamp(room.position, room.end)
		spots.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
		_bag_spots = spots
	reach("Lever", 0.1)
	var fruit := _bag_fruit[k]
	var lob: BanditLob = BAG_LOB.instantiate()
	lob.kind = StringName("bag_%s_turn" % fruit)
	_release(lob, _lever_knob.global_position)
	lob.position = _bag_spots[k]
	lob.flight = 0.8
	lob.height = 50.0
	lob.flip = _lemon_flip(k)
	lob.attack_id = live_attack
	lob.landed.connect(_bag_landed.bind(k, live_attack))
	_fx.add_child(lob)
	sfx("Whoosh")


func _lemon_flip(k: int) -> bool:
	return _bag_fruit[k] == &"lemon" and (_bag_u.orthogonal() * _bag_fat[k]).x < 0.0


func _bag_landed(at: Vector2, k: int, attack: int) -> void:
	if dead:
		return
	var b := _shoot(&"bag", 0.0, 0.0, at.round())
	b.attack_id = attack
	var spr := b.get_node(^"Sprite") as AnimatedSprite2D
	spr.play(StringName("bag_%s" % _bag_fruit[k]))
	spr.flip_h = _lemon_flip(k)
	_bags[k] = b


func bag_wobble(k: int) -> void:
	reach("Lever", 0.0)
	var b := _bag(k)
	_point_at = b.global_position if b else Vector2.INF
	_tick()
	if b:
		(b.get_node(^"Sprite") as AnimatedSprite2D).play(StringName("bag_%s_wobble" % _bag_fruit[k]))
		_face_watch(b)


func bag_burst(k: int) -> void:
	sfx("Crack")
	var b := _bag(k)
	if not b:
		return
	var at := b.global_position
	var id := b.attack_id
	var fx := Juice.spawn(SHRED, at.round())
	if fx:
		fx.z_index = 4
	b.pop()
	_bags[k] = null
	if k == 2:
		_point_at = Vector2.INF
	sfx("Boom")
	Juice.shake(0.15)
	var p := clampi(phase - 2, 0, 1)
	var r := _bag_u.orthogonal()
	match _bag_fruit[k]:
		&"cherry":
			for s in [-1.0, 1.0]:
				for i in BAG_FRUIT[p]:
					var c := _shoot(&"cherry_pair", (r * s).angle(), CHERRY_SPEED, at, {delay = DRIBBLE * i})
					c.attack_id = id
					_at_point(c, at + r * s * BAG_FORK, &"fork")
		&"lemon":
			for s in [-1.0, 1.0]:
				var travel: Vector2 = _bag_u * s
				var c := LEMON_CURVE * _bag_fat[k] * (-1.0 if s > 0.0 else 1.0)
				for i in BAG_FRUIT[p]:
					var l := _shoot(&"lemon", travel.angle(), LEMON_SPEED, at, {curve = c, delay = DRIBBLE * i})
					(l.get_node(^"Sprite") as AnimatedSprite2D).flip_v = c < 0.0
					l.attack_id = id
		_:
			_grape_cone(at, (-_bag_u).angle(), BAG_GRAPES[p], id)
	_face_watch(null)


func _bag(k: int) -> Bullet:
	var b: Variant = _bags[k] if k < _bags.size() else null
	if is_instance_valid(b) and b is Bullet and not (b as Bullet).reflected and not (b as Bullet).is_queued_for_deletion():
		return b
	return null


func _deflate_bags() -> void:
	for k in _bags.size():
		var b := _bag(k)
		if b:
			Juice.spawn(SHRED, b.global_position.round())
			b.pop()
	_bags = [null, null, null]


func squat() -> void:
	sfx("Step")
	_bars_cut = false


func tray_floor() -> void:
	Juice.shake(0.25)
	Juice.kick(Vector2.DOWN, 2.0)
	_dust_ring(0)
	arena_react(&"thud")


func bar_shove(i: int) -> void:
	var n := 5 if phase >= 3 else 4
	if i >= n:
		return
	var mouth := _mouth.global_position
	if i == 0:
		_bars.clear()
		var p := _player.global_position
		_bar_dir = mouth.direction_to(p) if mouth.distance_to(p) > 1.0 else Vector2.DOWN
		var d := clampf(mouth.distance_to(p), 30.0, 120.0)
		_bar_stop = (mouth + _bar_dir * d).clamp(FLOOR.grow(-8.0).position, FLOOR.grow(-8.0).end)
		_bar_dir = mouth.direction_to(_bar_stop)
	var dist := mouth.distance_to(_bar_stop)
	var v0 := minf(BAR_MAX, 2.0 * dist / 0.9)
	var b := _shoot(&"bar", _bar_dir.angle(), 0.0, mouth)
	b.velocity = _bar_dir * v0
	b.accel = -v0 * v0 / (2.0 * dist)
	_bars.append({b = b, state = &"skate", struck = false})
	_spout(&"bar", _mouth, _bar_dir.angle())
	sfx("Whoosh")
	Juice.kick(_bar_dir, 1.0)


func bars_skip() -> void:
	if phase < 3:
		_skip(3.85)


func bars_wait() -> void:
	for e: Dictionary in _bars:
		if e.state == &"skate" and is_instance_valid(e.b):
			return
	_skip(5.5)


func bars_clear() -> void:
	for e: Dictionary in _bars:
		var b = e.b
		if e.state == &"stop" and is_instance_valid(b) and not b.reflected:
			b.pop()
	_bars_cut = true


func _run_bars() -> void:
	for e: Dictionary in _bars.duplicate():
		var b = e.b
		if not is_instance_valid(b) or b.is_queued_for_deletion() or b.reflected:
			_bars.erase(e)
			continue
		if e.state != &"skate":
			continue
		var left: float = (_bar_stop - b.global_position).dot(_bar_dir)
		if left <= BAR_STRIKE and not e.struck:
			e.struck = true
			for w: Dictionary in _bars:
				var wb = w.b
				if w == e or not is_instance_valid(wb) or wb.reflected:
					continue
				var ahead: bool = w.state == &"skate" and (_bar_stop - wb.global_position).dot(_bar_dir) < left
				if w.state == &"stop" or ahead:
					w.state = &"struck"
					wb._base = _bar_stop
					wb.global_position = _bar_stop
					wb.velocity = _bar_dir * BAR_FAST * _speed_mult()
					wb.accel = 0.0
					wb.set_deferred(&"collision_layer", 4)
					sfx("Clank")
					Juice.shake(0.12)
					Juice.kick(_bar_dir, 1.0)
		if b.velocity.length() < BAR_HURT and b.collision_layer != 0:
			b.set_deferred(&"collision_layer", 0)
		if left <= 0.5 or b.velocity.length() <= 4.5:
			b._base = _bar_stop
			b.global_position = _bar_stop
			b.velocity = Vector2.ZERO
			b.accel = 0.0
			b.set_deferred(&"collision_layer", 0)
			e.state = &"stop"
			if _bars_cut:
				var tw: Tween = b.create_tween()
				tw.tween_interval(0.4)
				tw.tween_callback(func() -> void:
					if not b.reflected:
						b.pop())


func rig_start() -> void:
	_window.spin(_roll_stops())
	_window.sevens_off()
	sfx("Boing")
	sfx("Whirr")


func glance(side: int) -> void:
	if side == 0:
		_face_watch(null)
		return
	_look.global_position = _body.global_position + Vector2(80.0 * side, -6.0)
	_face_watch(_look)


func boot_side() -> void:
	_window.land_all()
	sfx("Bonk")
	sfx("Clank")
	Juice.hitstop(0.04)
	Juice.shake(0.15)
	Juice.kick(Vector2.LEFT, 2.0)


func rig_reach(k: int) -> void:
	_face_watch(_reels[k].get_node(^"Mark"))


func foil_open(k: int, on: bool) -> void:
	_window.foil_open(k, on)


func seven_slap(k: int) -> void:
	_window.foil_open(k, false)
	if _window.foils[k]:
		sfx("Sizzle")
		_puff_at(_reels[k].get_node(^"Mark").global_position, GOLD, -PI / 2.0, 0.05)
		_react(&"worried", 0.5)
		return
	_window.rig_seven(k, true)
	_columns[k] = _player.global_position.x if is_instance_valid(_player) else 160.0
	sfx("Bonk")
	Juice.shake(0.12)
	Juice.kick(Vector2.DOWN, 1.0)


func seven_fire(k: int) -> void:
	if _window.foils[k]:
		return
	var mark := _reels[k].get_node(^"Mark") as Node2D
	var g := glow("seven_coin", 0.3, String(get_path_to(mark)))
	(g.get_node(^"Glow") as CanvasItem).modulate = GOLD
	var from := mark.global_position
	var x := _columns[k]
	var down := absf(x - from.x) < 8.0
	var a := PI / 2.0 if down else (0.0 if x > from.x else PI)
	for i in SEVEN_COINS:
		var b := _shoot(&"seven_coin", a, SEVEN_SPEED, from, {delay = SEVEN_GAP * i})
		b.attack_id = -1
		if not down:
			_kinks.append({b = b, x = x, s = signf(x - from.x)})
	_window.rig_seven(k, false)
	_spout(&"coin", mark, a)
	Juice.kick(Vector2.from_angle(a), 1.0)
	sfx("Whirr")


func _run_kinks() -> void:
	for e: Dictionary in _kinks.duplicate():
		var b = e.b
		if not is_instance_valid(b) or b.is_queued_for_deletion() or b.reflected:
			_kinks.erase(e)
			continue
		if (b._base.x - e.x) * e.s >= 0.0:
			b._base = Vector2(e.x, b._base.y)
			b.position = b._base
			b.velocity = Vector2(0.0, b.velocity.length())
			_kinks.erase(e)


func rig_check() -> void:
	if not (_window.foils[0] and _window.foils[1] and _window.foils[2]):
		return
	sfx("Buzz")
	_siren.play(&"spin")
	_cheater = true
	_attack.play(&"pull_bust")


func counter(id: int, at: Vector2) -> void:
	if _attack.current_animation == &"rigged":
		return
	super(id, at)


func recoil() -> void:
	var away := _player.global_position.direction_to(_body.global_position) if is_instance_valid(_player) \
		else Vector2.UP
	var tw := _tween_body()
	tw.tween_property(_body, ^"position", (away * 5.0).round(), 0.12).set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)
	tw.tween_property(_body, ^"position", Vector2.ZERO, 0.35).set_trans(Tween.TRANS_SINE)


func reel_jam() -> void:
	_window.jam()
	sfx("Clank")


func hiccup() -> void:
	var tw := create_tween()
	for i in 3:
		tw.tween_callback(func() -> void:
			var h := Juice.spawn(HICCUP, _mouth.global_position.round() + Vector2(randi_range(-6, 6), 0))
			if h:
				h.z_index = 9)
		tw.tween_interval(0.12)


func form_face() -> void:
	face("rage" if phase >= 3 else "squint")


func stagger_reels() -> void:
	_window.spin(_roll_stops())


func reels_land() -> void:
	_window.land_all()
	sfx("Clank")


func death_reels() -> void:
	_window.spin(_roll_stops())
	sfx("Whirr")


func death_clunk(k: int) -> void:
	_window.land_on(k, &"gas")
	sfx("Clank")


func topple_land() -> void:
	_body.position += LIE_AT
	_topple.position -= LIE_AT
	sfx("Thud")
	Juice.shake(0.7)
	Juice.kick(Vector2.DOWN, 3.0)
	_dust_ring(0)
	arena_react(&"thud")


func death_spray() -> void:
	_fountain.restart()
	sfx("Ding")
	_siren.play(&"spin")


func bulb_pop() -> void:
	sfx("Pop")
	_siren.play(&"off")


func intro_spin() -> void:
	_window.spin(_roll_stops())
	sfx("Boing")


func intro_clunk(k: int) -> void:
	if k < 2:
		_window.show_cell(k, _window.stops[k], &"star")
		_window.clunk(k)
	else:
		_window.land_on(k, &"gas")
	sfx("Clank")


func jolt() -> void:
	Juice.shake(0.3)
	Juice.kick(Vector2.RIGHT, 2.0)


func phase_burst() -> void:
	burst_ring(3, 8.0)


func reel_form(p: int) -> void:
	_window.set_form(p)


func form_part(part: String, p: int) -> void:
	match part:
		"glass":
			_glass.frame = clampi(p - 1, 0, 2)
			if p >= 3:
				Juice.spawn(GLASS_SHARDS, _glass.global_position.round() + Vector2(16, 10))
		"marquee":
			if p >= 3:
				%Flicker.play(&"flicker")
			else:
				_marquee_art.frame = p - 1
		"cabinet":
			_cab_form = p
			_cab_art.frame = clampi(p - 1, 0, 2)
			_rod_art.frame = clampi(p - 1, 0, 2)
		"bandana":
			_band_form = p
			_form_frames()
		"hat":
			_hat_form = p
			_form_frames()
		"reels":
			for k in 3:
				_reels[k].position = _reel_rest[k] + Vector2(0, REEL_HANG[k] if p >= 3 else 0)
				(_reels[k].get_node(^"Rim") as CanvasItem).visible = p >= 3
				(_reels[k].get_node(^"Spring") as CanvasItem).visible = p >= 3
			_sparks.emitting = p >= 3
		"fx":
			_leak.emitting = p >= 3


func grime_on() -> void:
	%Grime.emitting = true


func phase_spin() -> void:
	_window.spin(_roll_stops())


func siren_stuck() -> void:
	_siren.play(&"stuck")


func _form_frames() -> void:
	if not is_node_ready():
		return
	var ang := hat_ang + (HAT_TILT_P2 if _hat_form == 2 else 0.0)
	var turn := 0
	for i in HAT_ANG.size():
		if absf(HAT_ANG[i] - ang) < absf(HAT_ANG[turn] - ang) - 1e-4:
			turn = i
	var kind := 2 if hat_squash else (1 if hat_tip else 0)
	_hat_art.frame = ((_hat_form - 1) * 3 + kind) * HAT_ANG.size() + turn
	var a := HAT_ANG[turn]
	_topper.position = _topper_rest - TOPPER_REST + TOPPER_REST.rotated(a).round()
	%Bandana.frame = (_band_form - 1) + (3 if bandana_drop else 0)


func _on_phase(_p: int) -> void:
	get_tree().call_group(&"bandit_hazard", &"fizzle")
	_bars.clear()
	_kinks.clear()


func _on_interrupt() -> void:
	if _window.spinning():
		_window.jam()
	cock(false)
	_window.lamps_off()
	_window.foil_open(0, false)
	_window.foil_open(1, false)
	_window.foil_open(2, false)
	_window.sevens_off()
	_busting = false
	_cheater = false
	_clear_bust_coins()
	_deflate_bags()
	for h in get_tree().get_nodes_in_group(&"bandit_hazard"):
		h.fizzle()
	for e: Dictionary in _bars:
		var b = e.b
		if e.state == &"stop" and is_instance_valid(b) and not b.reflected:
			b.pop()
	_bars_cut = true
	_mustache.frame = 0
	hat_squash = false
	_lift = 0.0
	_point_at = Vector2.INF
	if _hops:
		_hops.kill()
	_hat.position = _hat_rest
	_siren.play(&"stuck" if _cab_form >= 3 else &"off")
	_face_watch(null)
	if not dead:
		_move.play()


func _tick() -> void:
	if _rig.has_method(&"tick"):
		_rig.call(&"tick")


func _face_watch(n: Node2D) -> void:
	if _face:
		_face.watch(n)


func _hop_hat(n: int, high := 3, ding := false) -> void:
	if _hops:
		_hops.kill()
	_hops = create_tween()
	for i in n:
		_hops.tween_callback(func() -> void:
			_hat.position = _hat_rest + Vector2(0, -high)
			_tick()
			if ding:
				sfx("Ding"))
		_hops.tween_interval(BEAT_DRAW)
		_hops.tween_callback(func() -> void:
			_hat.position = _hat_rest
			_tick())
		_hops.tween_interval(BEAT_DRAW)


func _flash_topper(hold_time: float) -> void:
	_siren.play(&"spin")
	get_tree().create_timer(hold_time, false).timeout.connect(func() -> void:
		if not dead and _siren.current_animation == &"spin":
			_siren.play(&"stuck" if _cab_form >= 3 else &"off"))


const LOOK := {
	&"cherry": [&"wet", Color("e43b44")], &"lemon": [&"wet", Color("fee761")],
	&"grape": [&"wet", Color("b55088")], &"gas": [&"dust", Color("63c74d")],
	&"coin": [&"dust", Color("c0cbdc")], &"bar": [&"dust", Color("feae34")],
	&"bag": [&"dust", Color("c28569")],
}


func _spout(look: StringName, src: Node, angle: float, skip := 0.05, at := Vector2.INF) -> void:
	var l: Array = LOOK.get(look, [&"dust", Color("c0cbdc")])
	var m: Node2D = MUZZLE.instantiate()
	m.theme = l[0]
	m.tint = l[1]
	m.skip = skip
	src.add_child(m)
	if at != Vector2.INF:
		m.global_position = at.round()
	m.global_rotation = angle


func _puff_at(at: Vector2, tint: Color, angle := -PI / 2.0, skip := 0.0) -> void:
	var m: Node2D = MUZZLE.instantiate()
	m.theme = &"dust"
	m.tint = tint
	_fx.add_child(m)
	m.global_position = at.round()
	m.global_rotation = angle
	if skip > 0.0:
		(m.get_node(^"Anim") as AnimationPlayer).advance(skip)


func _skip(t: float, back := false) -> void:
	var clip := _attack.current_animation
	(func() -> void:
		if _attack.current_animation == clip and (back or _attack.current_animation_position < t):
			_attack.seek(t, true)).call_deferred()


func _speed_mult() -> float:
	return (1.0 + 0.1 * (phase - 1)) * (1.0 + 0.08 * tier)


func _release(lob: BanditLob, at: Vector2) -> void:
	var floor_y := maxf(_body.global_position.y + SOLE_Y, at.y)
	lob.from = Vector2(at.x, floor_y)
	lob.lift = floor_y - at.y


func _from_floor(src: Vector2) -> Vector2:
	return Vector2(src.x, maxf(src.y, _body.global_position.y + SOLE_Y)).round()


func _m(mods: Dictionary) -> Dictionary:
	if _lift > 0.5:
		mods["height"] = _lift
		mods["height_fall"] = LIFT_FALL
	return mods


func _on_floor(p: Vector2) -> Vector2:
	return p.clamp(FLOOR.position, FLOOR.end)
