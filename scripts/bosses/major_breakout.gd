extends Boss

const ZIT := preload("res://scenes/bosses/major_breakout/zit.tscn")
const POPCORN_ZIT := preload("res://scenes/bosses/major_breakout/popcorn_zit.tscn")
const MEGA_ZIT := preload("res://scenes/bosses/major_breakout/mega_zit.tscn")
const VEIN := preload("res://scenes/bosses/major_breakout/vein.tscn")
const SCAB := preload("res://scenes/bosses/major_breakout/scab.tscn")
const DUST := preload("res://scenes/bosses/major_breakout/dust.tscn")

const FLOOR := Rect2(20, 30, 280, 138)
const FEET := Vector2(0, 29)
const SCAB_R := 10.0
const CREAM := Color("ead4aa")
const SKIN_DUST := Color("e4a672")
const DOT_R := 36.0
const BEAD_STEP := 6.0
const SQUIRT_TIME := 0.25
const SLOTS := 12
const SLOT_Y0 := 32.0
const SLOT_DY := 12.0
const STEP := 36.0
const STEP_TIME := 0.2
const CELL := 24.0
const GRID0 := Vector2(16, 26)
const GRID := Vector2i(12, 6)
const NOTCH := deg_to_rad(10.0)
const GRIP := Vector2(27, -10)
const UPPER := 10.3
const FORE := 9.5
const BELLY := Vector2(0, -22)
const PORE_OUT := 17.0
const PORE_CLEAR := 3.0
const MEGA_GAP := 46.0
const HAT_FLOOR := Vector2(40, -1)
const HAT_STRAIGHT := 0
const HAT_CRUMPLED := 1
const VARIANTS := {&"countered": [1, 2, 3], &"stagger": [1, 2, 3], &"death": [1, 2, 3], &"dots": [1, 2, 3],
	&"march": [1, 2, 3], &"popcorn": [1, 2, 3], &"vein_pump": [2, 3], &"barrage": [2, 3]}
const BATON_REST := -2.2

var uncounterable: Array[StringName] = [&"popcorn"]
var baton_angle := BATON_REST

var _scabs: Array[Vector2] = []
var _geyser: Bullet
var _recoil := -1.0
var _burst_n := 0
var _ring: Array = []
var _order: Array[int] = []
var _ring_c := Vector2.ZERO
var _beads: Array = []
var _squirt := {}
var _tap_at := Vector2.INF
var _march := {}
var _soldiers: Array = []
var _cells := {}
var _first_colour := 0
var _vein_zits: Array[Vector2] = []
var _vein_side := 1.0
var _theta := 0.0
var _pivot := Vector2.ZERO
var _side_a := 1
var _steps := 5
var _burst_k := 0
var _sight_on := false
var _sight := 0.0
var _sight_want := 0.0
var _queue: Array[float] = []
var _mega: Node2D
var _baton_now := BATON_REST
var _step_left := true
var _colour_locked := false
var _point_l := false

@onready var _floor: Node2D = %Floor
@onready var _baton: Node2D = %Baton
@onready var _baton_art: Sprite2D = %Baton.get_node(^"Art")
@onready var _head: Sprite2D = %SquirtHead
@onready var _ik_r: Node2D = $Route/Follow/Body/Visual/Rig/Body/IKHandR
@onready var _ik_l: Node2D = $Route/Follow/Body/Visual/Rig/Body/IKHandL
@onready var _hand_l: Sprite2D = $Route/Follow/Body/Visual/Rig/Body/UpperArmL/ForearmL/HandL/Art
@onready var _shoulders: Array[Node2D] = [$Route/Follow/Body/Visual/Rig/Body/UpperArmL,
	$Route/Follow/Body/Visual/Rig/Body/UpperArmR]
@onready var _floor_hat: Sprite2D = %FloorHat
@onready var _motion: Node = $Route/Follow/Body/Visual/Rig
@onready var _step_anim: AnimationPlayer = $StepAnim


func _ready() -> void:
	super()
	_floor.global_position = Vector2.ZERO
	_use_phase_clips(1)
	if _player and _player.has_signal(&"hop_landed"):
		_player.hop_landed.connect(_on_hop_landed)


