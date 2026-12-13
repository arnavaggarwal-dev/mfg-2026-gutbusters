class_name Strand
extends Node2D

const MUZZLE := preload("res://scenes/fx/muzzle.tscn")
const HOLD := 12
const SAG := 2.0
const CLEAR := 4.5
const HOME_CLEAR := 24.0
const FEET := Vector2(0, 4)
const WAVE := 500.0
const STICK_TINT := Color(0.85, 1.0, 0.9)
const ARC := 10.0
const ROOM := Rect2(14, 24, 292, 146)
const LOOKS := [
	[Color("265c42"), Color("3e8948"), Color("63c74d"), 3.0],
	[Color("193c3e"), Color("265c42"), Color("3e8948"), 3.0],
	[Color("181425"), Color("5a6988"), Color("8b9bb4"), 2.5],
]

@export var blob_textures: Array[Texture2D] = []
@export var flight := 0.0
@export var droop := 0.0
@export var ring := 0.0

var home_clear := HOME_CLEAR
var boss: Node
var attack_id := -1
var held_by := -1
var a := Vector2.ZERO
var b := Vector2.ZERO
var k := Vector2.ZERO
var solid := false
var anchored := false
var shiver := false
var on_floor := false

var _k_base := Vector2.ZERO
var _form := 1
var _src: Array = [Vector2.ZERO, Vector2.ZERO]
var _side_point := Vector2.INF
var _stuck: Array[Dictionary] = []
var _queue: Array[Dictionary] = []
var _clock := 0.0
var _pouch := 0.0
var _bow := {}
var _wave := {}
var _last_runs: Array = []
var _slacking := false
var _stick_sfx := 0.0
var _relax_tween: Tween
var _width := 1.0
var _contract := {}
var _player: Player
var _ring_at := 0.5
var _ring_n := Vector2.ZERO

@onready var _line: Line2D = $Line
@onready var _edge: Line2D = $Edge
@onready var _shine: Line2D = $Shine
@onready var _specks: Line2D = $Specks
@onready var _blobs: Array[Sprite2D] = [$BlobA, $BlobB]
@onready var _shadows: Array[Sprite2D] = [$ShadowA, $ShadowB]
@onready var _wall_segs: Array[CollisionShape2D] = [$Wall/SegA, $Wall/SegB]
@onready var _catch_segs: Array[CollisionShape2D] = [$Catch/SegA, $Catch/SegB]
@onready var _grip: Node2D = $Grip
@onready var _anim: AnimationPlayer = $Anim
@onready var _ring_anim: AnimationPlayer = $RingAnim


func setup(by: Node, from_a: Vector2, from_b: Vector2, src_a: Variant, src_b: Variant, floor_blobs: bool,
		side_point: Vector2, form: int, attack: int) -> void:
	boss = by
	a = from_a
	b = from_b
	_k_base = (a + b) * 0.5
	k = _k_base
	_src = [src_a, src_b]
	on_floor = floor_blobs
	_side_point = side_point
	_form = clampi(form, 1, 3)
	attack_id = attack


func _ready() -> void:
	_player = get_tree().get_first_node_in_group(&"player")
	set_form(_form)
	for s in _wall_segs + _catch_segs:
		s.disabled = true
	_place()


func fling(t := 0.25) -> void:
	add_to_group(&"chewy_hazard")
	for s in _shadows:
		s.show()
	_anim.speed_scale = 0.25 / t * (boss.tempo() if boss else 1.0)
	_anim.play(&"fling")


func _anchored() -> void:
	if _slacking:
		return
	remove_from_group(&"chewy_hazard")
	flight = 1.0
	anchored = true
	solid = true
	add_to_group(&"strand")
	_grip.add_to_group(&"toot_target")
	for i in 2:
		var bl := _blobs[i]
		var at := a if i == 0 else b
		_shadows[i].hide()
		bl.global_position = at
		bl.z_index = 0
		if on_floor:
			bl.frame = 3
			bl.rotation = 0.0
		else:
			bl.frame = 2
			_wall_turn(bl, at)
		_puff(at, &"wet", LOOKS[_form - 1][1])
	_anim.speed_scale = 1.0
	_anim.play(&"snap")
	Juice.sfx(&"Crack")
	_place()
	for s in _wall_segs + _catch_segs:
		s.set_deferred(&"disabled", false)
	if _player and not _player.is_airborne():
		var feet := _player.global_position + FEET
		for r in 2:
			var q := _closest(feet, r)
			if q.distance_to(feet) < CLEAR:
				var n := _normal(r)
				var want := _side_point if _side_point != Vector2.INF else feet
				if n.dot(want - q) < 0.0:
					n = -n
				_push(q + n * (CLEAR + 1.0) - feet)
	_last_runs = _runs()


