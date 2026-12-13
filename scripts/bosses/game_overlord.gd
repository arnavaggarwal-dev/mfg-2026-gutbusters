extends Boss

const RUNNER := preload("res://scenes/bosses/game_overlord/runner.tscn")
const JET := preload("res://scenes/bosses/game_overlord/jet.tscn")
const PIECE := preload("res://scenes/bosses/game_overlord/piece.tscn")
const BLOCK := preload("res://scenes/bosses/game_overlord/block_cell.tscn")
const WALL := preload("res://scenes/bosses/game_overlord/static_wall.tscn")
const HELD := preload("res://scripts/overlord_held.gd")

const FLOOR := Rect2(12, 22, 296, 150)
const DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
const GLOVE := {"grip": 0, "open": 1, "point": 2, "press": 3, "lift": 4, "fist": 5, "slap": 6}
const GRIP := {0: Vector2(0.5, -3.5), 1: Vector2(0.5, -4.5), 2: Vector2(0.5, -1.5), 3: Vector2(-0.5, -3.5),
	4: Vector2(1.5, -3.5)}
const MINI := {&"focus": 0, &"smug": 1, &"strain": 2, &"shock": 3, &"eye_roll": 4, &"rage": 5, &"idle": 6,
	&"bored": 6, &"worried": 7}
const MOOD_FEED := {&"bored": &"insert_coin", &"dizzy": &"roll"}
const FULL_FEEDS: Array[StringName] = [&"game_over_red", &"game_over", &"boot", &"new_high_score", &"type_gas",
	&"off", &"static_red", &"static_burst", &"haha"]
const MOOD_BROWS := {&"smug": Vector2(0.0, -0.25), &"rage": Vector2(0.3, -0.3), &"strain": Vector2(-0.2, 0.2),
	&"worried": Vector2(-0.2, 0.2), &"eye_roll": Vector2(-0.2, -0.2), &"focus": Vector2(0.1, 0.1)}
const MOTION := [Vector2(6.5, 0.5), Vector2(7.5, 0.4), Vector2(8.0, 0.6)]
const WALK := [Vector4(7.0, 0.06, 1.5, 26.0), Vector4(9.0, 0.03, 2.5, 30.0)]

const SHAPES := [
	[[Vector2(-1, 0), Vector2(0, 0), Vector2(1, 0), Vector2(1, -1)], 0, Color("b55088")],
	[[Vector2(-1, 0), Vector2(0, 0), Vector2(1, 0), Vector2(0, -1)], 1, Color("63c74d")],
	[[Vector2(-1, 0), Vector2(0, 0), Vector2(0, -1), Vector2(1, -1)], 2, Color("f77622")],
	[[Vector2(-1, 0), Vector2(0, 0), Vector2(1, 0), Vector2(2, 0)], 3, Color("0099db")],
]
const JAB := 0
const SWEEP := 1
const SPECIAL := 2
const LEAD := [1.4, 1.3, 1.1]
const LEG := 0.8
const DUST := Color("c0cbdc")
const GLOW_PIXEL := Color("feae34")
const GLOW_ORB := Color("b55088")
const GLOW_JET := Color("2ce8f5")
const PUFF_TINT := {&"pixel": Color("feae34"), &"orb": Color("b55088")}
const ENGLISH := Vector2(2.0, 1.0)

var uncounterable: Array[StringName] = [&"power_off"]

var _want := Vector2i.ZERO
var _show := Vector2i.ZERO
var _sprites: Array[PixelSprite] = []
var _left_free := false
var _dip := 0.0
var _tremble := 0.0

var _form := 0
var _mood := &"bored"
var _demo := false
var _feed := &""
var _jaw := 0.0
var _jaw_want := 0.0
var _lean := 0.0
var _buttons := {"A": 0.0, "B": 0.0}
var _glove_back := {"L": [-1, 0.0], "R": [-1, 0.0]}
const CAB_Y := 25.0
const HOP_PX := 5.0
var _trem_s := 1.0
var _jolt_px := Vector2.ZERO
var _jolt_t := 0.0
var _hop_t := -1.0
var _hop_air := 0.17
var _hop_gap := 0.0
var _since_hop := 10.0
var _landed := true
var _chip_i := 0
var _anim_acc := 0.0
var _tick_acc := 0.0
var _part_acc := 0.0
var _parts: Array[CPUParticles2D] = []
var _stomp := 0
var _stomp_rest := []

var _n := 0
var _crumbs: Array = []
var _last_sign := {0: 1, 1: 1}
var _side := 1.0
var _spot := Vector2.ZERO
var _tokens := 0
var _combo: Array[int] = []
var _orbs: Array[Bullet] = []
var _bag: Array = []
var _piece: PixelSprite
var _piece_no := 0
var _bombs: Array = []
var _walls := {}
var _box := Rect2()
var _box_step := Vector2i.ZERO
var _box_last := Vector2i.ZERO
var _y0 := 0.0
var _x0 := 0.0

@onready var _rig = _visual.get_node(^"Rig")
@onready var _rig_rest: Vector2 = _rig.position
@onready var _cab: Bone2D = _rig.get_node(^"Cabinet")
@onready var _marquee: Bone2D = _cab.get_node(^"Marquee")
@onready var _screen: Bone2D = _marquee.get_node(^"Screen")
@onready var _panel: Bone2D = _cab.get_node(^"Panel")
@onready var _panel_rest := _panel.position
@onready var _stick: Bone2D = _panel.get_node(^"Joystick")
@onready var _stick_rest := _stick.position
@onready var _stick_art: Sprite2D = _stick.get_node(^"Art")
@onready var _btn_art := {"A": _panel.get_node(^"ButtonA/Art"), "B": _panel.get_node(^"ButtonB/Art")}
@onready var _brows: Array[Bone2D] = [_marquee.get_node(^"BrowL"), _marquee.get_node(^"BrowR")]
@onready var _tilt_art: Sprite2D = _marquee.get_node(^"Tilt/Art")
@onready var _sticker: Sprite2D = _cab.get_node(^"StickerFlap/Art")
@onready var _legs := {"L": [_cab.get_node(^"ThighL"), _cab.get_node(^"ThighL/ShinL"),
	_cab.get_node(^"ThighL/ShinL/ShoeL/Art")], "R": [_cab.get_node(^"ThighR"), _cab.get_node(^"ThighR/ShinR"),
	_cab.get_node(^"ThighR/ShinR/ShoeR/Art")]}
@onready var _gloves := {"L": %GloveL, "R": %GloveR}
@onready var _flap: Marker2D = %Flap
@onready var _face_mini: Sprite2D = %FaceMini
@onready var _highway: Node2D = %Highway
@onready var _lane: Sprite2D = _highway.get_node(^"Lane")
@onready var _mini: Node2D = %Mini
@onready var _squeeze: Sprite2D = %Squeeze
@onready var _line: Sprite2D = %Line
@onready var _square: Sprite2D = %Square
@onready var _dot: Sprite2D = %Dot
@onready var _crack: Sprite2D = %Crack
@onready var _junk: Sprite2D = %Junk
@onready var _feet: CollisionShape2D = %Feet.get_node(^"Shape")
@onready var _body_hit: CollisionShape2D = _body.get_node(^"BodyHit/Shape")
@onready var _aim_mark: Marker2D = %AimMark
@onready var _kit: Node2D = %Kit
@onready var _screen_anim: AnimationPlayer = %ScreenAnim
@onready var _chase: AnimationPlayer = %Chase
@onready var _tilt_anim: AnimationPlayer = %TiltFlicker
@onready var _junk_anim: AnimationPlayer = %JunkAnim
@onready var _sticker_anim: AnimationPlayer = %StickerAnim
@onready var _ik_l: Marker2D = _marquee.get_node(^"IKHandL")
@onready var _face_ci: Node2D = _face


