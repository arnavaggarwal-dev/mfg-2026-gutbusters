extends Boss

const SWARM := preload("res://scenes/bosses/bad_banana/swarm.tscn")
const PUFF := preload("res://scenes/bosses/bad_banana/stink_puff.tscn")
const FLOOR := Rect2(20, 30, 280, 138)
const ROOM := Rect2(-24, -24, 368, 228)
const PLAY := Rect2(6, 16, 308, 162)
const LURE_R := 56.0
const HALO_FORM: Array[int] = [6, 10, 16]
const IDLE_SOCKETS := [[1, 5, 8], [0, 2, 4, 6, 8, 11], [0, 1, 2, 3, 4, 6, 7, 9, 10, 11]]
enum { FRECKLE, BRUISE, SWOLLEN, DARK, POP }
const HANDS: Array[String] = ["FlapL", "FlapR"]
const GESTURES: Array[String] = ["hang", "droop", "curl", "hug", "out", "up", "low", "scratch", "fling", "lift"]
const CAPE_GESTURES: Array[String] = ["hang", "sway_l", "sway_r"]
const N_DIRS := 16
const CAPE_SWING := 3
const HOP_RISE := 7.0
const HOP_CROUCH := 0.1
const HOP_LAND := 0.12
const LEAN_MAX := 0.16
const HALO_R := Vector2(8.0, 3.0)
const TURN_TIME := 0.26
const TURN_RISE := 5.0
const LASSO := 2.0
const CONGA_SPEED := 100.0
const LORD_LOCK := 0.25
const LORD_DIVE := 0.85
const TAILS := {&"bruise": [4.6, 1.05], &"shoo": [10.0, 0.75], &"hive": [6.4, 0.65], &"conga": [8.0, 0.45],
	&"lord": [12.0, 0.65]}
const SPOT_SPEED := 55.0
const SPLAT := 1.2
const SPLAT_TIME := 0.3
const HOSE_TURN := 70.0
const HOSE_MAX := 1.25
const HOSE_SHARE := Vector3(0.1, 0.1, 0.16)
const BULGE_STEPS := 9
const BULGE_FROM := 0.7

@export var layouts := {}
@export var flap_tips: Array = []
@export var cape_tips: Array = []
@export var mirror_from: Array[Texture2D] = []
@export var mirror_to: Array[Texture2D] = []
var uncounterable: Array[StringName] = []

var _flap_at := {}
var _gesture := {}
var _cape_at: Variant = null
var _cape_dir := -1
var _lock_shake := {"FlapL": 0.0, "FlapR": 0.0}
var _locked := {"FlapL": false, "FlapR": false}
var _mirror := {}
var _unmirror := {}
var _tick := true
var _hops := PackedFloat32Array()
var _hop_air := 0.15
var _route_len := 16.0
var _held_bend := Vector3.ZERO
var _aim := Vector2.ZERO
var _aim2 := Vector2.ZERO
var _newest_puff: Node2D
var _halo_n := 6
var _halo_cap := 6.0
var _halo_t := 0.0
var _halo_fast := 0.0
var _halo_gone := -1.0
var _facing := 1.0
var _face_x := 1.0
var _turn := 1.0
var _turn_from := 1.0
var _lean := 0.0
var _sway_side := 0.0
var _sway_t := 9.0
var _picked := -1
var _chosen: Array = []
var _slid := {}
var _forms: Array[Dictionary] = []
var _slide_tween: Tween
var _shoo := {}
var _hive := {}
var _conga := {}
var _lord := {}
var _hose := 0.0
var _hose_kick := 0.0
var _squeezing := false
var _hose_bend := 0.0
var _bulging: Array[Dictionary] = []
var _squeeze_n := 0

@onready var _rig: Node2D = _visual.get_node(^"Rig")
@onready var _rig_rest := _rig.position
@onready var _base: Node2D = _rig.get_node(^"Base")
@onready var _bend_belly: Node2D = _base.get_node(^"BendBelly")
@onready var _belly: Node2D = _bend_belly.get_node(^"Belly")
@onready var _bend_tip: Node2D = _belly.get_node(^"BendTip")
@onready var _tip: Node2D = _bend_tip.get_node(^"Tip")
@onready var _cape: Node2D = _tip.get_node(^"Cape")
@onready var _flap := {"FlapL": _tip.get_node(^"FlapL"), "FlapR": _tip.get_node(^"FlapR")}
@onready var _lit_arts: Array[Sprite2D] = [_base.get_node(^"Art"), _belly.get_node(^"Art"), _tip.get_node(^"Art"),
	_cape.get_node(^"Art"), _flap.FlapL.get_node(^"Art"), _flap.FlapR.get_node(^"Art"),
	_tip.get_node(^"Face/Features"), _tip.get_node(^"Face/Lids")]
@onready var _crawlers: Array[Node] = _belly.get_node(^"Crawlers").get_children()
@onready var _shadow: Node2D = _body.get_node(^"Shadow")
@onready var _shadow_rest := [_shadow.position, _shadow.scale]
@onready var _spots: Array[Sprite2D] = []
@onready var _patch: Node2D = %PatchCentre
@onready var _halo: Node2D = %Halo
@onready var _halo_flies: Array[Node] = _halo.get_children()
@onready var _bulges: Array[Sprite2D] = [%Bulge1, %Bulge2]


func _ready() -> void:
	super()
	process_priority = 101
	for i in mirror_from.size():
		_mirror[mirror_from[i]] = mirror_to[i]
		_unmirror[mirror_to[i]] = mirror_from[i]
	_read_hops()
	for i in 12:
		_spots.append(get_node("%%Spot%d" % i))
	if _player and _player.has_signal(&"toot_released"):
		_player.toot_released.connect(_on_toot)
	_spots_rest()


func _process(delta: float) -> void:
	super(delta)
	_tick = _rig.call(&"will_tick")
	_aim_flaps()
	_drive_rig(delta)
	_drive_halo(delta)
	_drive_flaps(delta)
	_drive_cape()
	_drive_crawlers()
	_drive_mirror()
	if delta > 0.0:
		_shoo_tick(delta)
		_hive_tick(delta)
		_conga_tick()
		_squeeze_tick(delta)
		_tail_check()


func _physics_process(delta: float) -> void:
	_drive_forms(delta)
	_lord_tick(delta)


func _on_toot(from: Vector2, dir: Vector2, charge: float) -> void:
	if dead or not is_instance_valid(_fx):
		return
	var p: Node2D = PUFF.instantiate()
	p.position = from + dir.normalized() * lerpf(24.0, 42.0, charge)
	_fx.add_child(p)
	_newest_puff = p


