extends Boss

const STRAND := preload("res://scenes/bosses/old_chewy/strand.tscn")
const FLOOR := Rect2(20, 30, 280, 138)
const WALLS := Rect2(12, 22, 296, 150)
const STRAND_MAX: Array[int] = [2, 3, 4]
const HOLD := 12
const LEGS: Array[Vector2] = [Vector2(6, 46), Vector2(6, 140), Vector2(314, 46), Vector2(314, 140)]
const GUM_MAX := 140.0
const BEHIND := 30.0
const ARM_BONE := 13.0
const V_DEPTH := 44.0
const TOP_Y := 70.0
const BITE_GAP := 12.0
const WHIP := 58.0
const LINT := Color("c0cbdc")

enum { REST, BULGE, SQUASH, STRETCH, LEAN_L, LEAN_R, SAG, PUDDLE, SWELL }
const LEAN_TO := 20
const LEAN_FROM := 21
const MID_XF := [[1.0, 1.0, 0.0], [1.06, 0.94, 0.0], [1.16, 0.8, 0.0], [0.86, 1.2, 0.0], [1.0, 0.98, -0.24],
	[1.0, 0.98, 0.24], [1.12, 0.86, -0.1], [1.32, 0.56, 0.0], [1.12, 1.12, 0.0]]
const TOP_XF := [[1.0, 1.0, 0.0], [1.1, 0.88, 0.0], [1.16, 0.82, 0.0], [0.88, 1.18, 0.0], [1.0, 1.0, -0.22],
	[1.0, 1.0, 0.22], [1.06, 0.86, -0.16], [1.24, 0.7, 0.0], [1.14, 1.12, 0.0]]
const POP_SMALL := 6
const MINI_R := 12.0
const STICK_SMUG := 4.28
const KEEP_OUT := Vector2(50, 44)
const MID_PIVOT := Vector2(40, 70)
const TOP_PIVOT := Vector2(40, 37)
const JOINT_MID := Vector2(40, 56)
const JOINT_TOP := Vector2(40, 34)
const TOP_AT := Vector2(0, -22)
const SHOULDERS: Array[Vector2] = [Vector2(21, 38), Vector2(59, 38)]
const FACE_AT := Vector2(-13, -17)
const FACE_MID := Vector2(40, 24)
enum { B_REST, B_SPLAY, B_FLAT, B_REACH_R, B_REACH_L, B_PEEL_R, B_PEEL_L }
const PEEL := 0.17
const JUNK_AT := {&"PencilL": [Vector2(25, 17.5), true], &"PencilR": [Vector2(56, 56.5), false],
	&"Eraser": [Vector2(31, 51.5), false], &"ClipL1": [Vector2(24.5, 46.5), false],
	&"ClipL2": [Vector2(21.5, 55.5), false], &"ClipL3": [Vector2(26.5, 27.5), true],
	&"ClipL4": [Vector2(29.5, 40.5), false], &"ClipR1": [Vector2(56.5, 46.5), false],
	&"ClipR2": [Vector2(63.5, 52.5), false], &"ClipR3": [Vector2(53.5, 28.5), true],
	&"ClipR4": [Vector2(50.5, 40.5), false]}
const SIDE_JUNK := {-1: [&"PencilL", &"Eraser", &"ClipL1", &"ClipL2", &"ClipL3", &"ClipL4"],
	1: [&"PencilR", &"ClipR1", &"ClipR2", &"ClipR3", &"ClipR4"]}
const FORM_JUNK := {1: [&"PencilL", &"PencilR", &"Eraser", &"ClipL1", &"ClipL2", &"ClipR1", &"ClipR2"],
	2: [&"PencilL", &"PencilR", &"Eraser", &"ClipL1", &"ClipL2", &"ClipR1", &"ClipR2", &"ClipL3", &"ClipR3"],
	3: [&"PencilL", &"PencilR", &"Eraser", &"ClipL1", &"ClipL2", &"ClipR1", &"ClipR2", &"ClipL3", &"ClipR3",
		&"ClipL4", &"ClipR4"]}
const GUM := [[Color("265c42"), Color("3e8948"), Color("63c74d")],
	[Color("193c3e"), Color("265c42"), Color("3e8948")],
	[Color("181425"), Color("5a6988"), Color("8b9bb4")]]

var uncounterable: Array[StringName] = [&"snap_back"]
@export var bubble_textures: Array[Texture2D] = []
var mid := 0
var top := 0
var crack := 1
var rattle := 0.0
var lean := 0.0
var splay := 0.0
var hand_l := 0
var hand_r := 0

var _strands: Array = []
var _grip_at := {}
var _grip_w := {}
var _grip_pin := {}
var _hand_force := {}
var _lean_dir := 1.0
var _stick_ab: Array[Vector2] = []
var _snap := {}
var _sling := {}
var _cradle := {}
var _cradle_flip := false
var _weave := 0
var _shaking := 0
var _shake_t := 0.0
var _aim := Vector2.ZERO
var _junk_out := false
var _flung: Array[StringName] = []
var _popping := {}
var _sb := {}
var _t := 0.0
var _hop_air := 0.0
var _hop_peel := 0.0
var _hop_way := 1.0
var _shown := Vector3i(-1, -1, -1)