func _ready() -> void:
	HELD.clock = _rig
	_parts.assign([%Drip, %Sparks, %Smoke] + range(6).map(func(i: int) -> Node: return get_node("Chips%d" % i)))
	super()
	(_body.get_node(^"Shadow") as CanvasItem).z_index = -2
	_tilt_art.hide()
	_sticker.hide()
	_sticker_anim.stop()
	_junk_anim.stop()
	_apply_form()


func _process(delta: float) -> void:
	super(delta)
	var k := delta * tempo()
	_since_hop += delta * _move.speed_scale
	if _hop_t >= 0.0:
		_hop_t += delta * _move.speed_scale
	_anim_acc += delta
	_part_acc += delta
	_tick_acc += k


func _draw_clock(delta: float) -> void:
	var tick: bool = _rig.will_tick()
	for p in _parts:
		p.speed_scale = _part_acc / delta if tick and delta > 0.0 else 0.0
	if not tick:
		return
	_part_acc = 0.0
	var k := _tick_acc
	_tick_acc = 0.0
	for a: AnimationPlayer in [_screen_anim, _chase, _tilt_anim, _junk_anim, _sticker_anim]:
		a.advance(_anim_acc)
	_anim_acc = 0.0
	var idx := _dir_index(_show)
	_stick_art.frame = _form * 5 + idx
	_stick.position = _stick_rest + Vector2(0, 1 if _dip > 0.0 else 0)
	_trem_s = -_trem_s
	_stick.rotation = 0.08 * _trem_s if _tremble > 0.0 else 0.0
	if not _left_free:
		_ik_l.global_position = _stick.to_global(GRIP[idx]).round()
		(_gloves["L"] as Sprite2D).frame = GLOVE["grip"]
	_jaw = move_toward(_jaw, _jaw_want, 0.5)
	_panel.position = _panel_rest + Vector2(0, roundf(3.0 * _jaw))
	_panel.rotation = 0.04 * _jaw
	for b: String in _buttons:
		_buttons[b] = maxf(_buttons[b] - k, 0.0)
		var t: float = _buttons[b]
		(_btn_art[b] as Sprite2D).frame = 1 if t > 0.12 else (2 if t > 0.0 else 0)
	for s: String in _glove_back:
		var e: Array = _glove_back[s]
		if e[0] >= 0:
			e[1] -= k
			if e[1] <= 0.0:
				(_gloves[s] as Sprite2D).frame = e[0]
				e[0] = -1
	var bw: Vector2 = MOOD_BROWS.get(_mood, Vector2.ZERO)
	for i in 2:
		_brows[i].rotation = bw[i]
	_walk_body()
	_screen_extras()
	_dip = maxf(_dip - k, 0.0)
	_tremble = maxf(_tremble - k, 0.0)
	_jolt_t = maxf(_jolt_t - k, 0.0)


func _jolt(px: Vector2, seconds := 0.1) -> void:
	_jolt_px = px
	_jolt_t = seconds


func route_hop(air: float) -> void:
	if _since_hop > 0.2 and _since_hop < 1.5:
		_hop_gap = _since_hop
	_since_hop = 0.0
	_hop_air = air
	_hop_t = 0.0
	_landed = false


func _walk_body() -> void:
	var anim := String(_attack.current_animation)
	var walking := anim.begins_with("idle") and not dead
	var air := 0.0
	var dy := 0
	var shoes := 0
	if walking:
		if _hop_t >= 0.0 and _hop_t < _hop_air:
			air = roundf(sin(PI * _hop_t / _hop_air) * HOP_PX)
			shoes = 3
		elif _hop_t >= _hop_air and _hop_t < _hop_air + 0.17:
			dy = 3 if phase >= 3 else 2
			if not _landed:
				_landed = true
				_land()
		elif _hop_gap > 0.0 and _since_hop > _hop_gap - 0.09 and _since_hop < _hop_gap + 0.05:
			dy = 1
		if _hop_t > _hop_air + 0.17:
			_hop_t = -1.0
		_cab.position = Vector2(0, CAB_Y + dy)
		_cab.rotation = 0.0
		for s: String in _legs:
			var leg: Array = _legs[s]
			(leg[1] as Bone2D).position = Vector2(0, 3 - dy)
			(leg[2] as Sprite2D).frame = shoes
	elif _stomp > 0 and not dead:
		var up := _stomp == 1
		_cab.position = Vector2(0, CAB_Y + (0 if up else 2))
		for s: String in _legs:
			var leg: Array = _legs[s]
			(leg[1] as Bone2D).position = Vector2(0, 1 if up and s == "R" else (3 if up else 1))
			(leg[2] as Sprite2D).frame = 1 if up and s == "R" else 0
	var eng := Vector2(_show) * ENGLISH if not dead else Vector2.ZERO
	var jolt := _jolt_px if _jolt_t > 0.0 else Vector2.ZERO
	_rig.rotation = 0.0
	_rig.scale = Vector2.ONE
	_rig.position = _rig_rest + (eng + jolt + Vector2(roundf(_lean * 20.0), -air)).round()


func _stomp_from(step: int) -> void:
	if step > 0 and _stomp == 0:
		_stomp_rest = [_cab.position] + _legs.values().map(func(l: Array) -> Array:
			return [(l[1] as Node2D).position, (l[2] as Sprite2D).frame])
	elif step == 0 and _stomp > 0:
		_cab.position = _stomp_rest[0]
		for i in 2:
			var l: Array = _legs.values()[i]
			(l[1] as Node2D).position = _stomp_rest[i + 1][0]
			(l[2] as Sprite2D).frame = _stomp_rest[i + 1][1]
	_stomp = step


func _land() -> void:
	var feet := _body.global_position + Vector2(0, 34)
	var trails := get_tree().get_first_node_in_group(&"trails_layer")
	_puff_at(feet + Vector2(-18, 0), Color("8b9bb4"), PI, 0.05, trails)
	_puff_at(feet + Vector2(16, 0), Color("8b9bb4"), 0.0, 0.05, trails)
	if phase >= 3:
		sfx("Thud")
		Juice.shake(0.08)


func _screen_extras() -> void:
	if _highway.visible and _attack.current_animation == &"combo":
		var at := _attack.current_animation_position
		var lead: float = LEAD[phase - 1]
		for j in 5:
			var g := _highway.get_node(NodePath("Glyph%d" % j)) as Sprite2D
			var hit := 1.9 + 0.7 * j
			var u := (at - (hit - lead)) / lead
			g.visible = j < _combo.size() and u >= 0.0 and u < 1.0
			if g.visible:
				g.frame = _combo[j]
				g.position.x = roundf(lerpf(16.0, 0.0, u))
	if _mini.visible and is_instance_valid(_player):
		_dot.position = _glass_px(_player.global_position)
	if _form >= 2:
		_junk.visible = not (dead or _highway.visible or _mini.visible or _demo)