func _process(delta: float) -> void:
	super(delta)
	_run_squirt(delta)
	var was_l := _point_l
	_point_l = false
	if _sight_on:
		_sight = lerp_angle(_sight, _sight_want, 1.0 - exp(-30.0 * delta))
		_ik_r.global_position = _boots() + GRIP
	elif _tap_at != Vector2.INF:
		_point_l = _tap_at.x < _boots().x - 6.0
		var s := _shoulders[0 if _point_l else 1].global_position
		var d := _tap_at - s
		if d.x * (-1.0 if _point_l else 1.0) < 0.0:
			d.x = 0.0
		if d.is_zero_approx():
			d = Vector2.DOWN
		(_ik_l if _point_l else _ik_r).global_position = (s + d.limit_length(UPPER + FORE)).round()
	if was_l and not _point_l:
		_hand_l.frame = 1
	_bend_arms()
	_place_baton.call_deferred()
	if _recoil >= 0.0:
		_recoil += delta
		var px := 2.0 if _recoil < 2.0 / 60.0 else 1.0 if _recoil < 4.0 / 60.0 else 0.0
		_baton_art.position = Vector2(-px, 0.0)
		if px == 0.0:
			_recoil = -1.0


func _place_baton() -> void:
	var want := baton_angle
	if _sight_on:
		want = _sight
	elif _tap_at != Vector2.INF and not _point_l:
		want = _baton.global_position.direction_to(_tap_at).angle()
	if _point_l:
		_hand_l.frame = 3
	if _motion.will_tick() or absf(angle_difference(_baton_now, want)) > 1.2:
		_baton_now = lerp_angle(_baton_now, want, 0.7)
		if absf(angle_difference(_baton_now, want)) < 0.05:
			_baton_now = want
	_baton.global_rotation = _baton_now


func _bend_arms() -> void:
	var stack := (_motion as Skeleton2D).get_modification_stack()
	for i in 2:
		var ik := _ik_l if i == 0 else _ik_r
		var s := _shoulders[i].position
		var d := ik.position - s
		var l := clampf(d.length(), absf(UPPER - FORE) + 0.01, UPPER + FORE - 0.001)
		var a := acos(clampf((UPPER * UPPER + l * l - FORE * FORE) / (2.0 * UPPER * l), -1.0, 1.0))
		var e := s + Vector2.from_angle(d.angle() - a) * UPPER
		var e_flip := s + Vector2.from_angle(d.angle() + a) * UPPER
		var flip := e_flip.distance_squared_to(BELLY) > e.distance_squared_to(BELLY)
		var mod := stack.get_modification(i) as SkeletonModification2DTwoBoneIK
		if mod.flip_bend_direction != flip:
			mod.flip_bend_direction = flip


func route_hop(air: float) -> void:
	if dead or live_attack >= 0:
		return
	_step_anim.speed_scale = (5.0 / 60.0) / maxf(air, 0.01)
	_step_anim.stop()
	_step_anim.play(&"step_l" if _step_left else &"step_r")
	_step_left = not _step_left
	$HaltTimer.start()


func _on_halt_timer_timeout() -> void:
	if live_attack < 0 and not dead and String(_attack.current_animation).begins_with("idle"):
		_step_anim.speed_scale = 1.0
		_step_anim.play(&"halt")
		sfx("Thud")


func step_dust(side: float) -> void:
	_dust(_boots() + Vector2(side * 13.0, 0.0), side)


func halt_dust() -> void:
	step_dust(-1.0)
	step_dust(1.0)


func _dust_ring(_n: int) -> void:
	halt_dust()


func _dust(at: Vector2, side: float, anim := &"puff") -> void:
	var d: Node2D = DUST.instantiate()
	var layer := get_tree().get_first_node_in_group(&"trails_layer")
	if layer:
		d.z_index = -1
		layer.add_child(d)
	else:
		_fx.add_child(d)
	d.global_position = at.round()
	d.scale.x = -1.0 if side < 0.0 else 1.0
	d.get_node(^"Anim").play(anim)


func kneel_thud() -> void:
	Juice.shake(0.1)
	sfx("Thud")
	halt_dust()


func intro_split() -> void:
	sfx("Splash")
	for deg: float in [-130.0, -90.0, -50.0]:
		var a := deg_to_rad(deg)
		_puff(_boots() + Vector2(0, -26) + Vector2.from_angle(a) * 6.0, a, CREAM)