func newest_puff() -> Node2D:
	if is_instance_valid(_newest_puff) and not _newest_puff.is_queued_for_deletion():
		return _newest_puff
	return null


func baited(puff: Node2D) -> void:
	if not puff.has_meta(&"baited"):
		puff.set_meta(&"baited", true)
		sfx("Pop")


func halo_point() -> Vector2:
	return _halo.global_position


func halo_form(p: int) -> void:
	_halo_n = 0 if p <= 0 else HALO_FORM[clampi(p - 1, 0, 2)]


func halo_fast(seconds: float) -> void:
	_halo_fast = seconds


func halo_abandon() -> void:
	_halo_gone = 0.0


func _flies_out() -> int:
	var n := 0
	for h in get_tree().get_nodes_in_group(&"banana_hazard"):
		n += h.out_count()
	if _lord.has("giant") and is_instance_valid(_lord.giant) and not _lord.giant.reflected:
		n += _lord.giant.flies
	return n


func _drive_halo(delta: float) -> void:
	_halo_t += delta * (3.0 if _halo_fast > 0.0 else 1.0)
	_halo_fast -= delta
	_halo_cap = move_toward(minf(_halo_cap, _halo_n), _halo_n, delta * 20.0)
	var shown := clampi(int(_halo_cap) - _flies_out(), 0, _halo_flies.size())
	if _halo_gone >= 0.0:
		_halo_gone += delta
	if not _tick:
		return
	for i in _halo_flies.size():
		var s: Sprite2D = _halo_flies[i]
		s.visible = i < shown
		var a := i * 2.4 + _halo_t * TAU * (0.9 + 0.7 * fposmod(i * 0.618, 1.0))
		var at := Vector2(cos(a) * HALO_R.x, sin(a) * HALO_R.y + roundf(sin(_halo_t * 30.0 + i)))
		if _halo_gone > 0.0:
			at += Vector2(sin(i * 1.7) * 30.0, -90.0) * minf(_halo_gone * (0.6 + 0.05 * i), 1.5)
		s.position = at.round()
		s.z_index = 4 if sin(a) > 0.0 else -1
		s.flip_h = sin(a) > 0.0
		s.frame = int(_halo_t * 12.0 + i) % 2


func _halo_spot(k: int) -> Vector2:
	var shown := clampi(int(_halo_cap) - _flies_out(), 0, _halo_flies.size())
	var s: Sprite2D = _halo_flies[posmod(shown - 1 - k, _halo_flies.size())]
	return s.global_position


func _new_swarm(at: Vector2, attack: int) -> Node2D:
	var sw = SWARM.instantiate()
	sw.boss = self
	sw.attack_id = attack
	sw.tempo = tempo()
	sw.mult = _speed_mult()
	sw.centre = at
	_fx.add_child(sw)
	return sw


func _swarm(n: int, ball_r := -1.0, kind := &"fly") -> Node2D:
	var sw = _new_swarm(_halo.global_position, live_attack)
	var r := ball_r if ball_r >= 0.0 else 4.0 + 0.25 * n
	for k in n:
		var f = _shoot(kind if k == 0 else &"fly", -PI / 2.0, 6.0, _halo_spot(0))
		sw.add(f, r, rng)
	return sw


func swarm_home() -> void:
	for h in get_tree().get_nodes_in_group(&"banana_hazard"):
		if h.attack_id == live_attack:
			h.scatter()
	_shoo.clear()
	_hive.clear()
	_conga.clear()
	if _lord.has("giant"):
		_lord_break()


func _ball_spot() -> Vector2:
	var h := _halo.global_position
	var me := _player.global_position
	var side := signf(me.x - h.x)
	side = side if side != 0.0 else 1.0
	var at := _ball_at(h, side)
	return _ball_at(h, -side) if at.distance_to(me) < 28.0 else at


static func _ball_at(h: Vector2, side: float) -> Vector2:
	var at := h + Vector2(side * 24.0, 6.0)
	return Vector2(clampf(at.x, 16.0, 304.0), maxf(at.y, 16.0))


func behind_body(p: Vector2) -> bool:
	return Rect2(_body.global_position + Vector2(-18.0, -58.0), Vector2(36.0, 84.0)).has_point(p)


func _watch(n: Node2D) -> void:
	if _face:
		_face.watch(n)


func _read_hops() -> void:
	var a := _move.get_animation(&"route")
	if not a:
		return
	_route_len = a.length
	for t in a.get_track_count():
		if a.track_get_type(t) != Animation.TYPE_METHOD:
			continue
		for k in a.track_get_key_count(t):
			_hops.append(a.track_get_key_time(t, k))
			var args: Array = a.method_track_get_params(t, k)
			if not args.is_empty():
				_hop_air = args[0]


func _hop_state() -> Vector2:
	if _hops.is_empty() or _move.speed_scale == 0.0 or not _move.is_playing() or dead 			or not String(_attack.current_animation).begins_with("idle"):
		return Vector2.ZERO
	var pos := _move.current_animation_position
	var j := _hops.bsearch(pos, false) - 1
	var since := pos - _hops[j] if j >= 0 else pos + _route_len - _hops[_hops.size() - 1]
	var next := _hops[j + 1] if j + 1 < _hops.size() else _hops[0] + _route_len
	var until := next - pos
	if since < _hop_air:
		return Vector2(2, since / _hop_air)
	if since < _hop_air + HOP_LAND:
		return Vector2(3, (since - _hop_air) / HOP_LAND)
	if until < HOP_CROUCH:
		return Vector2(1, 1.0 - until / HOP_CROUCH)
	return Vector2.ZERO