func _glass_px(p: Vector2) -> Vector2:
	return Vector2(floorf(p.x / 320.0 * 28.0) - 14.0, floorf(p.y / 10.0) - 9.0)


func _physics_process(_delta: float) -> void:
	var live: Array[Bullet] = []
	for o in _orbs.duplicate():
		if not is_instance_valid(o) or o.is_queued_for_deletion() or o.reflected:
			continue
		if o.bounces <= 0:
			_split_orb(o)
		else:
			live.append(o)
	_orbs = live


func face(mood: String) -> void:
	super(mood)
	_mood = StringName(mood)
	if _demo and MINI.has(_mood):
		_face_mini.frame = MINI[_mood]
	if _demo or _mini.visible:
		return
	var f: StringName = MOOD_FEED.get(_mood, &"")
	if f != &"":
		feed(f)
	elif _feed in MOOD_FEED.values():
		feed("none")


func feed(art: String) -> void:
	_feed = StringName(art)
	if _screen_anim.has_animation(_feed):
		_screen_anim.play(_feed)
		_screen_anim.advance(0.0)
	_face_ci.visible = not (_feed in FULL_FEEDS) and not _demo and not _mini.visible


func _on_player_hurt() -> void:
	if dead:
		return
	_react(&"game_over", 0.9)
	for w: Node in _walls.values():
		if not (is_instance_valid(w) and w.collision_layer != 0):
			continue
		var r: Rect2 = w.rect.merge(w.goal)
		if r.grow(6.0).has_point(_player.global_position):
			var me := _player.global_position
			_player.push(_shove_spot(r, w.normal()) - me)


func brows(side: String) -> void:
	var clip := StringName(side)
	if side == "idle":
		clip = &"red" if phase >= 3 else &"twinkle"
	if _chase.has_animation(clip):
		_chase.play(clip)
		_chase.advance(0.0)


func _brows_at(x: float) -> void:
	brows("left" if x < _body.global_position.x else "right")


func glove(side: String, frame: String) -> void:
	(_gloves[side] as Sprite2D).frame = GLOVE[frame]
	_glove_back[side][0] = -1


func _glove_for(side: String, frame: String, hold: float, back := "open") -> void:
	glove(side, frame)
	_glove_back[side] = [GLOVE[back], hold]


func tap(button: String) -> void:
	_buttons[button] = 0.2
	_glove_for("R", "press", 0.12)
	if live_attack >= 0:
		sfx("Bonk")


func stick_show(dir: String) -> void:
	_show = {"left": Vector2i.LEFT, "right": Vector2i.RIGHT, "up": Vector2i.UP, "down": Vector2i.DOWN}.get(dir,
		Vector2i.ZERO)


func demo(kind: String) -> void:
	_demo = true
	_face_ci.hide()
	_face_mini.show()
	_face_mini.frame = MINI[&"focus"]
	feed("demo_" + kind)


func undemo() -> void:
	_demo = false
	_face_mini.hide()
	_highway.hide()
	feed("none")


func lean_in() -> void:
	sfx("Rise")
	_lean_to(0.08 * _side_of_player(), 0.0)
	get_tree().create_timer(0.35 / tempo(), false).timeout.connect(func() -> void: _lean_to(0.0, 0.0))


func _lean_to(rot: float, _time: float) -> void:
	_lean = rot


func _side_of_player() -> float:
	if not is_instance_valid(_player):
		return 1.0
	var dx := _player.global_position.x - _body.global_position.x
	return -1.0 if dx < 10.0 and dx > -10.0 else signf(dx)


func reset_rig() -> void:
	_show = Vector2i.ZERO
	_jaw_want = 0.0
	_left_free = false
	_demo = false
	_face_mini.hide()
	_highway.hide()
	_mini.hide()
	_face_ci.show()
	_lean_to(0.0, 0.1)
	glove("R", "open")
	if _face:
		_face.watch(null)


func stamp() -> void:
	sfx("Thud")
	Juice.shake(0.06)
	var feet := _body.global_position + Vector2(0, 34)
	_puff_at(feet + Vector2(-18, 0), Color("8b9bb4"), PI, 0.05, get_tree().get_first_node_in_group(&"trails_layer"))
	_puff_at(feet + Vector2(16, 0), Color("8b9bb4"), 0.0, 0.05, get_tree().get_first_node_in_group(&"trails_layer"))


func recoil() -> void:
	var from := _player.global_position if is_instance_valid(_player) else _body.global_position + Vector2.DOWN
	shove(from.direction_to(_body.global_position) * 6.0, 0.12)


func clear_floor() -> void:
	_left_free = false
	if _face:
		_face.watch(null)
	if not dead:
		shove_home(0.2)
		_move.play()


func form(f: int) -> void:
	_form = f
	_apply_form()
	var m: Vector2 = MOTION[f]
	var k: PackedFloat32Array = _rig._k
	var old: float = _rig.hz
	for i in k.size():
		k[i] *= m.x / old
	_rig._k = k
	_rig.hz = m.x
	_rig.damping = m.y


func _apply_form() -> void:
	for b: Bone2D in [_cab, _marquee, _screen, _panel]:
		(b.get_node(^"Art") as Sprite2D).frame = _form
	_crack.visible = _form >= 1
	_crack.frame = 0
	_junk.visible = _form >= 2


func tilt_flash() -> void:
	_tilt_anim.play(&"flash")


func tilt_on() -> void:
	_tilt_anim.play(&"flicker")


func sticker_on() -> void:
	_sticker.show()
	_sticker_anim.play(&"flap")
	sfx("Bonk")


func drip_on() -> void:
	%Drip.emitting = true


func junk_creep() -> void:
	_junk.show()
	_junk_anim.play(&"glitch")


func sparks_on() -> void:
	%Sparks.emitting = true


func smoke_on() -> void:
	%Smoke.emitting = true


func _on_phase(p: int) -> void:
	if p >= 3:
		_tilt_anim.play(&"off")


func intro_begin() -> void:
	_face_ci.hide()
	feed("off")
	brows("off")


func power_dot() -> void:
	_mini.show()
	feed("none")
	_face_ci.hide()
	_mini.get_node(^"Room").hide()
	_squeeze.hide()
	_square.hide()
	_dot.hide()
	_line.position = Vector2.ZERO
	_line.show()
	var tw := create_tween()
	for i in 7:
		tw.tween_callback(func() -> void: _line.frame = i)
		tw.tween_interval(0.12)
	tw.tween_interval(0.3)
	tw.tween_callback(_line.hide)


func _dir_index(d: Vector2i) -> int:
	match d:
		Vector2i.UP:
			return 1
		Vector2i.DOWN:
			return 2
		Vector2i.LEFT:
			return 3
		Vector2i.RIGHT:
			return 4
	return 0


func _snap4(v: Vector2) -> Vector2i:
	if absf(v.x) >= absf(v.y):
		return Vector2i.RIGHT if v.x >= 0.0 else Vector2i.LEFT
	return Vector2i.DOWN if v.y >= 0.0 else Vector2i.UP