func _use_phase_clips(form: int) -> void:
	var lib := _attack.get_animation_library(&"")
	for clip: StringName in VARIANTS:
		var forms: Array = VARIANTS[clip]
		var f: int = forms[clampi(form, forms[0], forms[-1]) - forms[0]]
		var variant := StringName("%s_%d" % [clip, f])
		if not lib.has_animation(variant):
			continue
		if lib.has_animation(clip):
			lib.remove_animation(clip)
		lib.add_animation(clip, lib.get_animation(variant).duplicate())


func _on_phase(p: int) -> void:
	_attack.stop(true)
	_floor_hat.hide()
	_use_phase_clips(p)
	get_tree().call_group(&"mb_hazard", &"fizzle")
	for s in _floor.get_children():
		if s.has_node(^"Anim") and s.get_node(^"Anim").has_animation(&"flake"):
			s.get_node(^"Anim").play(&"flake")
	_scabs.clear()


func _on_attack_anim_animation_finished(anim_name: StringName) -> void:
	super(anim_name)
	if not dead:
		_move.play()


func _on_interrupt() -> void:
	var cut := _my_serial if unlocks.values().any(func(a: Array) -> bool: return a.has(_attack.current_animation)) \
		else -1
	for h in get_tree().get_nodes_in_group(&"mb_hazard"):
		if (dead or h.get(&"attack_id") == cut) and not h.get(&"backfiring"):
			h.fizzle()
	for b in _bullets.get_children():
		if not (b is Bullet) or b.reflected or not (dead or b.attack_id == cut):
			continue
		if b.kind == &"bead":
			b.reflected = true
			b.pop()
		elif b.kind == &"soldier":
			b.fall_out()
		elif b.kind == &"blob":
			b.stop_forking()
	$BurstTimer.stop()
	_queue.clear()
	_squirt = {}
	_head.hide()
	_ring.clear()
	_beads.clear()
	_soldiers.clear()
	_cells.clear()
	_tap_at = Vector2.INF
	_sight_on = false
	_mega = null
	if _face:
		_face.watch(null)
	_floor_hat.hide()
	shove_home(0.2)


func plant() -> void:
	_move.pause()


func stamp() -> void:
	Juice.shake(0.15)
	sfx("Thud")
	halt_dust()
	arena_react(&"thud")


func clear_floor() -> void:
	var id := live_attack
	for h in get_tree().get_nodes_in_group(&"mb_hazard"):
		if h.get(&"attack_id") == id and not h.get(&"backfiring"):
			h.fizzle()
	for b in _bullets.get_children():
		if b is Bullet and b.attack_id == id and not b.reflected:
			if b.kind == &"bead":
				b.reflected = true
				b.pop()
			elif b.kind == &"soldier":
				b.fall_out()
	_tap_at = Vector2.INF
	_sight_on = false


func recoil() -> void:
	shove(Vector2(0, -4), 0.12)


func hat_thud() -> void:
	Juice.shake(0.12)
	sfx("Whoosh")
	_floor_hat.frame = HAT_CRUMPLED if phase >= 3 else HAT_STRAIGHT
	_floor_hat.global_position = (_boots() + HAT_FLOOR).round()
	_floor_hat.show()
	_dust(_floor_hat.global_position + Vector2(4, 0), 1.0)


func hat_pickup() -> void:
	_floor_hat.hide()


func phase_fx() -> void:
	phase_beat()
	$Route/Follow/Body/Visual/Rig/Body/Cap/Pus.restart()
	for deg: float in [-160.0, -20.0]:
		var a := deg_to_rad(deg)
		_puff(_boots() + Vector2(0, -35) + Vector2(cos(a) * 16.0, sin(a) * 8.0), a, CREAM)


func death_pop() -> void:
	var a := randf_range(-PI * 0.95, -PI * 0.05)
	var at := _boots() + Vector2(0, -35) + Vector2(cos(a) * 15.0, sin(a) * 11.0)
	_puff(at, a, CREAM)
	Juice.shake(0.2)


func cap_pop() -> void:
	sfx("Pop")
	phase_beat()
	_puff(_body.global_position + FEET + Vector2(0, -52), -PI / 2.0, CREAM)


func splat() -> void:
	sfx("Pop")
	death_boom()