@onready var _rig = _visual.get_node(^"Rig")
@onready var _base: Bone2D = _rig.get_node(^"Base")
@onready var _mid: Bone2D = _rig.get_node(^"Base/Middle")
@onready var _top: Bone2D = _rig.get_node(^"Base/Middle/Top")
@onready var _arms := {
	"HandL": [_rig.get_node(^"Base/Middle/ArmL"), _rig.get_node(^"Base/Middle/ArmL/ForeL"),
		_rig.get_node(^"Base/Middle/ArmL/ForeL/HandL")],
	"HandR": [_rig.get_node(^"Base/Middle/ArmR"), _rig.get_node(^"Base/Middle/ArmR/ForeR"),
		_rig.get_node(^"Base/Middle/ArmR/ForeR/HandR")]}
@onready var _ropes: Array = [%RopeL, %RopeR]
@onready var _face_node: Node2D = _top.get_node(^"Face")
@onready var _cracks: Array[Sprite2D] = [%CracksMid, %CracksTop]
@onready var _bubble: Sprite2D = %Bubble
@onready var _follow: PathFollow2D = get_node(^"Route/Follow")
var _junk := {}
@onready var _look_a: Marker2D = %LookA
@onready var _look_b: Marker2D = %LookB
@onready var _mini: Node2D = %Cradle


func _ready() -> void:
	super()
	_mouth = %Lips
	for n: StringName in JUNK_AT:
		_junk[n] = get_node("%" + String(n))
	_show_junk()
	_attack.mixer_applied.connect(_shape)


func _process(delta: float) -> void:
	super(delta)
	_t += delta
	_lurch(delta)
	_grips(delta)
	_gum_arms()
	_hands()
	_shape()
	_junk_life(delta)
	_cradle_mini()
	_snap_pull()
	_v_pull()
	_snap_back_slide()


func _choose() -> StringName:
	var pick := super()
	var ok := true
	match pick:
		&"snap":
			ok = not _snap_target().is_empty()
		&"slingshot":
			ok = not _sling_target().is_empty()
		&"snap_back":
			ok = _live().size() >= 2
	if ok:
		return pick
	return &"shake" if not _history.is_empty() and _history.back() == &"stick" else &"stick"


func counter(id: int, at: Vector2) -> void:
	if _attack.current_animation == &"snap_back":
		return
	super(id, at)


static func _xf(xf: Array, pivot: Vector2, p: Vector2) -> Vector2:
	var y := pivot.y + (p.y - pivot.y) * float(xf[1])
	return Vector2(pivot.x + (p.x - pivot.x) * float(xf[0]) + float(xf[2]) * (pivot.y - y), y)


func _frame(k: int) -> int:
	if k == LEAN_TO:
		return LEAN_R if _lean_dir > 0.0 else LEAN_L
	if k == LEAN_FROM:
		return LEAN_L if _lean_dir > 0.0 else LEAN_R
	return clampi(k, REST, SWELL)


func _shape() -> void:
	var m := _frame(mid)
	var t := _frame(top)
	if (_hop_air > 0.0 or _hop_peel > 0.0) and String(_attack.current_animation).begins_with("idle"):
		m = LEAN_R if _hop_way > 0.0 else LEAN_L
	var b := B_REST
	if _hop_air > 0.0:
		b = B_REACH_R if _hop_way > 0.0 else B_REACH_L
	elif _hop_peel > 0.0:
		b = B_PEEL_R if _hop_way > 0.0 else B_PEEL_L
	elif splay >= 0.99:
		b = B_FLAT
	elif splay >= 0.5:
		b = B_SPLAY
	(_mid.get_node(^"Art") as Sprite2D).frame = m
	(_top.get_node(^"Art") as Sprite2D).frame = t
	(_base.get_node(^"Art") as Sprite2D).frame = b
	var stage := clampi(crack, 0, 2)
	_cracks[0].frame = stage * 9 + m
	_cracks[1].frame = stage * 9 + t
	var mx: Array = MID_XF[m]
	var tx: Array = TOP_XF[t]
	_top.position = (TOP_AT + _xf(mx, MID_PIVOT, TOP_PIVOT) - TOP_PIVOT).round()
	_face_node.position = (FACE_AT + _xf(tx, TOP_PIVOT, FACE_MID) - FACE_MID).round()
	_mid.rotation = lean * _lean_dir
	for i in 2:
		var arm: Node2D = _arms["HandL" if i == 0 else "HandR"][0]
		arm.position = (_xf(mx, MID_PIVOT, SHOULDERS[i]) - JOINT_MID).round()
	var now := Vector3i(m, t, b)
	if now != _shown:
		_shown = now
		for r in _ropes:
			r.dirty = true


func _grips(delta: float) -> void:
	for hand: String in _reach:
		var want := 1.0 if _grip_at.has(hand) else 0.0
		var w := lerpf(_grip_w.get(hand, 0.0), want, 1.0 - exp(-14.0 * delta))
		_grip_w[hand] = w
		if _grip_at.has(hand):
			_grip_pin[hand] = _grip_at[hand]
		if w < 0.001 or not _grip_pin.has(hand):
			continue
		var target: Node2D = _reach[hand][0]
		target.global_position = target.global_position.lerp(_grip_pin[hand], w)


func _gum_arms() -> void:
	for hand: String in _arms:
		var bones: Array = _arms[hand]
		var arm: Bone2D = bones[0]
		var fore: Bone2D = bones[1]
		var paw: Bone2D = bones[2]
		var target: Node2D = _reach[hand][0]
		var d := arm.position.distance_to((arm.get_parent() as Node2D).to_local(target.global_position))
		var s := clampf(d / 25.5, 1.0, 5.4)
		for bone: Bone2D in [arm, fore]:
			bone.length = ARM_BONE * s
		fore.position = Vector2(ARM_BONE * s, 0)
		paw.position = Vector2(ARM_BONE * s, 0)