func tilt(k: int) -> void:
	var pick := Vector2i.ZERO
	match _attack.current_animation:
		&"pixel_pal":
			if k > _n:
				return
			pick = _pal_pick(k)
		&"block_drop":
			if k >= _n:
				return
			pick = _drop_pick(k)
		&"pixel_pilot":
			if k > _n + 1:
				return
			pick = Vector2i.UP if k == _n + 1 else _pilot_pick(k)
		_:
			return
	_want = pick
	_show = _want
	_draw_tell()
	sfx("Click")
	for s in _sprites:
		if is_instance_valid(s):
			s.glance(_show)


func _draw_tell() -> void:
	_rig.tick()


func _take_click() -> Vector2i:
	_dip = 0.08
	sfx("Click")
	_jolt(Vector2(0, 1), 0.167)
	return _want


func click(k: int) -> void:
	match _attack.current_animation:
		&"pixel_pal":
			_pal_click(k)
		&"block_drop":
			_drop_click(k)
		&"pixel_pilot":
			_pilot_click(k)


func _live_sprites() -> void:
	_sprites = _sprites.filter(func(s: PixelSprite) -> bool:
		return is_instance_valid(s) and not s.gone and not s.is_queued_for_deletion())


func _stick_reset() -> void:
	_show = Vector2i.ZERO
	_want = Vector2i.ZERO


func counter(id: int, at: Vector2) -> void:
	if _attack.current_animation == &"power_off":
		return
	super(id, at)


func pal_begin() -> void:
	_move.pause()
	_n = 2 + _extra()
	_sprites.clear()
	_crumbs.clear()
	_last_sign = {0: 1, 1: 1}
	_stick_reset()
	_brows_at(_player.global_position.x)


func _dive_spot() -> Vector2:
	return _body.global_position + Vector2(0, 34 + 44)


func _pal_pick(k: int) -> Vector2i:
	var me := _player.global_position
	if k == 0:
		var spot := _dive_spot()
		var gap := me - spot
		var step_dir := Vector2i(int(signf(gap.x)) if gap.x != 0.0 else 1, 0) if absf(gap.x) >= absf(gap.y) \
			else Vector2i(0, int(signf(gap.y)) if gap.y != 0.0 else 1)
		if step_dir == Vector2i.UP:
			step_dir = Vector2i.LEFT if gap.x < 0.0 else Vector2i.RIGHT
		return step_dir
	if k >= _n:
		return Vector2i.ZERO
	_live_sprites()
	if _sprites.is_empty():
		return Vector2i.ZERO
	var r := _sprites[0]
	var c := r.predict(0.7)
	var cur := r.dir if r.dir != Vector2i.ZERO else Vector2i.DOWN
	var axis := 0 if cur.y != 0 else 1
	var off := (me - c)[axis]
	var sgn: int = _last_sign[axis]
	if absf(off) >= 6.0:
		sgn = 1 if off > 0.0 else -1
	var d := Vector2i(sgn, 0) if axis == 0 else Vector2i(0, sgn)
	var speed := r.speed * 0.8
	if _hits_body(c, c + Vector2(d) * speed, 10.0):
		d = -d
		sgn = -sgn
	_last_sign[axis] = sgn
	return d


func _hits_body(a: Vector2, b: Vector2, grow: float) -> bool:
	var box := _body_rect().merge(_feet_rect()).grow(grow)
	for i in 9:
		if box.has_point(a.lerp(b, i / 8.0)):
			return true
	return false


func _body_rect() -> Rect2:
	var s := (_body_hit.shape as RectangleShape2D).size
	return Rect2(_body_hit.global_position - s * 0.5, s)


func _feet_rect() -> Rect2:
	var s := (_feet.shape as RectangleShape2D).size
	return Rect2(_feet.global_position - s * 0.5, s)


func pal_launch() -> void:
	var spot := _dive_spot()
	var d := _want if _want != Vector2i.ZERO else Vector2i.DOWN
	var offs: Array[float] = [24.0 * d.x]
	if phase == 2:
		offs = [-24.0, 24.0]
	for i in offs.size():
		var r: PixelSprite = RUNNER.instantiate()
		r.boss = self
		r.attack_id = live_attack
		r.speed = 72.0
		r.tag = i
		var dd := d
		if i == 1:
			dd = Vector2i(-d.x, d.y)
		r.dir = dd
		_kit.add_child(r)
		var to := (spot + Vector2(offs[i], 0)).clamp(
			FLOOR.position + Vector2(14, 14), FLOOR.end - Vector2(14, 14))
		r.arc(_screen.global_position, to, 0.4, 22.0, dd)
		_sprites.append(r)
	_muzzle(&"pixel", _screen, PI / 2.0)
	sfx("Whoosh")
	Juice.shake(0.12)
	Juice.kick(Vector2.DOWN, 1.0)


func _pal_click(k: int) -> void:
	if k > _n + 1:
		return
	_live_sprites()
	if _sprites.is_empty() and k <= _n:
		_pop_crumbs(true)
		_tail(8.41)
		return
	if k < _n:
		var d := _take_click()
		if d == Vector2i.ZERO:
			d = _sprites[0].dir
		var top := 72.0 + (4.0 * k if phase >= 3 else 0.0)
		var gap := (_player.global_position - _sprites[0].global_position).dot(Vector2(d))
		var pace := clampf(gap / LEG, top * 0.5, top)
		for s in _sprites:
			var dd := d if s.tag == 0 else Vector2i(-d.x, d.y)
			s.speed = pace
			s.turn(dd)
		var dropper := _sprites[0]
		if _sprites.size() > 1 and k % 2 == 0:
			dropper = _sprites[1]
		_pop_crumbs(false)
		var crumb := _shoot(&"crumb", 0.0, 0.0, dropper.global_position)
		crumb.velocity = Vector2.ZERO
		_crumbs.append(crumb)
		sfx("Pop")
	elif k == _n:
		_take_click()
		for s in _sprites:
			s.stop_swell()
		_pop_crumbs(false)
	else:
		_take_click()
		for s in _sprites:
			_plus(s.global_position, s.attack_id)
			sfx("Pop")
			s.gone = true
			s.queue_free()
		_sprites.clear()
		_tail(8.41)


func _pop_crumbs(harmless: bool) -> void:
	for c in _crumbs:
		if is_instance_valid(c) and not c.is_queued_for_deletion() and not c.reflected:
			if not harmless:
				_plus(c.global_position, c.attack_id)
				sfx("Pop")
			c.pop()
	_crumbs.clear()


func _plus(at: Vector2, id: int) -> void:
	_burst_bits(at, id, 0.0)


func _tail(t: float) -> void:
	if _attack.current_animation_position < t:
		_attack.seek(t, true)


func burp_begin() -> void:
	_move.pause()
	_left_free = true
	sfx("Clank")


func burp_side() -> void:
	_side = _side_of_player()
	brows("left" if _side < 0.0 else "right")
	_lean_to(0.06 * _side, 0.3)


func hiccup(i: int) -> void:
	sfx("Gas")
	if i == 1:
		_lean_to(0.1 * _side, 0.15)
		var room := FLOOR.grow(-16.0)
		var t := _player.global_position.clamp(room.position, room.end)
		var keep := _body_rect().grow(24.0)
		if keep.has_point(t):
			t.y = keep.end.y
		_spot = t
		_aim_mark.global_position = t
		_face.watch(_aim_mark)
		_glow_at(_flap, GLOW_PIXEL, 0.7)