func _wall_turn(bl: Sprite2D, at: Vector2) -> void:
	var d := [at.x - ROOM.position.x, ROOM.end.x - at.x, at.y - ROOM.position.y, ROOM.end.y - at.y]
	var side: int = d.find(d.min())
	bl.flip_h = side == 1
	bl.rotation = [0.0, 0.0, PI / 2.0, -PI / 2.0][side]


func set_form(p: int) -> void:
	_form = clampi(p, 1, 3)
	var look: Array = LOOKS[_form - 1]
	_edge.default_color = look[0]
	_line.default_color = look[1]
	_shine.default_color = look[2]
	_specks.visible = false
	_set_width(_width)
	if blob_textures.size() >= _form:
		for bl in _blobs:
			bl.texture = blob_textures[_form - 1]


func _set_width(f: float) -> void:
	_width = f
	var w: float = LOOKS[_form - 1][3] * f
	_line.width = w
	_edge.width = w + 2.0
	_shine.width = maxf(1.0, w / 3.0)
	_specks.width = maxf(1.0, w / 3.0)


func _physics_process(delta: float) -> void:
	_clock += delta
	_stick_sfx = maxf(_stick_sfx - delta, 0.0)
	k = _k_base
	if not _bow.is_empty():
		_bow.t += delta
		var u: float = _bow.t / 0.4
		if _bow.has(&"ring") and u >= 0.25 and held_by < 0:
			k += _bow.n * _bow.amp
			ring_out(_bow.n, _bow.ring)
		elif u >= 1.0:
			_bow.clear()
		else:
			var w := sin(minf(u / 0.25, 1.0) * PI * 0.5) if u < 0.25 else cos((u - 0.25) / 0.75 * PI * 2.5) * (1.0 - u)
			k += _bow.n * _bow.amp * w
	if shiver:
		k += _normal(0) * sin(_clock * 20.0 * TAU)
	if not _wave.is_empty():
		_wave.t += delta
		if _wave.t * WAVE > _length() + 12.0:
			_wave.clear()
	_place()
	_launch_due()
	_ride(delta)
	if solid:
		_carry()
		_last_runs = _runs()
		_aim_grip()


func _place() -> void:
	if not is_node_ready():
		return
	var pts := PackedVector2Array()
	if not anchored and flight < 1.0 and not _slacking:
		var f := flight
		var ends: Array[Vector2] = []
		for i in 2:
			var from := _src_at(i)
			var to := a if i == 0 else b
			var at := from.lerp(to, f) + Vector2(0, -ARC * sin(PI * f))
			_blobs[i].global_position = at
			_blobs[i].frame = 1 if f > 0.25 and f < 0.75 else 0
			var sh := _shadows[i]
			if on_floor:
				sh.global_position = to
				sh.scale = Vector2(0.25, 0.15) * (0.4 + 0.6 * f)
			else:
				sh.global_position = from.lerp(to, f) + Vector2(0, 6.0 * (1.0 - f))
				sh.scale = Vector2(0.2, 0.12)
			ends.append(at)
		var dip := ARC * 0.6 * (1.0 - f)
		for i in 9:
			var u := i / 8.0
			pts.append(ends[0].lerp(ends[1], u) + Vector2(0, dip * sin(PI * u)))
	else:
		var total := _length()
		var la := a.distance_to(k)
		var n := _normal(0)
		var dip := SAG + droop + (3.0 if _stuck.size() >= HOLD else 0.0)
		for i in 13:
			var p := a.lerp(k, i / 6.0) if i <= 6 else k.lerp(b, (i - 6) / 6.0)
			var s := la * i / 6.0 if i <= 6 else la + (total - la) * (i - 6) / 6.0
			var u := s / maxf(total, 1.0)
			p += Vector2(0, dip * sin(PI * u))
			if not _wave.is_empty():
				var front: float = _wave.t * WAVE
				var ds := absf(absf(s - _wave.s) - front)
				p += n * 2.0 * maxf(0.0, 1.0 - ds / 6.0)
			if ring != 0.0:
				var pr := u / _ring_at if u <= _ring_at else (1.0 - u) / (1.0 - _ring_at)
				p += _ring_n * roundf(ring * pr)
			pts.append(p)
	_line.points = pts
	_edge.points = pts
	_shine.points = pts
	_specks.points = pts
	if anchored:
		var runs := _runs()
		for r in 2:
			var seg: Array = runs[r]
			for s: CollisionShape2D in [_wall_segs[r], _catch_segs[r]]:
				var shape := s.shape as SegmentShape2D
				if shape.a != seg[0] or shape.b != seg[1]:
					shape.a = seg[0]
					shape.b = seg[1]