func _hands() -> void:
	(_arms["HandL"][2].get_node(^"Art") as Sprite2D).frame = _hand_force.get("HandL", hand_l)
	(_arms["HandR"][2].get_node(^"Art") as Sprite2D).frame = _hand_force.get("HandR", hand_r)


func route_hop(air: float) -> void:
	var c := (_follow.get_parent() as Path2D).curve
	var at := _follow.progress
	var ahead := c.sample_baked(fposmod(at + 6.0, c.get_baked_length())) - c.sample_baked(at)
	if absf(ahead.x) > 0.5:
		_hop_way = signf(ahead.x)
	_hop_air = air
	_hop_peel = 0.0


func _lurch(delta: float) -> void:
	if _hop_air > 0.0:
		_hop_air -= delta
		if _hop_air <= 0.0:
			_hop_peel = PEEL
	elif _hop_peel > 0.0:
		_hop_peel -= delta


func _dress(p: int) -> void:
	var g: Array = GUM[p - 1]
	for side: Line2D in _mini.get_children():
		side.default_color = Color("c0cbdc") if p >= 3 else Color("63c74d")
		(side.get_node(^"Edge") as Line2D).default_color = g[0]


func stick_begin() -> void:
	_move.pause()


func stick_aim() -> void:
	var you := _player.global_position
	var d := _body.global_position.direction_to(you)
	if d == Vector2.ZERO:
		d = Vector2.DOWN
	var to_wall := _ray_out(you, d, Bullet.BOUNDS)
	var depth := BEHIND
	if to_wall < 12.0:
		depth = maxf(to_wall - 1.0, 0.0)
	elif to_wall - 10.0 < BEHIND:
		depth = to_wall - 10.0
	var p := you + d * depth
	var ends := _clip_line(p, d.orthogonal(), Bullet.BOUNDS.grow(-0.5))
	if ends.is_empty():
		ends.append(p - d.orthogonal() * 60.0)
		ends.append(p + d.orthogonal() * 60.0)
	var e0 := _snap_leg(ends[0])
	var e1 := _snap_leg(ends[1])
	if absf(you.x - _body.global_position.x) > 4.0:
		_lean_dir = signf(you.x - _body.global_position.x)
	_stick_ab.clear()
	_stick_ab.append(e0 if e0.x <= e1.x else e1)
	_stick_ab.append(e1 if e0.x <= e1.x else e0)
	_look_a.global_position = _stick_ab[0]
	_look_b.global_position = _stick_ab[1]
	if _face:
		_face.watch(_look_a)


func look_b() -> void:
	if _face:
		_face.watch(_look_b)


func stick_fling() -> void:
	if _stick_ab.size() < 2:
		return
	if _face:
		_face.watch(null)
	_make_room(1)
	var hl: Node2D = _arms["HandL"][2]
	var hr: Node2D = _arms["HandR"][2]
	_new_strand(_stick_ab[0], _stick_ab[1], hl, hr, false, _body.global_position, 0.25)
	_grip_at["HandL"] = _body.global_position + (_stick_ab[0] - _body.global_position).limit_length(WHIP)
	_grip_at["HandR"] = _body.global_position + (_stick_ab[1] - _body.global_position).limit_length(WHIP)
	for h: Node2D in [hl, hr]:
		_ride_puff(h, &"wet", _gum(), _body.global_position.direction_to(h.global_position).angle())
	sfx("Whoosh")


func grip_off() -> void:
	_grip_at.clear()


func _spit_count() -> int:
	return mini(1 + _extra() + (phase - 1), 9)


func chew_puff(i: int) -> void:
	sfx("Chomp")
	if i >= _spit_count():
		if i == _spit_count() and _attack.current_animation == &"stick":
			_to_smug.call_deferred(live_attack)
		face("chew")
	elif _dry():
		face("aim")
	else:
		face("spit")
		_puff_up()


func _to_smug(serial: int) -> void:
	if live_attack == serial and serial >= 0 and _attack.current_animation == &"stick" \
			and _attack.current_animation_position < STICK_SMUG:
		_attack.seek(STICK_SMUG, true)


func chew_spit(i: int) -> void:
	if i >= _spit_count():
		return
	if _dry():
		face("aim")
		return
	_shoot(&"spitball", _angle_to_player(), 60.0)
	_bubble.frame = POP_SMALL
	_ride_puff(_mouth, &"wet", LINT, _angle_to_player())
	sfx("Gas")


func _puff_up() -> void:
	if is_instance_valid(_player) and absf(_player.global_position.x - _body.global_position.x) > 4.0:
		_lean_dir = signf(_player.global_position.x - _body.global_position.x)
	if bubble_textures.size() >= phase:
		_bubble.texture = bubble_textures[phase - 1]
	_bubble.frame = 0
	_bubble.show()


func bubble_off() -> void:
	_bubble.hide()


func _dry() -> bool:
	var m := _mouth.global_position
	var you := _player.global_position
	for s in _live():
		if s.solid and s.blocks(m, you):
			return true
	return false