func burp() -> void:
	glow_off()
	sfx("Gas")
	sfx("Ding")
	_tokens = _extra()
	_puff_at(_flap.global_position, Color("feae34"), PI / 2.0, 0.05)
	Juice.shake(0.2)
	Juice.kick(Vector2.DOWN, 1.5)


func burp_token(i: int) -> void:
	if i > _tokens:
		return
	var from := _flap.global_position
	var crust := i == _tokens
	var a := 55.0
	var to := _spot
	var c := 0.0
	if not crust:
		var base := _spot.direction_to(_body.global_position).angle()
		to = _spot + Vector2.from_angle(base + TAU * i / _tokens) * 10.0
		c = [1.5, 1.7, 1.9][phase - 1] * _side * (1.0 if i % 2 == 0 else -1.0)
	var sol := _token_path(from, to, c, a)
	var scene: PackedScene = projectiles[&"crust" if crust else &"token"]
	var b: Bullet = scene.instantiate()
	b.kind = &"crust" if crust else &"token"
	b.attack_id = live_attack
	b.position = from
	b.velocity = sol[0]
	b.curve = sol[1]
	b.accel = -a
	_bullets.add_child(b)


func _token_path(from: Vector2, to: Vector2, c: float, a: float) -> Array:
	var dist := from.distance_to(to)
	for attempt in 5:
		if attempt == 4:
			c = 0.0
		var far := _roll(165.0, c, a)
		if far[0].length() < dist and c != 0.0:
			c *= 0.5
			continue
		var lo := 50.0
		var hi := 165.0
		for j in 24:
			var mid := (lo + hi) * 0.5
			if _roll(mid, c, a)[0].length() < dist:
				lo = mid
			else:
				hi = mid
		var end: Array = _roll(hi, c, a)
		var rot := (to - from).angle() - (end[0] as Vector2).angle()
		var ok := true
		for p: Vector2 in end[1]:
			if not FLOOR.grow(-4.0).has_point(from + p.rotated(rot)):
				ok = false
				break
		if ok or c == 0.0:
			return [Vector2.from_angle(rot) * hi, c]
		c = -c if attempt == 0 else 0.0
	return [from.direction_to(to) * 80.0, 0.0]


func _roll(v: float, c: float, a: float) -> Array:
	var vel := Vector2(v, 0)
	var p := Vector2.ZERO
	var pts: Array[Vector2] = []
	var dt := 1.0 / 60.0
	for i in 600:
		vel = vel.rotated(c * dt)
		vel = vel.normalized() * clampf(vel.length() - a * dt, 4.0, Bullet.MAX_SPEED)
		p += vel * dt
		if i % 6 == 0:
			pts.append(p)
		if vel.length() < 12.0:
			break
	return [p, pts]


func burp_done() -> void:
	_lean_to(0.0, 0.3)
	_face.watch(null)


func combo_begin() -> void:
	_move.pause()
	_left_free = true
	_n = _extra() - 1
	_orbs.clear()
	_combo = _combo_string(_n)
	_demo = true
	_face_ci.hide()
	_face_mini.show()
	_face_mini.frame = MINI[&"focus"]
	_highway.show()
	_lane.frame = 0


func _combo_string(n: int) -> Array[int]:
	for attempt in 40:
		var s: Array[int] = []
		for j in n:
			s.append(rng.randi_range(0, 2))
		if s[0] == SPECIAL or not (JAB in s and SWEEP in s) or (phase == 1 and s.count(SPECIAL) > 1):
			continue
		var twice := false
		for j in n - 1:
			twice = twice or (s[j] == SPECIAL and s[j + 1] == SPECIAL)
		if not twice:
			return s
	var out: Array[int] = []
	for j in n:
		out.append(JAB if j % 2 == 0 else SWEEP)
	return out


func combo_pre(j: int) -> void:
	if j >= _combo.size():
		return
	match _combo[j]:
		SWEEP:
			_jaw_want = 1.0
			_show = Vector2i.DOWN
			_stomp_from(1)
		SPECIAL:
			_show = Vector2i.DOWN
			var id := live_attack
			get_tree().create_timer(0.15 / tempo(), false).timeout.connect(func() -> void:
				if live_attack == id:
					_show = Vector2i.RIGHT)
			_jolt(Vector2(0, -1), 0.3)
			_glow_at(_screen, GLOW_ORB, 0.3)
		_:
			_glove_for("R", "lift", 0.3)
			_jolt(Vector2(0, -1), 0.3)
			_glow_at(_screen, GLOW_PIXEL, 0.3)


func combo_hit(j: int) -> void:
	if j >= _combo.size():
		return
	sfx("Ding")
	_lane.frame = 1
	get_tree().create_timer(0.1, false).timeout.connect(func() -> void: _lane.frame = 0)
	var from := _screen.global_position
	match _combo[j]:
		JAB:
			_show = Vector2i.DOWN
			_buttons["A"] = 0.2
			_glove_for("R", "press", 0.15)
			sfx("Bonk")
			_shoot(&"pixel", _aim(from), 80.0, from)
			_muzzle(&"pixel", _screen)
			_jolt(Vector2(0, 2), 0.12)
			Juice.kick(_aim_dir(from), 1.0)
		SWEEP:
			_buttons["B"] = 0.2
			_glove_for("R", "press", 0.15)
			sfx("Whoosh")
			var c := _center() + Vector2(0, 44)
			for i in 9:
				_shoot(&"sweep", PI / 2.0, 40.0, c + Vector2((i - 4) * 12.0, 0))
			var trails := get_tree().get_first_node_in_group(&"trails_layer")
			for x: float in [-48.0, 0.0, 48.0]:
				_puff_at(c + Vector2(x, 0), Color("ead4aa"), PI / 2.0, 0.05, trails)
			_stomp_from(2)
			_land()
			Juice.shake(0.15)
		SPECIAL:
			_buttons["A"] = 0.2
			_buttons["B"] = 0.2
			glove("R", "fist")
			sfx("Zap")
			_orbs.append(_shoot(&"orb", _aim(from), 40.0, from, {bounces = 1}))
			_muzzle(&"orb", _screen)
			_jolt(Vector2(0, 2), 0.2)
			Juice.shake(0.2)
			Juice.kick(_aim_dir(from), 2.0)


func combo_more(j: int, m: int) -> void:
	if j >= _combo.size() or _combo[j] != JAB:
		return
	var from := _screen.global_position
	_shoot(&"pixel", _aim(from), 80.0, from)
	if m == 2:
		_show = Vector2i.ZERO


func combo_end(j: int) -> void:
	_stomp_from(0)
	if j >= _combo.size():
		return
	_jaw_want = 0.0
	_show = Vector2i.ZERO
	if j == _combo.size() - 1 and _combo.size() < 5:
		_tail(4.9)


func _aim(from: Vector2) -> float:
	return from.direction_to(_player.global_position).angle()


func _aim_dir(from: Vector2) -> Vector2:
	return from.direction_to(_player.global_position)