func _src_at(i: int) -> Vector2:
	var s: Variant = _src[i]
	if s is Node2D and is_instance_valid(s):
		return (s as Node2D).global_position
	if s is Vector2:
		return s
	return a if i == 0 else b


func _ride(delta: float) -> void:
	for e in _stuck.duplicate():
		var bl: Variant = e.b
		if not is_instance_valid(bl) or (bl as Node).is_queued_for_deletion():
			_stuck.erase(e)
			continue
		e.age += delta
		var q := 0.5 if e.age > 0.3 else 1.0
		(bl as Node2D).global_position = _at(e) + _normal(e.run) * q * sin(_clock * 14.0 * TAU + e.f * 9.0)


func _at(e: Dictionary) -> Vector2:
	if e.has(&"pin"):
		if _clock < e.pin_until:
			return e.pin
		e.erase(&"pin")
	var f: float = e.f
	var to := 1.0 if e.run == 0 else 0.0
	f = lerpf(f, to, _pouch)
	return a.lerp(k, f) if e.run == 0 else k.lerp(b, f)


func _runs() -> Array:
	return [[a, k], [k, b]]


func _normal(run: int) -> Vector2:
	var seg: Array = _runs()[run]
	var d: Vector2 = seg[1] - seg[0]
	if d.length() < 0.01:
		d = b - a
	return d.orthogonal().normalized()


func _closest(p: Vector2, run: int) -> Vector2:
	var seg: Array = _runs()[run]
	return Geometry2D.get_closest_point_to_segment(p, seg[0], seg[1])


func _length() -> float:
	return a.distance_to(k) + k.distance_to(b)


func _s_of(e: Dictionary) -> float:
	var p := _at(e)
	return p.distance_to(a) if e.run == 0 else a.distance_to(k) + k.distance_to(p)


func _aim_grip() -> void:
	if not _player:
		return
	var hb := _player.get_node(^"Hurtbox") as Node2D
	var from := hb.global_position + (_player.aim as Vector2) * 20.0
	_grip.global_position = nearest(from)


func _carry() -> void:
	if not _player or _player.is_airborne() or _last_runs.size() != 2:
		return
	var feet := _player.global_position + FEET
	var runs := _runs()
	for r in 2:
		var now: Array = runs[r]
		var was: Array = _last_runs[r]
		if now[0].is_equal_approx(was[0]) and now[1].is_equal_approx(was[1]):
			continue
		var p0: Vector2 = now[0]
		var p1: Vector2 = now[1]
		var dir := p1 - p0
		if dir.length() < 1.0:
			continue
		var along := (feet - p0).dot(dir) / dir.length_squared()
		if along < 0.0 or along > 1.0:
			continue
		var side_now := signf(dir.cross(feet - p0))
		var old_dir: Vector2 = was[1] - was[0]
		var side_was := signf(old_dir.cross(feet - (was[0] as Vector2)))
		var q := p0 + dir * along
		var dist := feet.distance_to(q)
		if (side_was != 0.0 and side_now != side_was) or dist < CLEAR:
			var side := side_was if side_was != 0.0 else side_now
			var n := dir.orthogonal().normalized() * signf(dir.cross(dir.orthogonal())) * side
			if not _push(q + n * CLEAR - feet):
				_push(q - n * CLEAR - feet)
			feet = _player.global_position + FEET


func _push(by: Vector2) -> bool:
	var to: Vector2 = _player.global_position + by
	if not Player.WALK.grow(0.01).has_point(to):
		return false
	if not _contract.is_empty() and to.distance_to(_contract.c) < home_clear:
		return false
	_player.global_position = to
	return true


func unstick(player: Node2D) -> void:
	if not solid:
		return
	var feet := player.global_position + FEET
	var hop: Vector2 = player.global_position - (player.get(&"_hop_from") as Vector2)
	for r in 2:
		var q := _closest(feet, r)
		if q.distance_to(feet) < 5.0:
			var n := _normal(r)
			var way := n.dot(hop)
			if absf(way) < 0.01:
				way = n.dot(feet - q)
			if way < 0.0:
				n = -n
			player.global_position = (q + n * 5.5 - FEET).clamp(Player.WALK.position, Player.WALK.end)
			return