func _on_hop_landed(at: Vector2, from: Vector2, charge: float) -> void:
	if dead:
		return
	var best: Node2D = null
	var gap := INF
	var soft: Node2D = null
	for z: Node2D in get_tree().get_nodes_in_group(&"stompable"):
		if z.is_queued_for_deletion():
			continue
		var r: float = z.stomp_radius
		var d := at.distance_to(z.global_position)
		if d > r or from.distance_to(z.global_position) <= r + 2.0:
			continue
		if z.can_stomp(charge):
			if d < gap:
				best = z
				gap = d
		elif z.has_method(&"jiggle") and z.can_stomp(1.0):
			soft = z
	if best:
		_stomp(best, gap, charge)
	elif soft:
		soft.jiggle()


func _stomp(z: Node2D, d: float, charge: float) -> void:
	var at := z.global_position
	if z is Bullet:
		z.fall_out()
		_squirt_back(&"squirt", at, z.attack_id, d <= 3.0, charge)
	else:
		var kind: StringName = z.kind
		z.squish()
		_scab(at, kind == &"mega")
		match kind:
			&"ring":
				_unzip(z)
				_squirt_back(&"squirt", at, z.attack_id, d <= 3.0, charge)
			&"vein":
				var v := z.get_parent()
				if v.has_method(&"backfire"):
					v.backfire(charge)
					sfx("Boom")
			&"mega":
				_squirt_back(&"geyser", at, z.attack_id, false, charge)
				sfx("Pop")
				Juice.shake(0.15)
				Juice.kick(at.direction_to(_center()), 3.0)
	Juice.hitstop(0.05)
	Juice.shake(0.2)
	for deg: float in [-150.0, -90.0, -30.0]:
		var a := deg_to_rad(deg)
		_puff(at + Vector2.from_angle(a) * 6.0, a, CREAM, &"wet", true)
	sfx("Thud")
	if _player.has_method(&"reward_stomp"):
		_player.reward_stomp()


func _squirt_back(kind: StringName, at: Vector2, id: int, perfect: bool, charge: float) -> void:
	var hurt := _body.get_node(^"Hurtbox/Shape") as Node2D
	var dir := at.direction_to(hurt.global_position)
	var b := _shoot(kind, dir.angle(), 0.0, at)
	b.attack_id = id
	b.reflect(dir, perfect, charge)
	if kind == &"geyser":
		_geyser = b


func _scab(at: Vector2, crater := false) -> void:
	var s: Sprite2D = SCAB.instantiate()
	s.frame = 2 if crater else rng.randi_range(0, 1)
	_floor.add_child(s)
	s.global_position = at.round()
	_scabs.append(at)


func _free_spot(p: Vector2) -> bool:
	for s in _scabs:
		if s.distance_to(p) < SCAB_R:
			return false
	return true


func _puff(at: Vector2, angle: float, tint: Color, theme := &"wet", low := false) -> void:
	var m: Node2D = MUZZLE.instantiate()
	m.theme = theme
	m.tint = tint
	if low:
		m.z_index = -1
		get_tree().get_first_node_in_group(&"trails_layer").add_child(m)
	else:
		_fx.add_child(m)
	m.global_position = at
	m.global_rotation = angle


func _boots() -> Vector2:
	return _body.global_position + FEET


func _new_zit(scene: PackedScene, at: Vector2, kind: StringName) -> Node2D:
	var z: Node2D = scene.instantiate()
	z.kind = kind
	z.attack_id = live_attack
	z.tempo = tempo()
	z.position = at.round()
	return z


func dots_track() -> void:
	if _face:
		_face.watch(null)


func dots_lock() -> void:
	reach("HandR", 0.0)
	var n := 3 + phase
	var boots := _boots()
	var c := _ring_centre(_player.global_position)
	_ring_c = c
	var a0 := c.angle_to_point(boots) + PI / n
	_ring.clear()
	_beads.clear()
	for i in n:
		var v := c + DOT_R * Vector2.from_angle(a0 + TAU * i / n)
		if not _free_spot(v):
			_ring.append(v)
			continue
		var z := _new_zit(ZIT, v, &"ring")
		z.quiet = i > 0
		_floor.add_child(z)
		_ring.append(z)
	var start := rng.randi_range(0, n - 1)
	var dir := 1 if rng.randf() < 0.5 else -1
	_order.clear()
	for i in n:
		_order.append(posmod(start + dir * i, n))