func _split_orb(o: Bullet) -> void:
	var at := o.global_position
	var n := Vector2.ZERO
	var r := FLOOR
	var gaps := [at.x - r.position.x, r.end.x - at.x, at.y - r.position.y, r.end.y - at.y]
	var best := 0
	for i in 4:
		if gaps[i] < gaps[best]:
			best = i
	n = [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP][best]
	var id := o.attack_id
	o.pop()
	sfx("Zap")
	_puff_at(at.clamp(r.position, r.end), DUST, n.angle(), 0.0, _trails())
	Juice.shake(0.2)
	Juice.kick(-n, 1.0)
	for deg in [-55.0, -20.0, 20.0, 55.0]:
		var b := _shoot(&"orb_bit", n.angle() + deg_to_rad(deg), 50.0, at.clamp(r.position + Vector2(3, 3),
			r.end - Vector2(3, 3)))
		b.attack_id = id


func blocks_begin() -> void:
	_move.pause()
	_n = _extra() - 2
	_bag = [0, 1, 2, 3]
	for i in range(3, 0, -1):
		var j := rng.randi_range(0, i)
		var t: int = _bag[i]
		_bag[i] = _bag[j]
		_bag[j] = t
	_stick_reset()
	_sprites.clear()
	brows("out")


func piece_pop(p: int) -> void:
	if p >= _n:
		return
	_piece_no = p
	var shape: Array = SHAPES[_bag[p]]
	var cells: Array[Vector2] = []
	for c: Vector2 in shape[0]:
		cells.append(c)
	var d := (_player.global_position / 10.0).floor() * 10.0 + Vector2(5, 5)
	d = _clamp_piece(d, cells)
	var pc: PixelSprite = PIECE.instantiate()
	pc.boss = self
	pc.attack_id = live_attack
	pc.cells = cells
	pc.piece_frame = shape[1]
	pc.color = shape[2]
	pc.tag = p
	_kit.add_child(pc)
	var from := (_marquee.get_node(^"Tilt") as Node2D).global_position
	pc.arc(from, d, 0.55, 10.0, Vector2i.ZERO)
	_piece = pc
	_sprites = [pc]
	_puff_at(from, Color("f77622"), -PI / 2.0, 0.05)
	sfx("Pop")
	_jolt(Vector2(0, -2), 0.1)


func _clamp_piece(d: Vector2, cells: Array[Vector2]) -> Vector2:
	for it in 8:
		var lo := Vector2(INF, INF)
		var hi := -lo
		for c in cells:
			lo = lo.min(d + c * 10.0)
			hi = hi.max(d + c * 10.0)
		var room := FLOOR.grow(-19.0)
		d += Vector2(maxf(room.position.x - lo.x, 0.0) - maxf(hi.x - room.end.x, 0.0),
			maxf(room.position.y - lo.y, 0.0) - maxf(hi.y - room.end.y, 0.0))
		var moved := false
		var keep := _body_rect().merge(_feet_rect()).grow(11.0)
		for c in cells:
			if keep.has_point(d + c * 10.0):
				d.y += 10.0
				moved = true
				break
		if not moved:
			for b in _blocks():
				for c in cells:
					var gap: Vector2 = (d + c * 10.0) - b.global_position
					if absf(gap.x) < 24.0 and absf(gap.y) < 24.0:
						d += Vector2(_snap4(gap)) * 10.0
						moved = true
						break
				if moved:
					break
		if not moved:
			break
	return d


func _blocks() -> Array:
	return _kit.get_children().filter(func(n: Node) -> bool:
		return n is StaticBody2D and not n.get(&"crumbling") and not n.is_queued_for_deletion())


func _drop_pick(p: int) -> Vector2i:
	if not is_instance_valid(_piece) or _piece.tag != p:
		return Vector2i.ZERO
	var off := _player.global_position - _piece.rest_spot()
	if absf(off.x) < 6.0 and absf(off.y) < 6.0:
		return Vector2i.ZERO
	return _snap4(off)


func clack(p: int) -> void:
	sfx("Whirr")
	_burst_blocks(p)
	if p >= _n:
		_tail(8.1)
		return
	if is_instance_valid(_piece) and _piece.tag == p and not _piece.gone:
		_piece.rotate_cw()


func _burst_blocks(before: int) -> void:
	var c := _center()
	var any := false
	for b in _blocks():
		if b.piece_id >= before:
			continue
		any = true
		var at: Vector2 = b.global_position
		var col: Color = b.color
		var id: int = b.attack_id
		_drop_block(b)
		for s in [-14.0, 14.0]:
			var bit := _shoot(&"block_bit", c.direction_to(at).angle() + deg_to_rad(s), 48.0, at)
			bit.attack_id = id
			bit.modulate = col
	if any:
		sfx("Crack")
		Juice.shake(0.15)


func _drop_block(b: Node) -> void:
	b.set(&"crumbling", true)
	b.get_node(^"Toot").remove_from_group(&"toot_target")
	b.queue_free()


func _drop_click(p: int) -> void:
	if p >= _n or not is_instance_valid(_piece) or _piece.tag != p or _piece.gone:
		return
	var d := _take_click()
	if d == Vector2i.ZERO:
		return
	var to := _piece.global_position + Vector2(d) * 10.0
	if _clamp_piece(to, _piece.cells) != to:
		return
	_piece.slide(d, 0.1 / tempo())


func slam(p: int) -> void:
	if p >= _n or not is_instance_valid(_piece) or _piece.tag != p or _piece.gone:
		return
	_piece.slam(0.08)


func piece_landed(pc: PixelSprite) -> void:
	_sprites.erase(pc)
	if _piece == pc:
		_piece = null
	var feet := _feet_rect()
	var stub := false
	for c in pc.cell_points():
		stub = stub or feet.grow(-0.5).intersects(Rect2(c - Vector2(5, 5), Vector2(10, 10)))
	var shift := Vector2.ZERO
	if stub:
		while _cells_hit(pc, shift, feet):
			shift.y += 10.0
	var me := _player.global_position
	var hurt := false
	var piece := Rect2()
	for c in pc.cell_points():
		var at := c + shift
		var b: StaticBody2D = BLOCK.instantiate()
		b.boss = self
		b.piece_id = pc.tag
		b.attack_id = pc.attack_id
		b.color = pc.color
		b.position = at
		(b.get_node(^"Art") as Sprite2D).frame = pc.piece_frame
		_kit.add_child(b)
		_puff_at(at + Vector2(0, 4), Color("8b9bb4"), PI / 2.0, 0.05, get_tree().get_first_node_in_group(&"trails_layer"))
		var r := Rect2(at - Vector2(5, 5), Vector2(10, 10)).grow(3.0)
		piece = r if piece.size == Vector2.ZERO else piece.merge(r)
		hurt = hurt or r.has_point(me)
	if hurt:
		_player.global_position = _shove_spot(piece, me - piece.get_center())
	pc.gone = true
	pc.queue_free()
	sfx("Thud")
	Juice.shake(0.2)
	Juice.kick(Vector2.DOWN, 2.0)
	arena_react(&"thud")
	if hurt and not _player.call(&"_is_safe"):
		_player.set(&"_hit_from", pc.global_position)
		_player.call(&"hit")


func _cells_hit(pc: PixelSprite, shift: Vector2, r: Rect2) -> bool:
	for c in pc.cell_points():
		if r.grow(-0.5).intersects(Rect2(c + shift - Vector2(5, 5), Vector2(10, 10))):
			return true
	return false