func tooted(dir: Vector2, charge: float) -> int:
	if not solid or _slacking:
		return 0
	var n := _normal(0)
	if n.dot(dir) < 0.0:
		n = -n
	_bow = {n = n, amp = 8.0 + 6.0 * charge, t = 0.0, ring = _grip.global_position}
	Juice.sfx(&"Whoosh")
	Juice.kick(dir, 1.5 + 2.0 * charge)
	var hit_s := _s_at(_grip.global_position)
	var total := 0
	for e in _stuck:
		if not is_instance_valid(e.b) or e.get(&"slung", false):
			continue
		e.slung = true
		_queue.append({b = e.b, at = _clock + 0.1 + absf(_s_of(e) - hit_s) / WAVE, sling = true,
			charge = charge, perfect = false})
		total += 1
	return total


func sling_all() -> void:
	for e in _stuck.duplicate():
		if is_instance_valid(e.b) and not e.get(&"slung", false):
			e.slung = true
			_queue.append({b = e.b, at = _clock, sling = true, charge = 1.0, perfect = true})
	_launch_due()


func _on_catch_area_entered(area: Area2D) -> void:
	if not solid or _slacking or not (area is Bullet):
		return
	var bl := area as Bullet
	if bl.reflected or bl.has_meta(&"stuck_in") or bl.get_meta(&"left_strand", 0) == get_instance_id() \
			or bl.is_queued_for_deletion():
		return
	if _stuck.size() >= HOLD:
		if not _anim.is_playing():
			_anim.play(&"sag")
		return
	_stick(bl)


func _stick(bl: Bullet) -> void:
	bl.set_meta(&"stuck_in", get_instance_id())
	bl.set_meta(&"stuck_spin", bl.spin)
	var fly := bl.velocity
	bl.velocity = Vector2.ZERO
	bl.delay = INF
	bl.reflectable = false
	bl.spin = 0.0
	bl.set_deferred(&"collision_layer", 0)
	(bl.get_node(^"Life") as Timer).stop()
	var spr := bl.get_node(^"Sprite") as Node2D
	if fly != Vector2.ZERO and not bl.face_velocity:
		spr.rotation = fly.angle()
	spr.scale = Vector2(0.8, 1.2) if not bl.face_velocity else Vector2(1.0, 1.0)
	bl.modulate = STICK_TINT
	var p := bl.global_position
	var r := 0 if _closest(p, 0).distance_to(p) <= _closest(p, 1).distance_to(p) else 1
	var seg: Array = _runs()[r]
	var d: Vector2 = seg[1] - seg[0]
	var f := clampf((p - (seg[0] as Vector2)).dot(d) / maxf(d.length_squared(), 0.01), 0.0, 1.0)
	_stuck.append({b = bl, run = r, f = f, age = 0.0})
	_puff(p, &"dust", Color("c0cbdc"))
	if _stick_sfx <= 0.0:
		_stick_sfx = 0.08
		Juice.sfx(&"Splat")


func count() -> int:
	return _held().size()


func _held() -> Array:
	return _stuck.filter(func(e: Dictionary) -> bool: return is_instance_valid(e.b) and not e.get(&"slung", false))


func own(id: int) -> void:
	held_by = id
	for e in _stuck:
		if is_instance_valid(e.b):
			(e.b as Bullet).attack_id = id


func hook(h: Vector2) -> void:
	var pts: Array[Vector2] = []
	for e in _stuck:
		pts.append(_at(e) if is_instance_valid(e.b) else Vector2.ZERO)
	_pouch = 0.0
	_kill_relax()
	_k_base = h
	k = h
	for i in _stuck.size():
		var e: Dictionary = _stuck[i]
		var p := pts[i]
		var r := 0 if a.distance_to(p) <= a.distance_to(h) else 1
		var seg: Array = _runs()[r]
		var d: Vector2 = seg[1] - seg[0]
		e.erase(&"pin")
		e.run = r
		e.f = clampf((p - (seg[0] as Vector2)).dot(d) / maxf(d.length_squared(), 0.01), 0.0, 1.0)


func pull_to(to: Vector2) -> void:
	_kill_relax()
	_k_base = to


func pouch(f: float) -> void:
	_pouch = clampf(f, 0.0, 1.0)


func thin(f: float) -> void:
	_set_width(clampf(f, 0.4, 1.0))


const Z_FLOOR := -6
const Z_BITTEN := 5