func _ring_centre(p: Vector2) -> Vector2:
	var room := FLOOR.grow(-(DOT_R + 8.0))
	var c := p.clamp(room.position, room.end)
	if _ring_clear(c):
		return c
	var best := c
	var gap := INF
	for y in range(int(room.position.y), int(room.end.y) + 1, 4):
		for x in range(int(room.position.x), int(room.end.x) + 1, 4):
			var q := Vector2(x, y)
			if _ring_clear(q) and q.distance_squared_to(p) < gap:
				best = q
				gap = q.distance_squared_to(p)
	return best


func _ring_clear(c: Vector2) -> bool:
	var b := _boots()
	var body := Rect2(b.x - 24.0, b.y - 52.0, 48.0, 56.0)
	return c.distance_to(c.clamp(body.position, body.end)) >= DOT_R - 6.0


func dots_tap(k: int) -> void:
	if _ring.is_empty():
		return
	var n := _ring.size()
	var vb := _order[k % n]
	var b: Variant = _ring[vb]
	_tap_at = _spot(b)
	if _face:
		_face.watch(b if b is Node2D and is_instance_valid(b) else null)
	sfx("Bonk")
	if not _live_zit(b):
		_react(&"worried", 0.3)
	else:
		b.jiggle()
	if k == 0:
		return
	var va := _order[(k - 1) % n]
	var a: Variant = _ring[va]
	if not _live_zit(a) or not _live_zit(b):
		return
	var from := _spot(a)
	var to := _spot(b)
	var mid := (from + to) * 0.5
	_squirt = {"from": from, "to": to, "t": 0.0, "laid": 0, "a": va, "b": vb,
		"normal": _ring_c.direction_to(mid)}
	_head.global_position = from.round()
	_head.frame = 0
	_head.show()
	_puff(from, from.direction_to(to).angle(), CREAM)
	sfx("Splash")


func _spot(v: Variant) -> Vector2:
	return v.global_position if v is Node2D and is_instance_valid(v) else v


func _live_zit(v: Variant) -> bool:
	return v is Node2D and is_instance_valid(v) and v.state != v.State.GONE


func _run_squirt(delta: float) -> void:
	if _squirt.is_empty():
		return
	var from: Vector2 = _squirt["from"]
	var to: Vector2 = _squirt["to"]
	var length := from.distance_to(to)
	_squirt["t"] = minf(_squirt["t"] + delta * tempo() / SQUIRT_TIME, 1.0)
	var t: float = _squirt["t"]
	var head := from.lerp(to, t)
	_head.global_position = head.round()
	_head.frame = 1 if t < 0.8 else 2
	var count := int(floor((length - 6.0) / BEAD_STEP)) + 1
	var gap := (length - 6.0) / maxf(count - 1, 1)
	while _squirt["laid"] < count and 3.0 + _squirt["laid"] * gap <= t * length + 0.01:
		var at: Vector2 = from + from.direction_to(to) * (3.0 + _squirt["laid"] * gap)
		var bead := _shoot(&"bead", 0.0, 0.0, at)
		_beads.append([bead, _squirt["a"], _squirt["b"], _squirt["normal"]])
		_squirt["laid"] += 1
	if t >= 1.0:
		_puff(to, from.direction_to(to).angle(), CREAM)
		_squirt = {}
		_head.hide()


func dots_burst() -> void:
	sfx("Boom")
	Juice.shake(0.2)
	var speed := 18.0 + _extra()
	for e in _beads:
		var bead = e[0]
		if not is_instance_valid(bead) or bead.reflected or bead.is_queued_for_deletion():
			continue
		var normal: Vector2 = e[3]
		var at: Vector2 = bead.global_position
		bead.reflected = true
		bead.set_deferred(&"collision_layer", 0)
		bead.modulate = Color(4, 4, 4)
		get_tree().process_frame.connect(bead.queue_free, CONNECT_ONE_SHOT)
		_shoot(&"pus", normal.angle(), speed, at)
		_shoot(&"pus", (-normal).angle(), speed, at)
	_beads.clear()
	_tap_at = Vector2.INF
	if _face:
		_face.watch(null)