func _drive_rig(delta: float) -> void:
	if delta <= 0.0:
		return
	var hop := _hop_state()
	var rise := 0.0
	var sq := Vector2.ONE
	for hand: String in HANDS:
		if String(_gesture.get(hand, "")).begins_with("_"):
			_gesture.erase(hand)
	match int(hop.x):
		1:
			sq = Vector2(1.08, 0.92)
			_hop_flaps("droop")
		2:
			rise = sin(PI * hop.y) * HOP_RISE
			sq = Vector2(0.94, 1.06) if hop.y < 0.5 else Vector2.ONE
			_hop_flaps("lift")
		3:
			sq = Vector2(1.08, 0.92)
			_hop_flaps("droop")
	var facing_now := _facing
	if _turn < 1.0:
		_turn = minf(_turn + delta * tempo() / TURN_TIME, 1.0)
		var u := _turn
		rise = maxf(rise, sin(PI * clampf((u - 0.2) / 0.6, 0.0, 1.0)) * TURN_RISE)
		if u < 0.2 or u > 0.8:
			sq = Vector2(1.08, 0.92)
		else:
			sq = Vector2(0.94, 1.06)
		facing_now = _turn_from if u < 0.5 else _facing
	if facing_now != _face_x:
		_face_x = facing_now
		_snap_springs.call_deferred()
	_rig.scale = Vector2(_face_x * sq.x, sq.y)
	_rig.position = _rig_rest + Vector2(0.0, -rise).round()
	_sway_t += delta * tempo() / 0.4
	var sway := _sway_side * 0.12 if _sway_t < 0.6 else 0.0
	_hose_bend = lerpf(_hose_bend, _hose_shape() if _squeezing else 0.0, 1.0 - exp(-10.0 * delta))
	if _tick:
		_held_bend = Vector3(clampf(_lean + sway + _hose_bend * HOSE_SHARE.x, -LEAN_MAX, LEAN_MAX),
			_hose_bend * HOSE_SHARE.y, _hose_bend * HOSE_SHARE.z - _hose_kick)
	_rig.rotation = _held_bend.x
	_bend_belly.rotation = _held_bend.y
	_bend_tip.rotation = _held_bend.z
	_hose_kick = move_toward(_hose_kick, 0.0, delta * 1.2)


func _hop_flaps(g: String) -> void:
	for hand: String in HANDS:
		if not _gesture.has(hand):
			_gesture[hand] = "_" + g


func _hose_shape() -> float:
	var d := Vector2.from_angle(_hose)
	if d.y <= 0.0:
		return clampf(angle_difference(-PI / 2.0, _hose), -HOSE_MAX, HOSE_MAX)
	return HOSE_MAX * clampf(d.x * 1.6, -1.0, 1.0)


func _aim_flaps() -> void:
	for hand: String in _flap_at:
		var pair: Array = _reach[hand]
		var pose: Vector2 = pair[1].global_position
		var to: Vector2 = _flap_at[hand]
		pair[0].global_position = pose + (to - pose).limit_length(60.0)


func _drive_flaps(delta: float) -> void:
	for hand: String in HANDS:
		_lock_shake[hand] = maxf(_lock_shake[hand] - delta, 0.0)
		var locked := _flap_at.has(hand)
		if locked and not _locked[hand]:
			_lock_shake[hand] = 0.2
		_locked[hand] = locked
	if not _tick:
		return
	var other_points := {"FlapL": _flap_at.has("FlapR"), "FlapR": _flap_at.has("FlapL")}
	for hand: String in HANDS:
		var bone: Node2D = _flap[hand]
		var art: Sprite2D = bone.get_node(^"Art")
		var side := -1.0 if hand == "FlapL" else 1.0
		var frame := 0
		var behind := false
		if _flap_at.has(hand) or _reach_now.get(hand, 0.0) > 0.3:
			var d: Vector2 = (_reach[hand][0] as Node2D).position
			var i := _point_dir(d, side)
			frame = GESTURES.size() + i
			var p := Vector2.from_angle(i * TAU / N_DIRS)
			behind = p.x * side < -absf(p.y) * 0.3 and p.y < -0.2
		else:
			var g: String = String(_gesture.get(hand, "")).trim_prefix("_")
			if g == "" and other_points[hand]:
				g = "hang"
			frame = GESTURES.find(g) if g != "" else _nearest(_reach[hand][1].position * Vector2(side, 1.0), flap_tips)
			behind = frame == GESTURES.find("scratch")
		art.frame = frame
		art.z_index = -1 if behind else 3
		art.offset.x = -28.0 + (side if _lock_shake[hand] > 0.0 and int(_lock_shake[hand] * 24.0) % 2 == 0 else 0.0)


static func _point_dir(d: Vector2, side: float) -> int:
	var i := posmod(roundi(d.angle() / (TAU / N_DIRS)), N_DIRS)
	var down := int(N_DIRS / 4.0)
	if absi(i - down) <= 1:
		var right := i < down or (i == down and side > 0.0)
		i = int(N_DIRS / 8.0) if right else int(3 * N_DIRS / 8.0)
	return i


static func _nearest(p: Vector2, tips: Array) -> int:
	var best := 0
	for i in tips.size():
		if p.distance_squared_to(tips[i]) < p.distance_squared_to(tips[best]):
			best = i
	return best


func _drive_cape() -> void:
	if not _tick:
		return
	var art: Sprite2D = _cape.get_node(^"Art")
	if _cape_at == null:
		_cape_dir = -1
		art.frame = _nearest((_reach["Cape"][1] as Node2D).position, cape_tips)
		art.z_index = -1
		return
	var d: Vector2 = _cape.to_local(_cape_at)
	var want := _point_dir(d, 1.0 if d.x >= 0.0 else -1.0)
	if _cape_dir < 0:
		_cape_dir = 4
	var half := int(N_DIRS / 2.0)
	var step := posmod(want - _cape_dir + half, N_DIRS) - half
	_cape_dir = posmod(_cape_dir + clampi(step, -CAPE_SWING, CAPE_SWING), N_DIRS)
	art.frame = CAPE_GESTURES.size() + _cape_dir
	art.z_index = -1


func _drive_crawlers() -> void:
	if not _tick or not (_crawlers[0].get_parent() as CanvasItem).visible:
		return
	var loops := [[Vector2(-9, -14), Vector2(-7, -16), Vector2(-5, -15), Vector2(-6, -12), Vector2(-8, -11)],
		[Vector2(6, -4), Vector2(8, -6), Vector2(9, -3), Vector2(7, -1), Vector2(5, -2)],
		[Vector2(-6, 4), Vector2(-4, 2), Vector2(-2, 4), Vector2(-3, 6), Vector2(-5, 7)],
		[Vector2(3, -24), Vector2(5, -26), Vector2(7, -24), Vector2(5, -22), Vector2(3, -23)]]
	for i in _crawlers.size():
		var c: Sprite2D = _crawlers[i]
		var pts: Array = loops[i]
		var k := int(_halo_t * (2.5 + 0.4 * i)) % pts.size()
		c.position = pts[k]
		c.flip_h = (pts[(k + 1) % pts.size()] as Vector2).x < (pts[k] as Vector2).x
		c.frame = int(_halo_t * 12.0 + i) % 2


func _drive_mirror() -> void:
	var table := _mirror if _face_x < 0.0 else _unmirror
	for a in _lit_arts:
		if table.has(a.texture):
			a.texture = table[a.texture]


func _turn_to(f: float) -> void:
	if f == _facing:
		return
	_turn_from = _facing
	_facing = f
	_turn = 0.0


func _snap_springs() -> void:
	_rig.call(&"snap_to_targets")


func face_front() -> void:
	_turn_to(1.0)