func _snap_target() -> Dictionary:
	var best := {}
	for s in _live():
		if not s.solid or s.count() < 3:
			continue
		for hand: String in ["HandL", "HandR"]:
			var sh: Vector2 = (_arms[hand][0] as Node2D).global_position
			var h: Vector2 = s.nearest(sh, 12.0)
			if h.distance_to(sh) > GUM_MAX:
				continue
			var score: float = s.count() * 1000.0 - s.nearest(_player.global_position).distance_to(_player.global_position)
			if best.is_empty() or score > best.score or (score == best.score and h.distance_to(sh) < best.reach):
				best = {s = s, h = h, hand = hand, score = score, reach = h.distance_to(sh)}
	return best


func snap_pick() -> void:
	_move.pause()
	_snap = _snap_target()
	if _snap.is_empty():
		return
	(_snap.s as Strand).own(live_attack)
	_lean_dir = signf(_snap.h.x - _body.global_position.x)
	_grip_at[_snap.hand] = _snap.h
	_look_a.global_position = _snap.h
	if _face:
		_face.watch(_look_a)


func snap_hook() -> void:
	if _snap.is_empty() or not is_instance_valid(_snap.s) or _snap.s.is_slack():
		_snap = {}
		return
	var s: Strand = _snap.s
	var n: Vector2 = (s.b - s.a).orthogonal().normalized()
	if n.dot(_player.global_position - _snap.h) < 0.0:
		n = -n
	_snap.n = n
	_hand_force[_snap.hand] = 2
	s.own(live_attack)
	s.hook(_snap.h)
	s.creak(true)
	sfx("Pop")


func _snap_pull() -> void:
	if not _snap.has("n") or _attack.current_animation != &"snap":
		return
	var s: Strand = _snap.s
	if not is_instance_valid(s) or s.is_slack():
		_snap = {}
		return
	var t := _attack.current_animation_position
	var depth := smoothstep(0.35, 1.25, t) * 16.0
	var shake := sin(t * 16.0 * TAU) * 1.5 * minf(depth / 8.0, 1.0)
	var to: Vector2 = _snap.h + _snap.n * (depth + shake)
	s.pull_to(to)
	_grip_at[_snap.hand] = to


func twang() -> void:
	if not _snap.has("n") or not is_instance_valid(_snap.s):
		_snap = {}
		return
	var s: Strand = _snap.s
	s.twang(_snap.h, _snap.n, 56.0 * _speed_mult())
	var m := _extra() - 2
	for j in m:
		var off := deg_to_rad(lerpf(-20.0, 20.0, j / maxf(m - 1.0, 1.0)))
		_shoot(_fleck(), (_snap.n as Vector2).angle() + off, 50.0, _snap.h)
	_puff_at(_snap.h, &"wet", _gum(), (_snap.n as Vector2).angle())
	_grip_at.erase(_snap.hand)
	_hand_force.erase(_snap.hand)
	_snap = {}
	Juice.shake(0.2)


func shake_pick() -> void:
	_move.pause()
	_shaking = 1 if _player.global_position.x - _body.global_position.x >= -10.0 else -1
	if absf(_player.global_position.x - _body.global_position.x) < 10.0:
		_shaking = 1
	_lean_dir = _shaking
	_shake_t = 0.0
	_aim = Vector2.INF
	sfx("Step")


func shake_aim() -> void:
	_aim = _player.global_position


func _junk_life(delta: float) -> void:
	if _shaking != 0:
		_shake_t += delta * tempo()
	var m := maxi(_shown.x, 0)
	var t := maxi(_shown.y, 0)
	var amp := lerpf(0.05, 0.35, clampf(_shake_t / 0.85, 0.0, 1.0))
	var i := 0
	for n: StringName in _junk:
		var j: Node2D = _junk[n]
		var on_top: bool = JUNK_AT[n][1]
		var p: Vector2 = JUNK_AT[n][0]
		var rest: Vector2 = (_xf(TOP_XF[t], TOP_PIVOT, p) - JOINT_TOP) if on_top \
			else (_xf(MID_XF[m], MID_PIVOT, p) - JOINT_MID)
		var off := Vector2.ZERO
		var rot: float = j.get_meta(&"rest_rot")
		if _shaking != 0 and (SIDE_JUNK[_shaking] as Array).has(n):
			var knock := (1.0 if m == LEAN_L else -1.0) * (1.0 if i % 2 else -1.0)
			off.x = roundf(_shaking * 2.0 * clampf(_shake_t / 0.85, 0.0, 1.0))
			if String(n).begins_with("Pencil") and _aim != Vector2.INF:
				var want := j.global_position.direction_to(_aim).angle() - (j.get_parent() as Node2D).global_rotation
				rot = want + 0.03 * knock
			else:
				rot += amp * knock
			if String(n).begins_with("Clip") and _rig.will_tick():
				var art := j.get_node(^"Art") as Sprite2D
				art.frame = (art.frame + 1) % 4
		elif rattle > 0.0:
			var beat := int(_t * 6.0) + i
			off = Vector2(1 if beat % 2 else -1, 1 if beat % 3 == 0 else 0)
			rot += 0.15 * (1.0 if beat % 2 else -1.0)
		if _popping.has(n):
			var k := 1.0 - clampf(float(_popping[n]) / 0.2, 0.0, 1.0)
			_popping[n] = float(_popping[n]) + delta * tempo()
			off += (p - Vector2(40, 46)).normalized() * 3.0 * ceilf(k * 3.0) / 3.0
			if k <= 0.0:
				_popping.erase(n)
		j.position = (rest + off).round()
		j.rotation = rot
		i += 1