func _unzip(z: Node2D) -> void:
	var v := _ring.find(z)
	if v < 0:
		return
	for e in _beads:
		var bead = e[0]
		if (e[1] != v and e[2] != v) or not is_instance_valid(bead) or bead.reflected:
			continue
		bead.reflected = true
		get_tree().create_timer(bead.global_position.distance_to(z.global_position) / 240.0).timeout.connect(
			func() -> void:
				if is_instance_valid(bead):
					bead.pop())
	if not _squirt.is_empty() and (_squirt["a"] == v or _squirt["b"] == v):
		_squirt = {}
		_head.hide()


func march_aim(rows := 0) -> void:
	var px := _player.global_position.x
	var wall := 24.0 if px > 160.0 else 296.0
	if absf(px - 160.0) < 1.0:
		wall = 24.0 if _body.global_position.x > 160.0 else 296.0
	var w := 3 if _extra() >= 5 else 2
	var g1 := rng.randi_range(0, SLOTS - w)
	var g2 := g1
	while absi(g2 - g1) < w + 1:
		g2 = rng.randi_range(0, SLOTS - w)
	_march = {"wall": wall, "dir": signf(160.0 - wall), "gaps": [g1, g2], "w": w,
		"rows": rows if rows > 0 else 2 + phase}
	_soldiers.clear()
	_tap_at = Vector2(wall, SLOT_Y0 + SLOT_DY * (SLOTS - 1) * 0.5)


func march_row(k: int) -> void:
	if _march.is_empty():
		return
	if k > 0:
		_shift_gaps()
	var w: int = _march["w"]
	var gaps: Array = _march["gaps"]
	for i in SLOTS:
		if (i >= gaps[0] and i < gaps[0] + w) or (i >= gaps[1] and i < gaps[1] + w):
			continue
		var at := Vector2(_march["wall"], SLOT_Y0 + SLOT_DY * i)
		if at.distance_to(_player.global_position) < 14.0:
			continue
		var s := _shoot(&"soldier", 0.0, 0.0, at, {"tempo": tempo()})
		(s.get_node(^"Sprite") as AnimatedSprite2D).flip_h = _march["dir"] < 0.0
		if at.y < _boots().y:
			s.z_index = -5
		_soldiers.append(s)


func _shift_gaps() -> void:
	var w: int = _march["w"]
	var gaps: Array = _march["gaps"]
	for g in 2:
		var dist := rng.randi_range(1, w - 1)
		var way := 1 if rng.randf() < 0.5 else -1
		for attempt in 2:
			var to := clampi(gaps[g] + way * dist, 0, SLOTS - w)
			if absi(to - gaps[1 - g]) >= w + 2:
				gaps[g] = to
				break
			way = -way


func march_step(b: int) -> void:
	if _march.is_empty():
		return
	var step := Vector2(_march["dir"] * STEP, 0.0)
	for s in _soldiers:
		if is_instance_valid(s):
			s.march(step, STEP_TIME / tempo())
	_soldiers = _soldiers.filter(func(s: Variant) -> bool: return is_instance_valid(s))
	if not _soldiers.is_empty():
		Juice.shake(0.06)
	if b < _march["rows"]:
		march_row(b)
	if _tap_at != Vector2.INF:
		var front: float = _march["wall"] + _march["dir"] * STEP * mini(b, 6)
		_tap_at = Vector2(clampf(front, 24.0, 296.0), _tap_at.y)
	sfx("Shout")


func popcorn_rise() -> void:
	_cells.clear()
	_colour_locked = false
	var boots := _boots()
	var far := 0.0
	var spots := []
	for j in GRID.y:
		for i in GRID.x:
			var c := _cell_centre(i, j)
			if not _free_spot(c):
				continue
			spots.append([Vector2i(i, j), c])
			far = maxf(far, c.distance_to(boots))
	var n := 0
	for s in spots:
		var z := _new_zit(POPCORN_ZIT, s[1], &"checker")
		z.cell = s[0]
		z.quiet = n % 4 != 0
		z.auto_rise = false
		_floor.add_child(z)
		z.rise_after(0.25 * s[1].distance_to(boots) / maxf(far, 1.0))
		_cells[s[0]] = z
		n += 1


func _cell_centre(i: int, j: int) -> Vector2:
	var c := GRID0 + Vector2(i + 0.5, j + 0.5) * CELL
	if i == 0:
		c.x -= 1.0
	elif i == GRID.x - 1:
		c.x += 1.0
	return c