func _lean_at(at: Vector2) -> void:
	_lean = 0.08 * signf(at.x - _body.global_position.x)


func _near_flap() -> String:
	return "FlapL" if _player.global_position.x < _body.global_position.x else "FlapR"


func plant() -> void:
	_move.pause()


func clear_floor(turn := true) -> void:
	_flap_at.clear()
	_cape_at = null
	_gesture.clear()
	_lean = 0.0
	_sway_side = 0.0
	if turn:
		_turn_to(1.0)
	_squeezing = false
	_watch(null)
	if not dead:
		_move.play()


func bruise_pick() -> void:
	plant()
	var n := clampi(5 + _extra(), 6, 8)
	var options: Array = layouts.get(n, [])
	if options.is_empty():
		return
	var i := rng.randi_range(0, options.size() - 1)
	if options.size() > 1 and i == _picked:
		i = (i + 1 + rng.randi_range(0, options.size() - 2)) % options.size()
	_picked = i
	_chosen = options[i]
	_slid.clear()
	var dx := _player.global_position.x - _body.global_position.x
	_turn_to(signf(dx) if absf(dx) > 2.0 else _facing)
	_lean = -0.1 * _facing
	var idle: Array = IDLE_SOCKETS[phase - 1]
	for k in _spots.size():
		var s := _spots[k]
		s.position = _socket(k)
		if k in _chosen:
			s.visible = true
			s.frame = BRUISE if k in idle else FRECKLE
			s.modulate.a = 1.0
		elif s.visible:
			s.modulate.a = 0.4


func bruise_swell() -> void:
	_kill_slide()
	_slide_tween = create_tween()
	_slide_tween.tween_callback(_spot_frame.bind(BRUISE)).set_delay(0.0)
	_slide_tween.tween_callback(_spot_frame.bind(SWOLLEN)).set_delay(0.07 / tempo())
	if phase < 2 or _chosen.is_empty():
		return
	var theta := deg_to_rad(30.0 if phase == 2 else 45.0) * (1.0 if rng.randf() < 0.5 else -1.0)
	var c := _patch.position
	_slide_tween.tween_method(func(u: float) -> void:
		for k: int in _chosen:
			var p := c + (_socket(k) - c).rotated(theta * u)
			_slid[k] = p
			_spots[k].position = p.round(), 0.0, 1.0, 0.25 / tempo()) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _spot_frame(f: int) -> void:
	for k: int in _chosen:
		_spots[k].frame = f


func bruise_pulse(k: int) -> void:
	if k == 2 and phase < 3:
		return
	if k != 1:
		var at := _player.global_position
		if k == 0:
			_aim = at
		else:
			_aim2 = at
		_lean = 0.12 * signf(at.x - _body.global_position.x)
	if k == 2:
		_lean = -0.1 * signf(_aim2.x - _body.global_position.x)
		_hold_gesture("hug", 0.47)
		var serial := _my_serial
		get_tree().create_timer(0.47 / tempo(), false).timeout.connect(func() -> void:
			if _my_serial == serial and _attack.current_animation == &"bruise":
				_lean = 0.12 * signf(_aim2.x - _body.global_position.x)
				_spot_frame(POP)
				_hold_gesture("fling", 0.13))
	_spot_frame(DARK)
	get_tree().create_timer(0.12 / tempo(), false).timeout.connect(func() -> void:
		if _attack.current_animation == &"bruise":
			_spot_frame(SWOLLEN))
	sfx("Thud")


func bruise_pop(k: int) -> void:
	if (k == 1 and phase < 3) or _chosen.is_empty():
		return
	var c0 := _patch.global_position
	var aim := _aim if k == 0 else _aim2
	var dir := c0.direction_to(aim)
	var form := {c0 = c0, v = dir * SPOT_SPEED * _speed_mult(), offs = [], shots = [], t = 0.0, tempo = tempo()}
	for s: int in _chosen:
		var at := _spots[s].global_position
		var b := _shoot(&"spot", dir.angle(), 0.0, at)
		b.velocity = Vector2.ZERO
		form.offs.append(at - c0)
		form.shots.append(b)
		_floor_puff(&"wet", Color("733e39"), at, dir.angle(), b.z_index - 1)
	_forms.append(form)
	_spots_rest()
	Juice.shake(0.25)
	sfx("Pop")
	if k == 1:
		_hold_gesture("out", 0.3)
	face("glee")
	var serial := _my_serial
	if k == 1 or phase < 3:
		get_tree().create_timer(0.35 / tempo(), false).timeout.connect(func() -> void:
			if _my_serial == serial and _attack.current_animation == &"bruise" and is_instance_valid(form.shots[0]):
				face("idle")
				_watch(form.shots[0]))


func bruise_flash() -> void:
	if _attack.current_animation == &"bruise":
		_spot_frame(POP)


func _hold_gesture(g: String, seconds: float) -> void:
	for hand: String in HANDS:
		_gesture[hand] = g
	var serial := _my_serial
	get_tree().create_timer(seconds / tempo(), false).timeout.connect(func() -> void:
		if _my_serial == serial:
			for hand: String in HANDS:
				if _gesture.get(hand, "") == g:
					_gesture.erase(hand))


func bruise_flip() -> void:
	if phase < 3 or _chosen.is_empty():
		return
	_turn_to(-_facing)
	_lean = -0.1 * _facing
	face("aim")
	_watch(null)
	for k: int in _chosen:
		var s := _spots[k]
		s.visible = true
		s.modulate.a = 1.0
		s.position = (_slid.get(k, _socket(k)) as Vector2).round()
	_spot_frame(BRUISE)
	get_tree().create_timer(0.1 / tempo(), false).timeout.connect(func() -> void:
		if _attack.current_animation == &"bruise":
			_spot_frame(SWOLLEN))


func _drive_forms(delta: float) -> void:
	if delta <= 0.0:
		return
	for f in _forms.duplicate():
		f.t += delta
		var live := false
		for i in f.shots.size():
			var b = f.shots[i]
			if not is_instance_valid(b) or b.is_queued_for_deletion() or b.reflected:
				continue
			if not ROOM.has_point(b.global_position):
				b.queue_free()
				continue
			if PLAY.has_point(b.global_position):
				live = true
			var want: Vector2 = f.c0 + f.v * (f.t + delta) + f.offs[i] * _splat(f.t + delta, f.tempo)
			b.velocity = (want - b.global_position) / delta
		if not live:
			_forms.erase(f)


static func _splat(t: float, tempo_: float) -> float:
	var u := minf(t * tempo_ / SPLAT_TIME, 1.0)
	return 1.0 + SPLAT * (1.0 - (1.0 - u) * (1.0 - u))