func shake_fling() -> void:
	if _shaking == 0:
		return
	if _aim == Vector2.INF:
		_aim = _player.global_position
	var n := clampi(_extra() - 2, 1, 4)
	var clips := 0
	for junk: StringName in SIDE_JUNK[_shaking]:
		var j: Node2D = _junk[junk]
		var art: Sprite2D = j.get_node(^"Art")
		if not art.visible:
			continue
		var at := j.global_position
		var a := at.direction_to(_aim).angle()
		if junk.begins_with("Pencil"):
			_shoot(&"pencil", a, 92.0, at)
		elif junk == &"Eraser":
			_shoot(&"eraser", a, 40.0, at, {bounces = 1})
		else:
			if clips >= n:
				continue
			var kk := floori(clips / 2.0)
			var s := -1.0 if clips % 2 == 0 else 1.0
			_shoot(&"clip", a + s * deg_to_rad(10.0 + 8.0 * kk), 54.0, at, {curve = s * (0.8 + 0.25 * kk), spin = 14.0})
			clips += 1
		art.hide()
		_flung.append(junk)
		_puff_at(at, &"wet", _gum(), a, 0.0)
	_junk_out = true
	_shaking = 0
	sfx("Clank")
	Juice.shake(0.2)


func junk_back() -> void:
	_shaking = 0
	var was_out := _junk_out
	_junk_out = false
	_show_junk()
	var flung := _flung.duplicate()
	_flung.clear()
	if not was_out or flung.is_empty():
		return
	var at := Vector2.ZERO
	for n: StringName in flung:
		var art: Sprite2D = (_junk[n] as Node2D).get_node(^"Art")
		if not art.visible:
			continue
		_popping[n] = 0.0
		at += art.global_position / flung.size()
	_puff_at(at, &"wet", _gum(), _body.global_position.direction_to(at).angle(), 0.05)


func _show_junk() -> void:
	for n: StringName in _junk:
		var j: Node2D = _junk[n]
		if not j.has_meta(&"rest_rot"):
			j.set_meta(&"rest_rot", j.rotation)
		j.rotation = j.get_meta(&"rest_rot")
		(j.get_node(^"Art") as Sprite2D).visible = FORM_JUNK[phase].has(n)


func cradle_pick() -> void:
	_move.pause()
	var hexa := phase >= 3
	_cradle_flip = not _cradle_flip
	var n := 6 if hexa else 4
	var open: Array = [0, 2, 4] if hexa else [0, 1 if _cradle_flip else 3]
	_cradle = {n = n, r = 42.0 if hexa else 40.0, open = open, c = _player.global_position, locked = false}
	_weave = 0
	_mini.show()
	sfx("Step")


func cradle_weave(k: int) -> void:
	_weave = k


func cradle_lock() -> void:
	if _cradle.is_empty():
		return
	var you := _player.global_position
	var fit := minf(minf(you.x - FLOOR.position.x, FLOOR.end.x - you.x), minf(you.y - FLOOR.position.y,
		FLOOR.end.y - you.y)) - 6.0
	var r := clampf(fit, 24.0, _cradle.r)
	_cradle.r = r
	var room := FLOOR.grow(-(r + 6.0))
	_cradle.c = you.clamp(room.position, room.end)
	_cradle.locked = true
	_weave = 6


func _vertex(i: int, c: Vector2, r: float) -> Vector2:
	var n: int = _cradle.n
	var th0: float = c.direction_to(_body.global_position).angle() - PI / n
	return c + Vector2.from_angle(th0 + TAU * i / n) * r


func _cradle_mini() -> void:
	if not _mini.visible or _cradle.is_empty() or not (_rig.will_tick() or _rig.ticked):
		return
	var hl: Vector2 = (_arms["HandL"][2] as Node2D).global_position
	var hr: Vector2 = (_arms["HandR"][2] as Node2D).global_position
	var center := (hl + hr) * 0.5 + Vector2(0, -3)
	var c: Vector2 = _cradle.c if _cradle.locked else _player.global_position
	var n: int = _cradle.n
	var r := MINI_R
	for i in 6:
		var side: Line2D = _mini.get_node("Side%d" % i)
		side.visible = i < n and i < _weave and not (_cradle.open as Array).has(i)
		if side.visible:
			var p0 := center + (_vertex(i, c, 1.0) - c) * r
			var p1 := center + (_vertex(i + 1, c, 1.0) - c) * r
			side.points = PackedVector2Array([p0.round(), p1.round()])
			(side.get_node(^"Edge") as Line2D).points = side.points


func cradle_fling() -> void:
	if _cradle.is_empty():
		return
	var c: Vector2 = _cradle.c
	var r: float = _cradle.r
	var n: int = _cradle.n
	var closed: Array = []
	for i in n:
		if not (_cradle.open as Array).has(i):
			closed.append(i)
	_make_room(closed.size())
	var hl: Vector2 = (_arms["HandL"][2] as Node2D).global_position
	var hr: Vector2 = (_arms["HandR"][2] as Node2D).global_position
	var center := (hl + hr) * 0.5 + Vector2(0, -3)
	for i in closed:
		var v0 := _vertex(i, c, r)
		var v1 := _vertex(i + 1, c, r)
		var m0 := center + (_vertex(i, c, 1.0) - c) * MINI_R
		var m1 := center + (_vertex(i + 1, c, 1.0) - c) * MINI_R
		_new_strand(v0, v1, m0, m1, true, c, 0.2)
	_puff_at(center, &"wet", _gum(), -PI / 2.0)
	_mini.hide()
	sfx("Whoosh")