func popcorn_point(k: int) -> void:
	if k == 1 or not _colour_locked:
		_first_colour = _colour_under_player()
		_colour_locked = true
	var ripen := (_first_colour + k - 1) % 2
	var best := INF
	for cell: Vector2i in _cells:
		if not is_instance_valid(_cells[cell]) or (cell.x + cell.y) % 2 != ripen:
			continue
		var d: float = _cells[cell].global_position.distance_squared_to(_boots())
		if d < best and d > 24.0 * 24.0:
			best = d
			_tap_at = _cells[cell].global_position


func popcorn_tap(k: int, last: bool) -> void:
	sfx("Bonk")
	if k == 1 and not _colour_locked:
		_first_colour = _colour_under_player()
		_colour_locked = true
	var ripen := (_first_colour + k - 1) % 2
	for cell: Vector2i in _cells:
		if not is_instance_valid(_cells[cell]):
			continue
		var z: Node2D = _cells[cell]
		var colour := (cell.x + cell.y) % 2
		if colour == ripen and not last:
			z.ripen(0.5)
		elif colour != ripen and k > 1:
			z.burst()
	if k > 1:
		sfx("Boom")
		Juice.shake(0.1)


func _colour_under_player() -> int:
	var p := _player.global_position
	var best := INF
	var colour := 0
	for cell: Vector2i in _cells:
		if not is_instance_valid(_cells[cell]):
			continue
		var z: Node2D = _cells[cell]
		var d := z.global_position.distance_to(p)
		if d < best:
			best = d
			colour = (cell.x + cell.y) % 2
	return colour


func vein(k: int) -> void:
	sfx("Splash")
	Juice.kick(Vector2.DOWN, 1.0)
	if k == 0:
		_vein_zits.clear()
	var boots := _boots()
	var inner := FLOOR.grow(-24.0)
	var t := _player.global_position.clamp(inner.position, inner.end)
	if t.distance_to(boots) < 36.0:
		t = boots + (boots.direction_to(t) if t != boots else Vector2.DOWN) * 36.0
	for z in _vein_zits:
		if t.distance_to(z) < 18.0:
			t = z + z.direction_to(t) * 18.0 if t != z else z + Vector2(18, 0)
	t = t.clamp(inner.position, inner.end)
	if not _free_spot(t):
		var found := false
		for r in [6.0, 12.0]:
			for i in 8:
				var p: Vector2 = t + Vector2.from_angle(TAU * i / 8.0) * r
				if _free_spot(p):
					t = p
					found = true
					break
			if found:
				break
		if not found:
			_react(&"worried", 0.3)
			return
	_vein_zits.append(t)
	var v: Node2D = VEIN.instantiate()
	v.from = boots.round()
	v.to = t.round()
	_vein_side = -_vein_side
	v.bow = 14.0 * _vein_side
	v.attack_id = live_attack
	v.tempo = tempo()
	v.arrived.connect(_on_vein_arrived)
	v.backfired.connect(_on_vein_backfired)
	_floor.add_child(v)


func _on_vein_arrived(v: Node2D) -> void:
	var at: Vector2 = v.to
	var n := 6 + maxi(_extra() - 4, 0)
	var a0 := _boots().direction_to(at).angle()
	for i in n:
		_shoot(&"pus", a0 + TAU * i / n, 36.0, at)
	sfx("Boom")


func _on_vein_backfired(v: Node2D) -> void:
	var boots := _boots()
	take_damage(45.0 * lerpf(1.0, 2.0, v.charge), boots + Vector2(0, -20), Vector2.UP, true)
	counter(v.attack_id, boots + Vector2(0, -20))


func barrage_aim() -> void:
	_steps = phase + 3
	_burst_k = 0
	var from := _boots() + GRIP
	_pivot = from
	_theta = from.direction_to(_player.global_position).angle()
	var a := _room(from, _theta + _steps * NOTCH)
	var b := _room(from, _theta - _steps * NOTCH)
	_side_a = 1 if a > b or (a == b and rng.randf() < 0.5) else -1
	_sight = _baton_now


func _room(from: Vector2, angle: float) -> float:
	var d := 0.0
	var dir := Vector2.from_angle(angle)
	while d < 400.0 and FLOOR.has_point(from + dir * d):
		d += 4.0
	return d