func _spots_rest() -> void:
	_kill_slide()
	var idle: Array = IDLE_SOCKETS[clampi(phase - 1, 0, 2)]
	for k in _spots.size():
		var s := _spots[k]
		s.position = _socket(k)
		s.frame = FRECKLE
		s.modulate.a = 1.0
		s.visible = k in idle


func bruise_rest() -> void:
	_spots_rest()


func _socket(k: int) -> Vector2:
	return _spots[k].get_meta(&"home")


func _kill_slide() -> void:
	if _slide_tween:
		_slide_tween.kill()
		_slide_tween = null


func shoo_gather() -> void:
	plant()
	var flap := _near_flap()
	reach(flap, 1.0)
	var n := 10 + 2 * _extra() + 2 * (phase - 1)
	var sw = _swarm(n)
	sw.gather(_ball_spot())
	_shoo = {sw = sw, flap = flap, dir = 1.0 if rng.randf() < 0.5 else -1.0, lap = -1.0, dive = -1.0}
	sfx("Buzz")


func shoo_lock() -> void:
	if _shoo.is_empty() or not is_instance_valid(_shoo.sw):
		return
	_aim = _player.global_position
	_lean_at(_player.global_position)
	reach(_shoo.flap, 0.0)
	_flap_at[_shoo.flap] = _aim
	var entry := _aim + _aim.direction_to(_halo.global_position) * 28.0
	_shoo.sw.goto(entry, 80.0, _shoo_lasso)


func _shoo_lasso() -> void:
	if _shoo.is_empty():
		return
	_shoo.lap = 0.0
	_shoo.sw.circle(_aim, 28.0, 14.0, 2.0, LASSO, _shoo.dir, _shoo_lock2)
	face("idle")
	_watch(_shoo.sw)


func _shoo_lock2() -> void:
	if _shoo.is_empty():
		return
	_aim2 = _player.global_position
	_flap_at[_shoo.flap] = _aim2
	reach(_shoo.flap, 0.0)
	_shoo.sw.squeeze = 0.6
	_shoo.dive = 0.6
	face("aim")
	_watch(null)
	sfx("Buzz")


func _shoo_tick(delta: float) -> void:
	if _shoo.is_empty():
		return
	if not is_instance_valid(_shoo.sw):
		_shoo.clear()
		return
	var dt := delta * tempo()
	if _shoo.lap >= 0.0:
		_shoo.lap += dt
		if _shoo.lap < LASSO * 0.5:
			_flap_at[_shoo.flap] = _aim + Vector2.from_angle(_shoo.dir * TAU * _shoo.lap / (LASSO * 0.5)) * 6.0
		elif _flap_at.has(_shoo.flap) and _shoo.dive < 0.0:
			_flap_at.erase(_shoo.flap)
			reach(_shoo.flap, 1.0)
	if _shoo.dive >= 0.0:
		_shoo.lap = -1.0
		_shoo.dive -= dt
		if _shoo.dive < 0.0:
			var d: Vector2 = _shoo.sw.centre.direction_to(_aim2)
			_shoo.sw.dive(d, 95.0)
			_dive_dust(_shoo.sw.centre, d)
			_shoo.dive = -1.0
			face("glee")


func hive_aim() -> void:
	plant()
	var c := _player.global_position
	var a0 := _body.global_position.direction_to(c).angle()
	var pts := _hive_triangle(c, a0)
	pts.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.x < q.x)
	_hive = {v = [pts[0], pts[2], pts[1]], swarms = [], aims = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO],
		t = 0.0, beat = 0, next = 1.5}
	hive_send(0)


static func _hive_triangle(c: Vector2, a0: float) -> Array[Vector2]:
	var pts: Array[Vector2] = []
	for room: Rect2 in [FLOOR.grow(-10.0), Bullet.BOUNDS]:
		for r in [64.0, 48.0, 40.0]:
			for k in 13:
				var a: float = a0 + deg_to_rad(10.0) * ceili(k / 2.0) * (1.0 if k % 2 else -1.0)
				pts = []
				for j in 3:
					pts.append(c + Vector2.from_angle(a + j * TAU / 3.0) * r)
				if pts.all(func(p: Vector2) -> bool: return room.has_point(p)):
					return pts
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for p in pts:
		lo = lo.min(p)
		hi = hi.max(p)
	var b := Bullet.BOUNDS
	var shift := (b.position - lo).max(Vector2.ZERO) + (b.end - hi).min(Vector2.ZERO)
	for i in 3:
		pts[i] += shift
	return pts


func hive_send(k: int) -> void:
	if _hive.is_empty() or _hive.swarms.size() != k:
		return
	var v: Vector2 = _hive.v[k]
	if k < 2:
		_flap_at[HANDS[k]] = v
	else:
		_cape_at = v
	var sw = _swarm(4 + _extra())
	sw.arm(false)
	sw.goto(v, 120.0, sw.arm.bind(true))
	_hive.swarms.append(sw)
	_watch(sw)
	sfx("Buzz")


func _hive_tick(delta: float) -> void:
	if _hive.is_empty() or _hive.swarms.size() < 3:
		if not _hive.is_empty():
			_hive.t += delta * tempo()
		return
	_hive.t += delta * tempo()
	var k: int = _hive.beat
	if k > 3 or _hive.t < _hive.next:
		return
	if k < 3:
		var sw = _hive.swarms[k]
		if is_instance_valid(sw) and sw.flock_count() > 0 and sw.hovered() < 0.3:
			return
	if k > 0:
		_hive_drop(k - 1)
	if k < 3:
		_hive_lock(k)
	_hive.beat = k + 1
	_hive.next = _hive.t + 0.6


func _hive_lock(k: int) -> void:
	var at := _player.global_position
	_lean_at(_player.global_position)
	_hive.aims[k] = at
	if k < 2:
		_flap_at[HANDS[k]] = at
	else:
		_cape_at = at
	var sw = _hive.swarms[k]
	if is_instance_valid(sw):
		sw.squeeze = 0.6
	face("aim")
	_watch(null)
	sfx("Buzz")


func _hive_drop(k: int) -> void:
	if k < 2:
		_flap_at.erase(HANDS[k])
	else:
		_cape_at = null
	var sw = _hive.swarms[k]
	if is_instance_valid(sw):
		var d: Vector2 = sw.centre.direction_to(_hive.aims[k])
		sw.dive(d, 90.0)
		_dive_dust(sw.centre, d)
	face("glee")