func cradle_burst(_k: int) -> void:
	if _dry():
		face("aim")
		sfx("Chomp")
		return
	var count := clampi(_extra() - 2, 2, 4)
	var base := _angle_to_player()
	var speeds := [56.0, 51.0, 46.0, 41.0]
	for i in count:
		var jit := deg_to_rad(3.0) * (0.0 if i == 0 else (1.0 if i % 2 else -1.0))
		_shoot(&"spitball", base + jit, speeds[i])
	_bubble.frame = POP_SMALL
	_ride_puff(_mouth, &"wet", LINT, base)
	sfx("Gas")


func burst_puff(_k: int) -> void:
	if _dry():
		face("aim")
		return
	face("spit")
	_puff_up()


func _sling_target() -> Dictionary:
	var best := {}
	var me := _body.global_position
	for s in _live():
		if not s.solid or s.count() < 4:
			continue
		var m: Vector2 = s.nearest(me, 16.0)
		if m.distance_to(me) > 110.0:
			continue
		var n: Vector2 = (s.b - s.a).orthogonal().normalized()
		if n.dot(_player.global_position - m) > 0.0:
			n = -n
		var room := _sling_room().grow(12.0)
		if not room.has_point(m + n * V_DEPTH + Vector2(0, 7)) or not room.has_point(m + n * BITE_GAP + Vector2(0, 7)):
			continue
		if best.is_empty() or s.count() > best.s.count() \
				or (s.count() == best.s.count() and m.distance_to(me) < best.m.distance_to(me)):
			best = {s = s, m = m}
	return best


func _sling_room() -> Rect2:
	var lo := Vector2(FLOOR.position.x + 14.0, TOP_Y)
	return Rect2(lo, Vector2(FLOOR.end.x - 14.0, FLOOR.end.y - 34.0) - lo)


func sling_pick() -> void:
	_move.pause()
	_sling = _sling_target()
	if _sling.is_empty():
		return
	var s: Strand = _sling.s
	s.own(live_attack)
	var n: Vector2 = (s.b - s.a).orthogonal().normalized()
	if n.dot(_player.global_position - _sling.m) > 0.0:
		n = -n
	_sling.away = n
	_sling.off = _mouth.global_position - _body.global_position
	_sling.dir = -n
	var to: Vector2 = _sling.m + n * BITE_GAP - _sling.off
	var room := _sling_room()
	_sling.land = to.clamp(room.position, room.end)
	_lean_dir = signf(_sling.m.x - _body.global_position.x)
	_look_a.global_position = _sling.m
	if _face:
		_face.watch(_look_a)


func sling_hop() -> void:
	sfx("Whoosh")
	if _sling.is_empty():
		return
	var to: Vector2 = _sling.land
	_tween_body().tween_property(_body, ^"position", to - (_body.get_parent() as Node2D).global_position,
		0.3 / tempo()).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func sling_bite() -> void:
	sfx("Chomp")
	if _sling.is_empty() or not is_instance_valid(_sling.s) or _sling.s.is_slack():
		_sling = {}
		return
	if _face:
		_face.watch(null)
	var s: Strand = _sling.s
	s.own(live_attack)
	s.hook(_sling.m)
	s.creak(true)
	s.bitten(true)
	_sling.on = true
	_sling.locked = false
	if _body_tween:
		_body_tween.kill()


func _v_pull() -> void:
	if not _sling.get("on", false) or _attack.current_animation != &"slingshot":
		return
	var s: Strand = _sling.s
	if not is_instance_valid(s) or s.is_slack():
		_sling = {}
		return
	var t := _attack.current_animation_position
	if t > 1.95:
		return
	if not _sling.locked:
		var want: Vector2 = (_sling.m as Vector2).direction_to(_player.global_position)
		_sling.dir = (_sling.dir as Vector2).slerp(want, 0.2).normalized()
	var f := smoothstep(0.75, 1.95, t)
	var apex: Vector2 = _sling.m - _sling.dir * lerpf(BITE_GAP, V_DEPTH, f)
	_sling.off = _mouth.global_position - _body.global_position
	var room := _sling_room()
	var off: Vector2 = _sling.off
	apex = apex.clamp(room.position + off, room.end + off).clamp(FLOOR.position + Vector2(14, 14),
		FLOOR.end - Vector2(14, 14))
	apex += (_sling.dir as Vector2).orthogonal() * sin(t * 18.0 * TAU) * 0.6 * f
	_sling.apex = apex
	s.pull_to((_sling.m as Vector2).lerp(apex, smoothstep(0.75, 0.83, t)))
	s.pouch(f)
	s.thin(1.0 - 0.5 * f)
	_body.global_position = apex - _sling.off


func heel_tap(k: int) -> void:
	sfx("Bonk")
	_dust_ring(6)
	if k == 0 and _sling.get("on", false):
		_sling.locked = true
		var x := (_sling.dir as Vector2).x
		if absf(x) > 0.2:
			_lean_dir = signf(x)