func _line(k: int) -> float:
	if k > 2 * _steps:
		return _theta
	var s := _side_a if k % 2 == 1 else -_side_a
	var j := int((k + 1) / 2.0) if k % 2 == 1 else int(k / 2.0)
	return _theta + s * (_steps - j + 1) * NOTCH


func barrage_sight() -> void:
	_sight_on = true
	_sight_want = _line(1)


func barrage_burst(k: int) -> void:
	_burst_k = k
	var line := _line(k)
	var n := 3 + (1 if _extra() >= 5 else 0)
	var s := float(_side_a if k % 2 == 1 else -_side_a)
	if k > 2 * _steps:
		n += 2
		s = 1.0
	var off := NOTCH * (n - 1) / (2.0 * n)
	_queue.clear()
	_burst_n = n
	for i in n:
		_queue.append(line + s * off - s * 2.0 * off * i / maxf(n - 1, 1))
	sfx("Zap")
	_fire_next()
	$BurstTimer.start(0.06 / tempo())


func _on_burst_timer_timeout() -> void:
	if _queue.size() == _burst_n - 1:
		shove_home(0.1)
	_fire_next()
	if _queue.is_empty():
		$BurstTimer.stop()


func _fire_next() -> void:
	if _queue.is_empty():
		return
	var a: float = _queue.pop_front()
	var u := Vector2.from_angle(a)
	var pore := _pivot + u * _pore_out(u)
	_shoot(&"blackhead", a, 70.0, pore)
	_dust(pore, 1.0, &"pore")
	_recoil = 0.0
	if _queue.size() == _burst_n - 1:
		shove(Vector2(0, 1), 0.06)


func _pore_out(u: Vector2) -> float:
	var hug := _body.get_node(^"BodyHit/Shape") as CollisionShape2D
	var r: float = (hug.shape as CircleShape2D).radius + PORE_CLEAR
	var off := _pivot - hug.global_position
	var b := off.dot(u)
	var c := off.length_squared() - r * r
	return maxf(PORE_OUT, -b + sqrt(maxf(b * b - c, 0.0)))


func barrage_click() -> void:
	_sight_want = _line(_burst_k + 1)
	sfx("Click")


func barrage_end() -> void:
	_sight_on = false


func mega_rise() -> void:
	var b := _boots()
	var mega_spot := Vector2(clampf(b.x, 64.0, 256.0), minf(b.y + MEGA_GAP, 148.0))
	var at := mega_spot
	if not _free_spot(at):
		for r in [8.0, 14.0, 20.0]:
			var ok := false
			for i in 8:
				var p: Vector2 = mega_spot + Vector2.from_angle(TAU * i / 8.0) * r
				if _free_spot(p):
					at = p
					ok = true
					break
			if ok:
				break
	for c in _floor.get_children():
		if c is Sprite2D and c.scene_file_path == SCAB.resource_path and c.frame == 2:
			c.get_node(^"Anim").play(&"flake")
	_mega = _new_zit(MEGA_ZIT, at, &"mega")
	_floor.add_child(_mega)
	sfx("Rise")


func guard_row() -> void:
	march_aim(2)
	march_row(0)


func mega_up() -> void:
	_tap_at = Vector2.INF
	if is_instance_valid(_mega):
		_mega.swell()
		if _face:
			_face.watch(_mega)


func mega_burst() -> void:
	if not is_instance_valid(_mega) or _mega.state == _mega.State.GONE:
		return
	var at := _mega.global_position
	_mega.burst()
	sfx("Pop")
	Juice.shake(0.35)
	arena_react(&"thud")
	var c: Sprite2D = SCAB.instantiate()
	c.frame = 2
	_floor.add_child(c)
	c.global_position = at.round()
	var a0 := at.direction_to(_player.global_position).angle()
	for i in 4:
		var a := a0 + i * PI / 2.0
		_shoot(&"blob", a, 26.0, at + Vector2.from_angle(a) * 8.0, {"tempo": tempo()})
	_mega = null
	if _face:
		_face.watch(null)


func counter(id: int, at: Vector2) -> void:
	if is_instance_valid(_geyser) and _geyser.global_position.is_equal_approx(at):
		_geyser = null
		for deg: float in [-150.0, -110.0, -70.0, -30.0]:
			var a := deg_to_rad(deg)
			_puff(_center() + Vector2.from_angle(a) * (_half() + 4.0), a, CREAM)
		sfx("Splash")
	super(id, at)