func conga_line() -> void:
	plant()
	var flap := _near_flap()
	reach(flap, 1.0)
	var n := 10 + 2 * _extra()
	var s := _ball_spot()
	var gap := CONGA_SPEED * _speed_mult() * 0.6 / tempo()
	var sw = _swarm(n + 1, 0.0, &"fly_leader")
	sw.path(PackedVector2Array([s]), _coil(s, gap + 7.0 * n + 8.0), gap)
	_conga = {sw = sw, flap = flap, s = s, go = false}
	sfx("Buzz")


static func _coil(s: Vector2, length: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var th := 0.0
	var total := 0.0
	var last := s
	out.append(s)
	while total < length and th < 60.0:
		th += 0.3
		var p := s + Vector2.from_angle(-PI / 2.0 + th) * (2.0 + 1.2 * th)
		total += p.distance_to(last)
		last = p
		out.append(p)
	out.reverse()
	return out


func conga_lock() -> void:
	if _conga.is_empty() or not is_instance_valid(_conga.sw):
		return
	var p0 := _player.global_position
	_lean_at(p0)
	reach(_conga.flap, 0.0)
	_flap_at[_conga.flap] = p0
	var route := PackedVector2Array()
	var sides: Array = [1.0, -1.0] if rng.randf() < 0.5 else [-1.0, 1.0]
	for size in [Vector2(40.0, 32.0), Vector2(20.0, 24.0)]:
		for side: float in sides:
			var r := _conga_route(_conga.s, p0, side, size.x, size.y)
			if _fits(r, _conga.s):
				route = r
				_sway_side = side
				break
		if not route.is_empty():
			break
	if route.is_empty():
		_sway_side = sides[0]
		route = _conga_route(_conga.s, p0, _sway_side, 20.0, 24.0)
		for i in route.size():
			route[i] = route[i].clamp(FLOOR.position, FLOOR.end) if route[i].distance_to(_conga.s) > 30.0 \
				else route[i]
	_conga.sw.set_route(route)


func conga_tap() -> void:
	sfx("Bonk")
	if _sway_side != 0.0:
		_sway_t = 0.0


func conga_go() -> void:
	if _conga.is_empty() or not is_instance_valid(_conga.sw):
		return
	_conga.sw.depart(CONGA_SPEED)
	_conga.go = true
	_watch(_conga.sw.leader())


func _conga_tick() -> void:
	if _conga.is_empty():
		return
	if not is_instance_valid(_conga.sw):
		_conga.clear()
		_flap_at.erase(_conga.get("flap", ""))
		return
	if _conga.go:
		var lead = _conga.sw.leader()
		if lead and not lead.reflected and lead.state == 0:
			_flap_at[_conga.flap] = _conga.sw.lead_point(32.0)
		elif _flap_at.has(_conga.flap):
			_flap_at.erase(_conga.flap)


static func _conga_route(s: Vector2, p0: Vector2, side: float, over: float, r: float) -> PackedVector2Array:
	var u := s.direction_to(p0)
	var n := u.orthogonal() * side
	var e := p0 + u * over
	var out := PackedVector2Array()
	var d := s.distance_to(e)
	var k := 0.0
	while k < d:
		out.append(s + u * k)
		k += 4.0
	var c := e + n * r
	var a0 := (e - c).angle()
	var way := signf(Vector2.from_angle(a0 + PI / 2.0).dot(u))
	for i in 17:
		out.append(c + Vector2.from_angle(a0 + way * PI * i / 16.0) * r)
	var f := e + n * 2.0 * r
	var b := s + n * 2.0 * r + u * 10.0
	var back := (f - b).length()
	k = 4.0
	while k < back:
		out.append(f - u * k)
		k += 4.0
	var ctrl := s + n * 2.0 * r - u * 8.0
	for i in range(1, 9):
		var t := i / 8.0
		out.append(b.lerp(ctrl, t).lerp(ctrl.lerp(s, t), t))
	return out


static func _fits(route: PackedVector2Array, s: Vector2) -> bool:
	var room := FLOOR.grow(-8.0)
	for p in route:
		if p.distance_to(s) > 30.0 and not room.has_point(p):
			return false
	return true


func squeeze_start() -> void:
	plant()
	_squeeze_n = 3 + _extra()
	_hose = _mouth.global_position.direction_to(_player.global_position).angle()
	_squeezing = true
	sfx("Splat")


func bulge(i: int) -> void:
	if i >= _squeeze_n or not _squeezing:
		return
	var s := _bulges[i % 2]
	s.visible = false
	s.frame = 0
	_bulging.append({s = s, t = 0.0})
	if i > 0:
		sfx("Splat")


func squirt(i: int) -> void:
	if i >= _squeeze_n or not _squeezing:
		return
	var dir := Vector2.from_angle(_hose)
	var lips := _mouth.global_position + dir * 8.0
	var floor_at := Vector2(lips.x, maxf(lips.y, _body.global_position.y + 26.0 + dir.y * 6.0))
	var b := _shoot(&"mush", _hose, 48.0, floor_at, {height = roundf(floor_at.y - lips.y), height_fall = 40.0})
	b.z_index = 2
	_hose_kick = 0.2
	_react(&"glee", 0.15)
	sfx("Splash")


func squeeze_end() -> void:
	_squeezing = false


func _squeeze_tick(delta: float) -> void:
	if _squeezing:
		var want := _mouth.global_position.direction_to(_player.global_position).angle()
		_hose = rotate_toward(_hose, want, deg_to_rad(HOSE_TURN) * tempo() * delta)
	for b in _bulging.duplicate():
		b.t += delta * tempo() / 0.8
		if not _tick and b.t < 1.0:
			continue
		var s: Sprite2D = b.s
		if b.t >= 1.0:
			s.visible = false
			_bulging.erase(b)
			continue
		var u: float = b.t * b.t
		var chain: Array[Vector2] = [_base.global_position.lerp(_belly.global_position, BULGE_FROM),
			_belly.global_position, _tip.global_position]
		var seg := mini(int(u * 2.0), 1)
		var w := u * 2.0 - seg
		s.global_position = chain[seg].lerp(chain[seg + 1], w).round()
		s.global_rotation = chain[seg].direction_to(chain[seg + 1]).angle() + PI / 2.0
		s.frame = roundi(u * (BULGE_STEPS - 1)) + (BULGE_STEPS if b.t > 0.8 else 0)
		s.visible = true


func lord_gather() -> void:
	plant()
	var n := 16 + 2 * _extra()
	var side := signf(_player.global_position.x - _patch.global_position.x)
	var g := _patch.global_position + Vector2((side if side != 0.0 else 1.0) * 40.0, -6.0)
	g = g.clamp(FLOOR.grow(-16.0).position, FLOOR.grow(-16.0).end)
	var sw = _swarm(n, 12.0)
	sw.gather(g, 130.0)
	for m in sw.members:
		m.leave()
	var giant = _shoot(&"giant_fly", 0.0, 0.0, g)
	giant.velocity = Vector2.ZERO
	giant.flies = 0
	giant.modulate.a = 0.0
	giant.z_index = -1
	giant.face_to(g.direction_to(_player.global_position).angle())
	giant.reflectable = false
	giant.set_deferred(&"collision_layer", 0)
	giant.broken.connect(_giant_broken.bind(live_attack))
	_lord = {giant = giant, sw = sw, n = n, state = &"gather", dives = 0, t = 0.0, target = g, stop = g,
		puff = null, locked = false, checked = false, rev = 0.0}


func lord_complete() -> void:
	if not _lord_live():
		return
	_lord.ready = true
	_lord.wait = 0.0


func _lord_form() -> void:
	var giant = _lord.giant
	if is_instance_valid(_lord.sw):
		_lord.sw.squeeze = 0.0
		for m in _lord.sw.members:
			if is_instance_valid(m) and not m.reflected and m.state == 0:
				m.leave()
	giant.flies = _lord.n
	giant.modulate.a = 1.0
	giant.reflectable = true
	_watch(giant)
	_lord.state = &"rev"
	reach(_near_flap(), 1.0)
	sfx("Whoosh")


func lord_lock() -> void:
	if not _lord_live():
		return
	var flap := _near_flap()
	_lord.flap = flap
	_aim = _player.global_position
	_lean_at(_aim)
	reach(flap, 0.0)
	reach(HANDS[1 - HANDS.find(flap)], 0.0)
	_flap_at[flap] = _aim
	_watch(null)


func lord_check() -> void:
	if not _lord_live():
		return
	var p := newest_puff()
	_lord.puff = p
	_lord.target = p.global_position if p else _aim
	if p and _lord.has("flap"):
		_flap_at[_lord.flap] = _lord.target


func lord_dive() -> void:
	if not _lord_live():
		return
	_lord_launch()


func _lord_live() -> bool:
	return _lord.has("giant") and is_instance_valid(_lord.giant) and not _lord.giant.reflected


func _lord_launch() -> void:
	var giant = _lord.giant
	var dir: Vector2 = giant.global_position.direction_to(_lord.target)
	var room := FLOOR.grow(-12.0)
	_lord.stop = (_lord.target + dir * 24.0).clamp(room.position, room.end)
	_lord.state = &"dive"
	_lord.dives += 1
	giant.rev = 1.0
	giant.z_index = 0
	giant.set_deferred(&"collision_layer", 4)
	if is_instance_valid(_lord.get("sw")):
		for m in _lord.sw.members:
			if is_instance_valid(m) and not m.reflected:
				m.home()
	face("glee")
	_watch(giant)
	giant.zip()
	_dive_dust(giant.global_position, dir)
	sfx("Whoosh")


func _lord_tick(delta: float) -> void:
	if not _lord.has("giant") or delta <= 0.0:
		return
	if not _lord_live():
		_lord_gone()
		return
	var giant = _lord.giant
	var dt := delta * tempo()
	if _lord.state == &"gather" and _lord.get("ready", false):
		_lord.wait += delta
		if _lord.wait >= 0.15 or _lord_arrived() >= 0.8:
			_lord_form()
	if _lord.state == &"rev":
		_lord_absorb()
	match _lord.state:
		&"rev":
			_lord.rev = minf(_lord.rev + dt / 0.55, 1.0)
			giant.rev = _lord.rev
			giant.face_to(giant.global_position.direction_to(_player.global_position).angle(), _lord.rev)
		&"dive":
			var to: Vector2 = _lord.stop - giant.global_position
			var v := 110.0 * _speed_mult()
			var brake := v * 0.125
			var speed := v if to.length() > brake else maxf(v * to.length() / brake, 6.0)
			giant.velocity = to.normalized() * minf(speed, to.length() / delta)
			if giant.velocity.length() > 1.0:
				giant.face_to(giant.velocity.angle())
			if to.length() < 0.5:
				giant.velocity = Vector2.ZERO
				giant.global_position = _lord.stop
				var ahead := Vector2.from_angle(giant.get_node(^"Sprite").rotation)
				_floor_puff(&"dust", Color("c0cbdc"), giant.global_position + ahead * 10.0, ahead.angle())
				Juice.shake(0.15)
				var p: Node2D = _lord.puff
				_lord.state = &"orbit" if is_instance_valid(p) else &"turn"
				_lord.t = 0.0
				_lord.locked = false
				_lord.checked = false
				giant.rev = 0.6
		&"orbit":
			var p: Node2D = _lord.puff
			var newer := newest_puff()
			if newer and newer != p and newer.global_position.distance_to(giant.global_position) < LURE_R:
				_lord.puff = newer
				p = newer
			if not is_instance_valid(p) or p.is_queued_for_deletion():
				_lord.state = &"turn"
				_lord.t = 0.0
				return
			_lord.t += delta
			var want := p.global_position + Vector2.from_angle(_lord.t * 4.0) * 6.0
			giant.velocity = (want - giant.global_position) * 8.0
			giant.face_to(giant.velocity.angle() if giant.velocity.length() > 1.0 else 0.0)
		&"turn":
			_lord.t += dt
			giant.velocity = Vector2.ZERO
			var look: float = giant.global_position.direction_to(_player.global_position).angle()
			giant.rev = 1.0
			giant.face_to(look, 1.0)
			if _lord.dives >= 3:
				if _lord.t >= 0.1:
					_lord_break()
				return
			if _lord.has("flap") and not _lord.locked:
				_flap_at.erase(_lord.flap)
				reach(_lord.flap, 1.0)
			if _lord.t >= LORD_LOCK and not _lord.locked:
				_lord.locked = true
				_aim = _player.global_position
				reach(_lord.flap, 0.0)
				_flap_at[_lord.flap] = _aim
				_lord.target = _aim
				_lord.puff = null
				face("aim")
				_watch(null)
			if _lord.t >= LORD_DIVE - 0.1 and not _lord.checked:
				_lord.checked = true
				lord_check()
			if _lord.t >= LORD_DIVE:
				_lord_launch()


func _lord_arrived() -> float:
	var sw = _lord.sw
	if not is_instance_valid(sw) or sw.members.is_empty():
		return 1.0
	var n := 0
	for m in sw.members:
		if is_instance_valid(m) and m.global_position.distance_to(sw.centre + m.slot) < 6.0:
			n += 1
	return float(n) / sw.members.size()


func _lord_absorb() -> void:
	var sw = _lord.sw
	var giant = _lord.giant
	if not is_instance_valid(sw):
		return
	sw.centre = giant.global_position
	for m in sw.members:
		if is_instance_valid(m) and not m.reflected and (m.state == 0 or m.state == 3) \
				and m.global_position.distance_to(giant.global_position) < 6.0:
			m.queue_free()


func _lord_break() -> void:
	if _lord_live():
		var giant = _lord.giant
		var n: int = giant.flies
		var at: Vector2 = giant.global_position
		giant.reflected = true
		giant.pop()
		if n > 0:
			var sw = _new_swarm(at, live_attack)
			for k in n:
				var f = _shoot(&"fly", rng.randf() * TAU, 30.0, at + Vector2.from_angle(TAU * k / n) * 4.0)
				sw.add(f, 4.0, rng)
				f.home()
		sfx("Boom")
	if is_instance_valid(_lord.get("sw")):
		_lord.sw.scatter()
	_lord_gone()


func _lord_gone() -> void:
	if _lord.has("flap"):
		_flap_at.erase(_lord.flap)
	_lord.clear()


func _giant_broken(at: Vector2, dir: Vector2, perfect: bool, charge: float, attack: int) -> void:
	var n: int = _lord.get("n", 16) if _lord.has("giant") else 16
	var sw = _new_swarm(at, attack)
	for k in n:
		var f = _shoot(&"fly", TAU * k / n, 20.0, at + Vector2.from_angle(TAU * k / n) * 5.0)
		f.attack_id = attack
		sw.add(f, 5.0, rng)
		var half := int(n / 2.0)
		if k < half:
			f.reflect(dir.rotated(deg_to_rad(lerpf(-16.0, 16.0, float(k) / maxi(half - 1, 1)))), perfect, charge)
		else:
			f.home()
	sfx("Boom")
	_lord_gone()


func _tail_check() -> void:
	var cur := _attack.current_animation
	if not TAILS.has(cur) or live_attack < 0:
		return
	var tail: Array = TAILS[cur]
	var pos := _attack.current_animation_position
	var earliest: float = tail[1]
	if cur == &"bruise" and phase >= 3:
		earliest = 2.15
	if pos < earliest or pos >= tail[0] - 0.05:
		return
	for h in get_tree().get_nodes_in_group(&"banana_hazard"):
		if h.attack_id == live_attack and not h.done():
			return
	if cur == &"bruise" and not _forms.is_empty():
		return
	if cur == &"lord" and _lord.has("giant"):
		return
	if cur == &"hive" and not _hive.is_empty() and _hive.beat <= 3:
		return
	for b in _bullets.get_children():
		if b is Bullet and b.reflected and b.attack_id == live_attack and not b.is_queued_for_deletion() \
				and ROOM.has_point(b.global_position):
			return
	_attack.seek(tail[0] - 0.02, true)


func recoil() -> void:
	shove(_player.global_position.direction_to(_body.global_position) * 6.0, 0.15)


func peel_fx(k: int) -> void:
	phase_beat()
	if k == 1 or k == 4:
		arena_react(&"rattle")


func peel_puff(k: int) -> void:
	match k:
		0:
			_puff(&"dust", Color("feae34"), _flap.FlapL, PI)
			_puff(&"dust", Color("feae34"), _flap.FlapR, 0.0)
		1:
			_puff(&"wet", Color("e4a672"), _belly, -PI / 2.0, Vector2(0, -12))
		_:
			var at: Node2D = [_base, _belly, _tip][clampi(k - 2, 0, 2)]
			_puff(&"wet", Color("3e2731"), at, -PI / 2.0, Vector2(0, -12))
			_puff(&"wet", Color("733e39"), at, PI if k % 2 else 0.0, Vector2(0, -8))


func melt_pop(k: int) -> void:
	Juice.shake(0.3 if k == 1 else 0.15)
	var along := (50.0 if k == 1 else 24.0) * -_face_x
	_puff(&"wet", Color("e4a672"), _body, -PI / 2.0 - 0.5 * signf(along), Vector2(along, 22.0))
	if k == 1:
		_puff(&"wet", Color("733e39"), _body, -PI / 2.0 + 0.5 * signf(along), Vector2(along * 0.8, 24.0))
		_puff(&"wet", Color("3e2731"), _body, PI + 0.4, Vector2(along - 14.0, 24.0))
		_puff(&"wet", Color("3e2731"), _body, -0.4, Vector2(along + 14.0, 24.0))


func death_boom() -> void:
	Juice.hitstop(0.08)
	arena_react(&"rattle")
	sfx("Boom")
	if _remains:
		(_remains as Node2D).position = Vector2(roundf(-28.0 * _face_x), 30.0)
		_remains.show()
		(_remains.get_node(^"Anim") as AnimationPlayer).play(&"remains")


func lie_shadow(on: bool) -> void:
	if on:
		_shadow.position = _shadow_rest[0] + Vector2(roundf(-29.0 * _face_x), -2.0)
		_shadow.scale = _shadow_rest[1] * Vector2(1.8, 0.9)
	else:
		_shadow.position = _shadow_rest[0]
		_shadow.scale = _shadow_rest[1]


func _floor_puff(theme: StringName, tint: Color, at: Vector2, angle: float, z := -1) -> void:
	var m: Node2D = MUZZLE.instantiate()
	m.theme = theme
	m.tint = tint
	m.skip = 0.05
	m.z_index = z
	_fx.add_child(m)
	m.global_position = at
	m.global_rotation = angle


func _dive_dust(at: Vector2, dir: Vector2) -> void:
	_floor_puff(&"dust", Color("c0cbdc"), at - dir * 8.0, dir.angle() + PI)


func _on_phase(_p: int) -> void:
	pass


func _on_interrupt() -> void:
	var cut := _my_serial if unlocks.values().any(func(a: Array) -> bool: return a.has(_attack.current_animation)) \
		else -1
	for h in get_tree().get_nodes_in_group(&"banana_hazard"):
		if dead or h.attack_id == cut:
			h.scatter()
	if _lord.has("giant"):
		_lord_break()
	_shoo.clear()
	_hive.clear()
	_conga.clear()
	_squeezing = false
	_hose_kick = 0.0
	for b in _bulging:
		b.s.visible = false
	_bulging.clear()
	_spots_rest()
	_gesture.clear()
	lie_shadow(false)
	clear_floor(false)
	shove_home(0.2)


func _puff(theme: StringName, tint: Color, at: Node2D, angle: float, offset := Vector2.ZERO) -> void:
	var m: Node2D = MUZZLE.instantiate()
	m.theme = theme
	m.tint = tint
	m.skip = 0.05
	m.position = offset
	at.add_child(m)
	m.global_rotation = angle


func _speed_mult() -> float:
	return (1.0 + 0.1 * (phase - 1)) * (1.0 + 0.08 * tier)