func sling_fire() -> void:
	sfx("Boing")
	if not _sling.get("on", false) or not is_instance_valid(_sling.s):
		_sling = {}
		return
	var s: Strand = _sling.s
	var dir: Vector2 = _sling.dir
	var apex: Vector2 = _sling.get("apex", s.k)
	s.creak(false)
	s.release(dir, _speed_mult())
	for j in maxi(_extra() - 3, 0):
		var jit := deg_to_rad(3.0) * (1.0 if j % 2 else -1.0)
		_shoot(_fleck(), dir.angle() + jit, 52.0, apex)
	_puff_at(apex, &"wet", _gum(), dir.angle())
	_sling.on = false
	shove(_body.position - dir * 6.0, 0.12)
	Juice.shake(0.35)


func eye_home() -> void:
	_look_a.global_position = (_body.get_parent() as Node2D).global_position
	if _face:
		_face.watch(_look_a)


func sling_home() -> void:
	sfx("Whoosh")
	_sling = {}
	shove_home(0.5)


func snap_back_start() -> void:
	_move.pause()
	var c := _body.global_position + Vector2(0, 6)
	_sb = {c = c, dirs = {}, lines = []}
	for s in _live():
		s.contract_begin(c)
		s.shiver = true
		_sb.lines.append(s.old_line())
		for b in s.shots():
			_sb.dirs[b] = c.direction_to(b.global_position)
	sfx("Crack")


func _snap_back_slide() -> void:
	if _sb.is_empty() or _attack.current_animation != &"snap_back":
		return
	var t := _attack.current_animation_position
	if t > 2.5:
		return
	var f := 0.06 * smoothstep(0.0, 1.0, t) if t < 1.0 else lerpf(0.06, 1.0, smoothstep(1.0, 2.5, t))
	if is_instance_valid(_player) and (_player.global_position - _body.global_position).abs() <= KEEP_OUT:
		var feet: Vector2 = _player.global_position + Strand.FEET
		for s in _live():
			if s.solid and s.nearest(feet).distance_to(feet) < Strand.CLEAR + 3.0:
				s.solid = false
				for seg in s.get_node(^"Wall").get_children():
					seg.set_deferred(&"disabled", true)
	for s in _live():
		s.contract(f)
		if f < 0.9:
			for b in s.shots():
				if not _sb.dirs.has(b):
					_sb.dirs[b] = (_sb.c as Vector2).direction_to(b.global_position)


func snap_back_burst() -> void:
	if _sb.is_empty():
		return
	var c: Vector2 = _sb.c
	var mult := _speed_mult()
	var shots: Array = []
	var flecks: Array[Vector2] = []
	for s in _live():
		for b in s.shots():
			var d: Vector2 = _sb.dirs.get(b, Vector2.ZERO)
			if d == Vector2.ZERO:
				continue
			shots.append([s, b, d])
	for line: Array in _sb.lines:
		for j in maxi(_extra() - 3, 0):
			var p: Vector2 = (line[0] as Vector2).lerp(line[1], (j + 0.5) / maxf(_extra() - 3.0, 1.0))
			flecks.append(c.direction_to(p))
	var room := maxi(48 - shots.size(), 0)
	if flecks.size() > room:
		var kept: Array[Vector2] = []
		for i in room:
			kept.append(flecks[int(i * flecks.size() / float(room))])
		flecks = kept
	for e: Array in shots.slice(0, 48):
		var s: Strand = e[0]
		s.launch(e[1], (e[2] as Vector2) * 48.0 * mult, c + (e[2] as Vector2) * 26.0)
	for d in flecks:
		_shoot(_fleck(), d.angle(), 48.0, c + d * 26.0)
	var clear := not is_instance_valid(_player)
	if not clear:
		clear = true
		for e: Array in shots.slice(0, 48):
			if _player.global_position.distance_to(c + (e[2] as Vector2) * 26.0) < 26.0:
				clear = false
		for d in flecks:
			if _player.global_position.distance_to(c + d * 26.0) < 26.0:
				clear = false
	if clear:
		Juice.hitstop(0.05)
	var ring: Node2D = Juice.spawn(RING, c, &"trails_layer")
	if ring:
		ring.modulate = GUM[phase - 1][2]
		ring.z_index = 0
		ring.scale = Vector2(2, 2)
	for s in _live():
		s.slack()
	_sb = {}
	_puff_at(c, &"wet", _gum())
	_gum_pop()
	_gum_pop()
	Juice.shake(0.5)
	arena_react(&"thud")
	sfx("Boom")


func recoil() -> void:
	shove(_player.global_position.direction_to(_body.global_position) * 5.0, 0.12)
	for s in _live():
		s.sag()


func clear_floor() -> void:
	_grip_at.clear()
	_hand_force.clear()
	if _face:
		_face.watch(null)
	if not dead:
		_move.play()


func slack_all() -> void:
	for s in _live():
		s.slack()


func _on_phase(p: int) -> void:
	slack_all()
	_dress(p)


func _on_interrupt() -> void:
	var cur := _attack.current_animation
	var cut := _my_serial if unlocks.values().any(func(a: Array) -> bool: return a.has(cur)) else -1
	_grip_at.clear()
	_hand_force.clear()
	if _face:
		_face.watch(null)
	for s in _live():
		s.creak(false)
		s.shiver = false
		if cut >= 0 and s.held_by == cut:
			s.relax()
	for h in get_tree().get_nodes_in_group(&"chewy_hazard"):
		if dead or h.get(&"attack_id") == cut:
			h.fizzle()
	_mini.hide()
	_bubble.hide()
	_cradle = {}
	if _junk_out or _shaking != 0:
		junk_back()
	if cur == &"snap_back":
		slack_all()
		crack = 1
	_sb = {}
	_snap = {}
	_sling = {}
	(_body.get_node(^"BodyHit/Shape") as CollisionShape2D).set_deferred(&"disabled", false)
	shove_home(0.25)
	clear_floor()