func _shove_spot(r: Rect2, way: Vector2) -> Vector2:
	var out := _player.global_position
	if absf(way.x) >= absf(way.y):
		out.x = r.end.x + 6.0 if way.x >= 0.0 else r.position.x - 6.0
	else:
		out.y = r.end.y + 6.0 if way.y >= 0.0 else r.position.y - 6.0
	return out.clamp(FLOOR.position + Vector2(4, 4), FLOOR.end - Vector2(4, 4))


func shatter(piece_id: int, dir: Vector2, charge: float) -> int:
	var cells := _blocks().filter(func(b: Node) -> bool: return b.get(&"piece_id") == piece_id)
	if cells.is_empty():
		return 0
	sfx("Crack")
	var bits: Array[Bullet] = []
	for b in cells:
		var at: Vector2 = b.global_position
		var col: Color = b.color
		var id: int = b.attack_id
		_drop_block(b)
		for s in [-0.3, 0.3]:
			var bit := _shoot(&"block_bit", dir.angle() + s, 48.0, at)
			bit.attack_id = id
			bit.modulate = col
			bits.append(bit)
	for bit in bits:
		bit.reflect(dir, false, charge)
	Juice.shake(0.15)
	return 1


func pilot_begin() -> void:
	_move.pause()
	_n = _extra() + 1
	_bombs.clear()
	_stick_reset()
	_sprites.clear()
	_brows_at(_player.global_position.x)
	glove("R", "open")
	sfx("Whirr")


func rock_back() -> void:
	_glow_at(_screen, GLOW_JET, 0.2)
	_show = Vector2i.UP


func launch() -> void:
	var from := _screen.global_position
	var d := _want if _want != Vector2i.ZERO else _launch_dir()
	_show = Vector2i.ZERO
	var j: PixelSprite = JET.instantiate()
	j.boss = self
	j.attack_id = live_attack
	j.speed = 80.0
	j.dir = d
	j.position = from
	_kit.add_child(j)
	j.docked.connect(pilot_end)
	_sprites = [j]
	_muzzle(&"pixel", _screen, Vector2(d).angle())
	sfx("Boom")
	Juice.shake(0.2)
	Juice.kick(Vector2(d), 1.5)


func _launch_dir() -> Vector2i:
	var to := _player.global_position - _screen.global_position
	var d := Vector2i.DOWN
	var best := INF
	for c: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
		var a := absf(Vector2(c).angle_to(to))
		if a < best:
			best = a
			d = c
	return d


func _pilot_pick(k: int) -> Vector2i:
	if k == 0:
		return _launch_dir()
	_live_sprites()
	if _sprites.is_empty():
		return Vector2i.ZERO
	var j := _sprites[0]
	var p := j.predict_jet(0.7)
	var cur := _snap4(j.heading())
	var me := _player.global_position
	var best := Vector2i.ZERO
	var score := INF
	for d in DIRS:
		if d == -cur:
			continue
		var end := p + Vector2(d) * j.speed * 0.8
		if not FLOOR.grow(-24.0).has_point(end) or _hits_body(p, end, 12.0):
			continue
		var t := clampf((me - p).dot(Vector2(d)), 0.0, 400.0)
		var gap := (p + Vector2(d) * t).distance_to(me)
		if gap < score:
			score = gap
			best = d
	if best == Vector2i.ZERO:
		var mid := FLOOR.get_center() - p
		var a := Vector2i(cur.y, cur.x)
		best = a if Vector2(a).dot(mid) >= 0.0 else -a
	return best


func lift(k: int) -> void:
	if k > _n:
		return
	glove("R", "lift")
	_buttons["A"] = 0.1


func _pilot_click(k: int) -> void:
	_live_sprites()
	for e in _bombs.duplicate():
		if e[1] < k:
			_bombs.erase(e)
			var b: Variant = e[0]
			if is_instance_valid(b) and not b.is_queued_for_deletion() and not b.reflected:
				_burst_bits(b.global_position, b.attack_id, PI / 4.0)
				sfx("Pop")
				b.pop()
	if k > _n + 1:
		return
	if _sprites.is_empty():
		_tail(8.21)
		return
	var c := _take_click()
	var j := _sprites[0]
	if k <= _n:
		j.turn(c)
		if phase >= 3 and k % 2 == 0 and k <= 6:
			var b := _shoot(&"bomb", 0.0, 0.0, j.global_position)
			b.velocity = Vector2.ZERO
			_bombs.append([b, k])
			sfx("Whoosh")
	else:
		_sprites.clear()
		j.go_home(_screen, 0.4 / tempo())


func press(k: int) -> void:
	if k > _n:
		return
	_buttons["A"] = 0.2
	_glove_for("R", "press", 0.15, "lift")
	_jolt(Vector2(0, 1), 0.08)
	_live_sprites()
	if _sprites.is_empty():
		return
	var j := _sprites[0]
	var h := j.heading()
	sfx("Zap")
	_puff_on(j, GLOW_JET, h.angle())
	for s in [-3.0, 3.0]:
		var b := _shoot(&"bolt", h.angle(), 95.0, j.nose() + h.orthogonal() * s)
		b.attack_id = j.attack_id


func pilot_end() -> void:
	if _attack.current_animation == &"pixel_pilot":
		undemo()
		face("smug")
		_tail(8.21)


func off_begin() -> void:
	_move.pause()
	_left_free = true
	_walls.clear()
	_mini.show()
	feed("none")
	_face_ci.hide()
	_line.position = Vector2.ZERO
	_squeeze.position = Vector2.ZERO
	_mini.get_node(^"Room").show()
	_dot.show()
	_box_last = Vector2i.ZERO
	stamp()


func crt_line() -> void:
	_y0 = clampf(_player.global_position.y, 44.0, 150.0)
	var row := floorf(_y0 / 10.0) - 9.0
	_squeeze.position.y = row
	_line.position.y = row
	sfx("Gas")
	sfx("Buzz")


func crt_pinch() -> void:
	_x0 = clampf(_player.global_position.x, 36.0, 284.0)
	var body := _body_rect()
	if _y0 + 18.0 > body.position.y and _y0 - 18.0 < body.end.y:
		var cx := _body.global_position.x
		var s := 1.0 if _x0 >= cx else -1.0
		if absf(_x0 - cx) < 48.0:
			_x0 = clampf(cx + s * 48.0, 36.0, 284.0)
			if absf(_x0 - cx) < 48.0:
				_x0 = cx - s * 48.0
	_line.position.x = floorf(_x0 / 320.0 * 28.0) - 14.0
	sfx("Gas")


func _wall(side: StringName, from: Rect2) -> Node:
	var w: Area2D = WALL.instantiate()
	w.side = side
	w.rect = from
	%Walls.add_child(w)
	_walls[side] = w
	return w


func walls_tb() -> void:
	var t := 1.5 / tempo()
	_wall(&"top", Rect2(12, 22, 296, 0)).slide(Rect2(12, 22, 296, _y0 - 18.0 - 22.0), t)
	_wall(&"bottom", Rect2(12, 172, 296, 0)).slide(Rect2(12, _y0 + 18.0, 296, 172.0 - _y0 - 18.0), t)
	sfx("Sizzle")
	_tremble = 1.5