func bitten(on: bool) -> void:
	z_index = Z_BITTEN if on else Z_FLOOR


func relax(time := 0.3) -> void:
	bitten(false)
	_bake_pouch()
	_kill_relax()
	held_by = -1
	creak(false)
	_set_width(1.0)
	_relax_tween = create_tween()
	_relax_tween.tween_property(self, ^"_k_base", (a + b) * 0.5, time).set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)


func ring_out(n: Vector2, at: Vector2) -> void:
	_bow.clear()
	var sn := (b - a).orthogonal().normalized()
	_ring_n = sn if sn.dot(n) >= 0.0 else -sn
	_ring_at = clampf(_s_at(at) / maxf(_length(), 1.0), 0.1, 0.9)
	bitten(false)
	_bake_pouch()
	for e in _stuck:
		e.pin = _at(e)
		e.pin_until = _clock + 0.7
	_kill_relax()
	held_by = -1
	creak(false)
	_set_width(1.0)
	_k_base = (a + b) * 0.5
	k = _k_base
	_ring_anim.stop()
	_ring_anim.play(&"ring")


func _kill_relax() -> void:
	if _relax_tween:
		_relax_tween.kill()
		_relax_tween = null


func _bake_pouch() -> void:
	if _pouch <= 0.0:
		return
	for e in _stuck:
		e.f = lerpf(e.f, 1.0 if e.run == 0 else 0.0, _pouch)
	_pouch = 0.0


func creak(on: bool) -> void:
	if on:
		Juice.sfx(&"Whirr")
	else:
		Juice.bank(&"Whirr").stop()


func sag() -> void:
	if anchored and not _slacking:
		_anim.play(&"sag")


func twang(h: Vector2, n: Vector2, speed: float) -> void:
	var hs := _s_at(h)
	var total := _length()
	_wave = {s = hs, t = 0.0}
	for e in _held():
		var s := _s_of(e)
		var ds := s - hs
		var reach := (total - hs) if ds >= 0.0 else hs
		var u := clampf(absf(ds) / maxf(reach, 1.0), 0.0, 1.0)
		var t := (b - a).normalized() * signf(ds if ds != 0.0 else 1.0)
		var ang := deg_to_rad(35.0) * u * signf(n.cross(t))
		var vel := n.rotated(ang) * speed * (1.0 - 0.15 * u)
		_queue.append({b = e.b, at = _clock + absf(ds) / WAVE, vel = vel, sling = false})
	Juice.sfx(&"Boing")
	ring_out(n, h)


func release(dir: Vector2, mult: float) -> int:
	var i := 0
	for e in _held():
		var jit := deg_to_rad(3.0) * (0.0 if i == 0 else (1.0 if i % 2 else -1.0))
		var vel := dir.rotated(jit) * maxf(84.0 - 3.0 * i, 56.0) * mult
		launch(e.b, vel, k)
		i += 1
	_pouch = 0.0
	Juice.sfx(&"Whoosh")
	ring_out(-dir, k)
	return i


func contract_begin(c: Vector2) -> void:
	for e in _stuck:
		e.erase(&"pin")
	_bake_pouch()
	_kill_relax()
	_contract = {c = c, a = a, b = b, k = _k_base}


func contract(f: float) -> void:
	if _contract.is_empty():
		return
	var c: Vector2 = _contract.c
	a = c + (_contract.a - c) * (1.0 - f)
	b = c + (_contract.b - c) * (1.0 - f)
	_k_base = c + (_contract.k - c) * (1.0 - f)
	for i in 2:
		_blobs[i].global_position = a if i == 0 else b
	_set_width(lerpf(1.0, 0.5, f))


func old_line() -> Array:
	return [_contract.get("a", a), _contract.get("b", b)]


func shots() -> Array:
	return _held().map(func(e: Dictionary) -> Node: return e.b)


func launch(bl: Bullet, vel: Vector2, from := Vector2.INF) -> void:
	for e in _stuck.duplicate():
		if e.b == bl:
			_stuck.erase(e)
	if not is_instance_valid(bl) or bl.is_queued_for_deletion() or bl.reflected:
		return
	_unstick_look(bl)
	bl.set_meta(&"left_strand", get_instance_id())
	if from != Vector2.INF:
		bl.global_position = from
	bl.velocity = vel
	bl.delay = 0.0
	bl.reflectable = true
	bl.set_deferred(&"collision_layer", 4)
	(bl.get_node(^"Life") as Timer).start(6.0)
	bl._base = bl.position
	if bl.face_velocity:
		(bl.get_node(^"Sprite") as Node2D).rotation = vel.angle()