func _live() -> Array:
	_strands = _strands.filter(func(s: Variant) -> bool: return is_instance_valid(s) and not s.is_slack())
	return _strands


func _make_room(n: int) -> void:
	var live := _live()
	while live.size() + n > STRAND_MAX[phase - 1] and not live.is_empty():
		live.pop_front().slack()
		live = _live()


func _new_strand(a: Vector2, b: Vector2, src_a: Variant, src_b: Variant, floor_blobs: bool, side: Vector2,
		t: float) -> Strand:
	var s: Strand = STRAND.instantiate()
	s.setup(self, a, b, src_a, src_b, floor_blobs, side, phase, live_attack)
	%Strands.add_child(s)
	var g: Array = GUM[phase - 1]
	(s.get_node(^"Edge") as Line2D).default_color = g[0]
	(s.get_node(^"Line") as Line2D).default_color = g[1]
	(s.get_node(^"Shine") as Line2D).default_color = g[2]
	(s.get_node(^"Specks") as CanvasItem).hide()
	s.fling(t)
	_strands.append(s)
	return s


func _ray_out(o: Vector2, d: Vector2, r: Rect2) -> float:
	var t := INF
	if d.x > 0.0001:
		t = minf(t, (r.end.x - o.x) / d.x)
	elif d.x < -0.0001:
		t = minf(t, (r.position.x - o.x) / d.x)
	if d.y > 0.0001:
		t = minf(t, (r.end.y - o.y) / d.y)
	elif d.y < -0.0001:
		t = minf(t, (r.position.y - o.y) / d.y)
	return maxf(t, 0.0)


func _clip_line(p: Vector2, d: Vector2, r: Rect2) -> Array[Vector2]:
	var lo := -INF
	var hi := INF
	for axis in 2:
		var dp := d[axis]
		var lo_r := r.position[axis]
		var hi_r := r.end[axis]
		if absf(dp) < 0.0001:
			if p[axis] < lo_r or p[axis] > hi_r:
				return []
			continue
		var t1 := (lo_r - p[axis]) / dp
		var t2 := (hi_r - p[axis]) / dp
		lo = maxf(lo, minf(t1, t2))
		hi = minf(hi, maxf(t1, t2))
	if lo > hi:
		return []
	return [p + d * lo, p + d * hi]


func _snap_leg(q: Vector2) -> Vector2:
	var left := absf(q.x - Bullet.BOUNDS.position.x) < 1.0
	var right := absf(q.x - Bullet.BOUNDS.end.x) < 1.0
	if not left and not right:
		return q
	for leg in LEGS:
		if (leg.x < 160.0) == left and absf(q.y - leg.y) <= 18.0:
			return Vector2(leg.x + (5.0 if left else -5.0), leg.y)
	return q


func _puff_at(at: Vector2, kind: StringName, tint := Color.TRANSPARENT, angle := -PI / 2.0, skip := 0.05) -> void:
	var look := Bullet.fx_for(kind)
	var m: Node2D = MUZZLE.instantiate()
	m.theme = look[0]
	m.tint = tint if tint.a > 0.0 else look[1]
	m.skip = skip
	_fx.add_child(m)
	m.global_position = at
	m.global_rotation = angle + randf_range(-0.2, 0.2)


func _ride_puff(on: Node2D, theme: StringName, tint: Color, angle: float) -> void:
	var m: Node2D = MUZZLE.instantiate()
	m.theme = theme
	m.tint = tint
	m.skip = 0.05
	on.add_child(m)
	m.global_rotation = angle


func _gum() -> Color:
	return GUM[phase - 1][1]


func _fleck() -> StringName:
	return [&"fleck", &"fleck_2", &"fleck_3"][phase - 1]


func _gum_pop() -> void:
	var at := _body.global_position + Vector2(randf_range(-22, 22), randf_range(-24, 14))
	_puff_at(at, &"wet", _gum(), _body.global_position.direction_to(at).angle())


func phase_fx() -> void:
	phase_beat()
	_dust_ring(8)


func phase_pop() -> void:
	Juice.shake(0.35)
	_dust_ring(6)
	_gum_pop()
	_gum_pop()


func gum_pop() -> void:
	_gum_pop()


func splat_puff() -> void:
	_puff_at(_body.global_position + Vector2(0, 32), &"wet", _gum())


func pop_fx() -> void:
	death_boom()
	var c := (%Lips as Node2D).global_position
	var ring: Node2D = Juice.spawn(RING, c)
	if ring:
		ring.modulate = Color("c0cbdc")
	var shreds := %PopShreds as Node2D
	shreds.get_node(^"Anim").play(&"pop")


func death_pop() -> void:
	for i in 2:
		var at := _body.global_position + Vector2(randf_range(-22, 22), randf_range(-24, 14))
		_puff_at(at, &"wet", GUM[2][1], _body.global_position.direction_to(at).angle())
	Juice.shake(0.3)


func _speed_mult() -> float:
	return (1.0 + 0.1 * (phase - 1)) * (1.0 + 0.08 * tier)