func walls_lr() -> void:
	var t := 1.5 / tempo()
	_wall(&"left", Rect2(12, _y0 - 18.0, 0, 36)).slide(Rect2(12, _y0 - 18.0, _x0 - 22.0 - 12.0, 36), t)
	_wall(&"right", Rect2(308, _y0 - 18.0, 0, 36)).slide(Rect2(_x0 + 22.0, _y0 - 18.0, 308.0 - _x0 - 22.0, 36), t)
	sfx("Sizzle")


func shed(_k: int) -> void:
	for w: Node in _walls.values():
		if is_instance_valid(w) and w.sliding and (w.side == &"top" or w.side == &"bottom"):
			_fleck(w)


func _fleck(w: Node) -> void:
	var n: Vector2 = w.normal()
	var me := _player.global_position + Vector2(0, 1) if is_instance_valid(_player) else Vector2.INF
	for i in 6:
		var at: Vector2 = w.edge_point(rng) + n * 2.0
		var off := me - at
		if absf(off.dot(n)) >= 20.0 or absf(off.dot(n.orthogonal())) >= 8.0:
			_shoot(&"snow", n.angle(), 26.0, at).attack_id = -1
			return


func box_grab() -> void:
	_left_free = false
	_box = Rect2(_x0 - 22.0, _y0 - 18.0, 44, 36)
	_square.position = _glass_px(_box.get_center())
	_react(&"strain", 0.5)


func box_tilt(_j: int) -> void:
	var opts: Array[Vector2i] = []
	for d in DIRS:
		if d == -_box_last:
			continue
		var r := _box_moved(d)
		if FLOOR.grow(-8.0).encloses(r) and not r.intersects(_body_rect().grow(8.0)):
			opts.append(d)
	_box_step = rng_pick(opts) if not opts.is_empty() else Vector2i.ZERO
	_show = _box_step
	_draw_tell()
	_tremble = 0.1 if _box_step == Vector2i.ZERO else 0.0
	sfx("Click")


func _box_moved(d: Vector2i) -> Rect2:
	return Rect2(_box.position + Vector2(d.x * 24.0, d.y * 20.0), _box.size)


func box_click(_j: int) -> void:
	if _box_step == Vector2i.ZERO:
		return
	_dip = 0.08
	sfx("Click")
	_jolt(Vector2(_box_step) * 2.0, 0.17)
	_box = _box_moved(_box_step)
	_box_last = _box_step
	_square.position = _glass_px(_box.get_center())
	var t := 0.15 / tempo()
	var b := _box
	var rects := {&"top": Rect2(12, 22, 296, b.position.y - 22.0),
		&"bottom": Rect2(12, b.end.y, 296, 172.0 - b.end.y),
		&"left": Rect2(12, b.position.y, b.position.x - 12.0, b.size.y),
		&"right": Rect2(b.end.x, b.position.y, 308.0 - b.end.x, b.size.y)}
	for s: StringName in rects:
		var w: Node = _walls.get(s)
		if is_instance_valid(w):
			w.slide(rects[s], t)
	_show = Vector2i.ZERO
	Juice.shake(0.15)


func box_shed(_j: int) -> void:
	for w: Node in _walls.values():
		if is_instance_valid(w):
			_fleck(w)


func power_down() -> void:
	sfx("Sizzle")
	_dissolve_walls()


func _dissolve_walls() -> void:
	for w: Node in _walls.values():
		if is_instance_valid(w):
			w.dissolve(0.3 / maxf(tempo(), 1.0))
	_walls.clear()
	Juice.bank(&"Buzz").stop()
	Juice.bank(&"Sizzle").stop()


func reboot() -> void:
	_mini.hide()
	_face_ci.show()
	face("boot")
	feed("boot")
	sfx("Thud")


func ding() -> void:
	feed("none")
	_face_ci.show()
	face("rage")
	sfx("Ding")


func _on_interrupt() -> void:
	_stomp = 0
	for s in _kit.get_children():
		if s is PixelSprite:
			s.fizzle()
		elif s is StaticBody2D:
			s.crumble()
	_sprites.clear()
	_piece = null
	_pop_crumbs(true)
	for e in _bombs:
		if is_instance_valid(e[0]) and not e[0].reflected:
			e[0].pop()
	_bombs.clear()
	for o in _orbs.duplicate():
		if is_instance_valid(o) and not o.reflected:
			o.pop()
	_orbs.clear()
	_dissolve_walls()
	_stick_reset()
	_left_free = false
	_jaw_want = 0.0
	_highway.hide()
	_mini.hide()
	_demo = false
	_face_mini.hide()
	_face_ci.show()
	_lean_to(0.0, 0.1)
	if _face:
		_face.watch(null)


func _muzzle(kind := &"", at: Node2D = null, angle := NAN, skip := 0.0, wide := false) -> Node2D:
	if at == _screen:
		_bulge_flash()
		return null
	var m: Node2D = super(kind, at, angle, maxf(skip, 0.05) if PUFF_TINT.has(kind) else skip, wide)
	if PUFF_TINT.has(kind):
		(m.get_node(^"Puff") as CanvasItem).modulate = PUFF_TINT[kind]
		(m.get_node(^"Glow") as CanvasItem).modulate = PUFF_TINT[kind]
	return m


func _glow_at(src: Node2D, tint: Color, seconds: float) -> void:
	if src == _screen:
		_bulge_flash()
		return
	var m: Node2D = MUZZLE.instantiate()
	m.tint = tint
	m.hold(seconds / tempo())
	src.add_child(m)
	_glows.append(m)


func _bulge_flash() -> void:
	var b := _screen.get_node(^"Bulge") as Sprite2D
	var g := _screen.get_node(^"Glint") as Sprite2D
	b.show()
	b.frame = 1
	g.frame = 1
	var tw := create_tween()
	tw.tween_interval(2.0 * DRAW_STEP)
	tw.tween_callback(func() -> void:
		b.frame = 0
		g.frame = 0)
	tw.tween_interval(DRAW_STEP)
	tw.tween_callback(b.hide)


func _burst(at: Vector2, behind := false) -> void:
	var c := get_node(NodePath("Chips%d" % _chip_i)) as CPUParticles2D
	_chip_i = (_chip_i + 1) % 6
	c.global_position = at.round()
	c.z_index = -1 if behind else 2
	c.restart()


func _puff_on(src: Node2D, tint: Color, angle: float) -> void:
	var m: Node2D = MUZZLE.instantiate()
	m.theme = &"dust"
	m.tint = tint
	src.add_child(m)
	m.global_rotation = angle


func _burst_bits(at: Vector2, id: int, a0: float) -> void:
	for i in 4:
		var b := _shoot(&"pixel", a0 + i * PI / 2.0, 46.0, at)
		b.attack_id = id
	_puff_at(at, DUST, -PI / 2.0, 0.0, _trails())
	Juice.shake(0.06)


func _trails() -> Node:
	return get_tree().get_first_node_in_group(&"trails_layer")


func _puff_at(at: Vector2, tint: Color, angle := -PI / 2.0, skip := 0.0, parent: Node = null) -> void:
	var m: Node2D = MUZZLE.instantiate()
	m.theme = &"dust"
	m.tint = tint
	(parent if parent else _fx).add_child(m)
	if parent and parent.is_in_group(&"trails_layer"):
		m.z_index = -1
	m.global_position = at.round()
	m.global_rotation = angle
	if skip > 0.0:
		(m.get_node(^"Anim") as AnimationPlayer).advance(skip)