func _unstick_look(bl: Bullet) -> void:
	bl.remove_meta(&"stuck_in")
	bl.spin = bl.get_meta(&"stuck_spin", 0.0)
	bl.remove_meta(&"stuck_spin")
	bl.modulate = Color.WHITE
	(bl.get_node(^"Sprite") as Node2D).scale = Vector2.ONE


func _launch_due() -> void:
	var boss_hb := get_tree().get_first_node_in_group(&"boss_hurtbox") as Node2D
	if boss is Boss:
		boss_hb = (boss as Boss)._hurtbox_shape.get_parent() as Node2D
	for q in _queue.duplicate():
		if q.at > _clock:
			continue
		_queue.erase(q)
		var bl: Variant = q.b
		if not is_instance_valid(bl) or (bl as Node).is_queued_for_deletion():
			continue
		if q.sling:
			for e in _stuck.duplicate():
				if e.b == bl:
					_stuck.erase(e)
			_unstick_look(bl)
			bl.reflectable = true
			bl.delay = 0.0
			bl._base = bl.position
			var to: Vector2 = boss_hb.global_position if boss_hb else bl.global_position + Vector2.UP
			bl.reflect(bl.global_position.direction_to(to), q.perfect, q.charge)
		else:
			launch(bl, q.vel)


func slack() -> void:
	if _slacking:
		return
	if not anchored:
		remove_from_group(&"strand")
		fizzle()
		return
	_slacking = true
	solid = false
	creak(false)
	_kill_relax()
	remove_from_group(&"strand")
	remove_from_group(&"chewy_hazard")
	if _grip.is_in_group(&"toot_target"):
		_grip.remove_from_group(&"toot_target")
	for s in _wall_segs + _catch_segs:
		s.set_deferred(&"disabled", true)
	for q in _queue:
		if q.sling:
			q.at = 0.0
	_launch_due()
	for e in _stuck:
		if is_instance_valid(e.b):
			var bl: Bullet = e.b
			bl.global_position += Vector2(0, 4)
			bl.pop()
	_stuck.clear()
	_queue.clear()
	if anchored:
		for bl in _blobs:
			bl.frame = 1
	Juice.sfx(&"Boing")
	_anim.speed_scale = 1.0
	_anim.play(&"slack")


func fizzle() -> void:
	if anchored:
		return
	_slacking = true
	remove_from_group(&"chewy_hazard")
	for i in 2:
		_shadows[i].hide()
		_blobs[i].frame = 3
		_blobs[i].rotation = 0.0
		_blobs[i].global_position += Vector2(0, ARC * 0.5)
	_line.hide()
	_edge.hide()
	_shine.hide()
	_specks.hide()
	_anim.speed_scale = 1.0
	_anim.play(&"fizzle")


func is_slack() -> bool:
	return _slacking


func blocks(p: Vector2, q: Vector2) -> bool:
	if not solid:
		return false
	for seg: Array in _runs():
		if Geometry2D.segment_intersects_segment(p, q, seg[0], seg[1]) != null:
			return true
	return false


func nearest(p: Vector2, clear := 0.0) -> Vector2:
	var total := _length()
	var best := k
	var gap := INF
	for i in 33:
		var s := lerpf(minf(clear, total * 0.5), maxf(total - clear, total * 0.5), i / 32.0)
		var q := _point_at(s)
		var d := q.distance_squared_to(p)
		if d < gap:
			gap = d
			best = q
	return best


func _point_at(s: float) -> Vector2:
	var la := a.distance_to(k)
	if s <= la:
		return a.lerp(k, s / maxf(la, 0.01))
	return k.lerp(b, (s - la) / maxf(k.distance_to(b), 0.01))


func _s_at(p: Vector2) -> float:
	var q0 := _closest(p, 0)
	var q1 := _closest(p, 1)
	if q0.distance_to(p) <= q1.distance_to(p):
		return a.distance_to(q0)
	return a.distance_to(k) + k.distance_to(q1)


func _puff(at: Vector2, theme: StringName, tint: Color) -> void:
	var fx := get_tree().get_first_node_in_group(&"fx_layer")
	if not fx:
		return
	var m: Node2D = MUZZLE.instantiate()
	m.theme = theme
	m.tint = tint
	m.skip = 0.05
	fx.add_child(m)
	m.global_position = at
	m.global_rotation = -PI / 2.0 + randf_range(-0.3, 0.3)
