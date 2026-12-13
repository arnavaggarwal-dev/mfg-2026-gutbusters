class_name Boss
extends Node2D

signal hp_changed(hp: float, max_hp: float)
signal phase_changed(phase: int)
signal damaged(amount: float, at: Vector2, dir: Vector2, big: bool)
signal died
signal killed(at: Vector2)
signal countered(at: Vector2)

const BULLET := preload("res://scenes/bullet.tscn")
const EXPLOSION := preload("res://scenes/explosion.tscn")
const DUST_RING := preload("res://scenes/fx/dust_ring.tscn")
const MUZZLE := preload("res://scenes/fx/muzzle.tscn")
const RING := preload("res://scenes/fx/ring.tscn")
const COUNTER_COLOR := Color("2ce8f5")
const CALLOUT_ROW := 16.0
const ARENA := Rect2(36, 60, 248, 96)
const WORD_X := Vector2(2, 318)
const BURST_LOOK := {&"wet": &"wet", &"cream": &"wet", &"sauce": &"wet", &"dust": &"dust", &"gas": &"dust",
	&"yarn": &"dust", &"food": &"dust", &"porcelain": &"dust"}

var live_attack := -1:
	set(v):
		live_attack = v
		last_attack = v
		if v >= 0:
			_my_serial = v
static var last_attack := -1
static var _serial := 0
var _my_serial := -1
var quiet_hit := false

@export var boss_name := "BOSS"
@export var taunt := ""
@export var max_hp := 1000.0
@export var unlocks := {}
@export var phase_hp := PackedFloat32Array([0.66, 0.33])
@export var phase_names := ["PHASE 2!", "PHASE 3!"]
@export var phase_gap := PackedFloat32Array([1.0, 0.8, 0.6])
@export var phase_speed := PackedFloat32Array([1.0, 1.1, 1.2])
@export var callout_color := Color("feae34")
@export var signature := &""
@export var voice := 1.0
@export var signature_every := 4
@export var tier := 0
@export var stagger_threshold := 90.0
@export var projectiles := {}
@export var burst_theme := &"dust"
@export var burst_tint := Color("c0cbdc")
@export var victory_word := "DEFLATED!"
@export var phase_aura := false
@export var moves_while_attacking := false
@export var launch_height := 0.0
@export var launch_fall := 24.0
@export var dust_ring_tint := Color.WHITE
@export var aura_seconds := 0.0
@export var phase_impact_frame := true
@export var land_ring := true
@export var death_clip := &"death"

var hp := 0.0
var phase := 1
var rng := RandomNumberGenerator.new()
var dead := false
var _history: Array[StringName] = []
var _recent_damage := 0.0
var _flopping := false
var _player: Node2D
var _bullets: Node
var _fx: Node
var _reach := {}
var _reach_want := {}
var _reach_now := {}
var _reach_at := {}
const DRAW_STEP := 1.0 / 12.0
var _step_acc := 0.0
var on_step := false
var _body_tween: Tween
var _last_shot := [&"", NAN, -1]
var _glows: Array[Node2D] = []
var _cut := [-1, -1, &""]
var _stagger_popup: Node2D
var _reel_id := -1
var _words: Array = []
var _phase_fresh := false
var _clip_feet := NAN
var _clip_mats: Array[ShaderMaterial] = []
var _route_scale := 1.0

@onready var _attack: AnimationPlayer = $AttackAnim
@onready var _move: AnimationPlayer = $MoveAnim
@onready var _body: Node2D = %Body
@onready var _visual: Node2D = %Visual
@onready var _mouth: Marker2D = %Mouth
@onready var _aura: CPUParticles2D = %Aura
@onready var _gap: Timer = $GapTimer
@onready var _stagger_window: Timer = $StaggerWindow
@onready var _stagger_cooldown: Timer = $StaggerCooldown
@onready var _face: Node = get_node_or_null(^"%Face")
@onready var _hurtbox_shape: CollisionShape2D = $Route/Follow/Body/Hurtbox/Shape
@onready var _hit_react: Node = $HitReact
@onready var _dizzy: CanvasItem = get_node_or_null(^"%Dizzy")
@onready var _remains: CanvasItem = get_node_or_null(^"%Remains")


func _ready() -> void:
	rng.seed = randi()
	hp = max_hp
	_player = get_tree().get_first_node_in_group(&"player")
	_bullets = get_tree().get_first_node_in_group(&"bullets_layer")
	_fx = get_tree().get_first_node_in_group(&"fx_layer")
	if _player and _player.has_signal(&"hurt"):
		_player.hurt.connect(_on_player_hurt)
	for target: Node in find_children("IK*", "Marker2D"):
		var pose := target.get_parent().get_node_or_null(NodePath("Pose" + target.name.substr(2)))
		if pose:
			_reach[target.name.substr(2)] = [target, pose]
	if _attack.process_priority == 0:
		_attack.process_priority = -1
	if _attack.has_animation(&"intro"):
		_attack.play(&"intro")
		_attack.advance(0.0)
	else:
		_attack.play(_idle_anim())
		_gap.start()


func _process(delta: float) -> void:
	_step_acc += delta
	on_step = _step_acc >= DRAW_STEP
	if on_step:
		_step_acc = fmod(_step_acc, DRAW_STEP)
	for hand: String in _reach:
		var w: float = _reach_now.get(hand, 0.0)
		if on_step:
			w = move_toward(w, _reach_want.get(hand, 0.0), DRAW_STEP * 6.0 * tempo())
			_reach_now[hand] = w
			if is_instance_valid(_player):
				_reach_at[hand] = _player.global_position
		var pair: Array = _reach[hand]
		var to: Vector2 = pair[1].global_position
		if w > 0.0 and _reach_at.has(hand):
			to = to.lerp(_reach_at[hand], w)
		pair[0].global_position = to.round()
	_ride_words()
	if not is_nan(_clip_feet):
		for m in _clip_mats:
			m.set_shader_parameter(&"clip_y", _body.global_position.y + _clip_feet)


func _on_gap_timer_timeout() -> void:
	if dead:
		return
	start_attack(_choose())


func start_attack(pick: StringName) -> void:
	_history.append(pick)
	_attack.speed_scale = _per_phase(phase_speed) * (1.0 + 0.04 * tier)
	_serial += 1
	live_attack = _serial
	_hold_route(true)
	_attack.play(pick)


func _choose() -> StringName:
	if signature != &"" and not _history.slice(-(signature_every - 1)).has(signature):
		return signature
	var pool: Array = []
	for p: int in unlocks:
		if phase >= p:
			pool.append_array(unlocks[p])
	if pool.size() > 1 and not _history.is_empty():
		pool.erase(_history.back())
	return rng_pick(pool)


func rng_pick(items: Array) -> Variant:
	return items[rng.randi_range(0, items.size() - 1)]


func _on_attack_anim_animation_finished(_anim_name: StringName) -> void:
	live_attack = -1
	_reel_id = -1
	_reach_want.clear()
	_dizzy_off()
	floor_clip_off()
	if dead:
		return
	_hold_route(false)
	_attack.speed_scale = 1.0
	_attack.play(_idle_anim())
	_gap.start(_per_phase(phase_gap))


func _idle_anim() -> StringName:
	for p in range(phase, 1, -1):
		if _attack.has_animation("idle_%d" % p):
			return StringName("idle_%d" % p)
	return &"idle"


func _hold_route(on: bool) -> void:
	if moves_while_attacking:
		return
	if on:
		if _move.speed_scale != 0.0:
			_route_scale = _move.speed_scale
		_move.speed_scale = 0.0
	elif _move.speed_scale == 0.0:
		_move.speed_scale = _route_scale


func floor_clip(feet: float) -> void:
	if _clip_mats.is_empty():
		for n: Node in _visual.find_children("*", "CanvasItem"):
			var m := (n as CanvasItem).material as ShaderMaterial
			if m and m.shader and not _clip_mats.has(m) and m.shader.get_shader_uniform_list().any(func(u: Dictionary) -> bool: return u.name == "clip_y"):
				_clip_mats.append(m)
	_clip_feet = feet
	for m in _clip_mats:
		m.set_shader_parameter(&"clip_y", _body.global_position.y + feet)


func route_hop(_air: float) -> void:
	pass


func floor_clip_off() -> void:
	if is_nan(_clip_feet):
		return
	_clip_feet = NAN
	for m in _clip_mats:
		m.set_shader_parameter(&"clip_y", 100000.0)


func _per_phase(values: PackedFloat32Array) -> float:
	return values[clampi(phase - 1, 0, values.size() - 1)]


func sfx(slot: String) -> void:
	Juice.sfx(slot, voice)


func reach(hand: String, weight: float) -> void:
	_reach_want[hand] = weight


func face(mood: String) -> void:
	if _face:
		_face.set_mood(StringName(mood))


func stare(seconds: float) -> void:
	if _face and _face.has_method(&"stare"):
		_face.stare(seconds)


func _react(mood: StringName, hold: float) -> void:
	if _face:
		_face.react(mood, hold)


func _on_player_hurt() -> void:
	if not dead:
		_react(&"laugh", 0.9)


func land_thud() -> void:
	Juice.shake(0.5)
	Juice.kick(Vector2.DOWN, 2.0)
	sfx("Thud")
	if land_ring:
		_dust_ring(10)
	else:
		burst_ring(2, 0.0, 30.0, 150.0)
	get_tree().call_group(&"hud", &"land_beat")
	arena_react(&"thud")


func arena_react(clip: StringName) -> void:
	get_tree().call_group(&"arena", &"react", clip)


func phase_fx() -> void:
	phase_beat()
	burst_ring(3, 8.0)


func phase_beat() -> void:
	if _phase_fresh:
		_phase_fresh = false
		if phase_impact_frame:
			_hit_react.impact_frame(1.0 / 60.0)
			var ring: Node2D = Juice.spawn(RING, _center())
			if ring:
				ring.scale = Vector2(2, 2)
		Juice.kick(Vector2.UP, 3.0)
		arena_react(&"jolt")
	Juice.shake(0.45)


func burst_ring(n: int, pad: float, from_deg := -20.0, to_deg := 200.0) -> void:
	var c := _center()
	var r := _half() + pad
	for i in n:
		var a := deg_to_rad(lerpf(from_deg, to_deg, (i + randf()) / n))
		_burst(c + Vector2.from_angle(a) * r, sin(a) < 0.0)


func _center() -> Vector2:
	return _hurtbox_shape.global_position


func _half() -> float:
	var s := _hurtbox_shape.shape
	if s is CircleShape2D:
		return (s as CircleShape2D).radius
	if s is CapsuleShape2D:
		return (s as CapsuleShape2D).radius
	if s is RectangleShape2D:
		return (s as RectangleShape2D).size.x * 0.5
	return 20.0


func ground_spot() -> Vector2:
	return (_body.get_node(^"Shadow") as Node2D).global_position - Vector2(0, 6)


func flash_body(hold: float) -> void:
	_hit_react.flash_body(hold)


func shove(offset: Vector2, time: float) -> void:
	if _body_tween:
		_body_tween.kill()
	_body_tween = step_tween(_body, ^"position", offset, time / _attack.speed_scale)


func shove_home(time: float) -> void:
	if _body_tween:
		_body_tween.kill()
	_body_tween = step_tween(_body, ^"position", Vector2.ZERO, time / _attack.speed_scale)


func _tween_body() -> Tween:
	if _body_tween:
		_body_tween.kill()
	_body_tween = create_tween()
	return _body_tween


func end_flop() -> void:
	_flopping = false
	_move.play()


func death_pop() -> void:
	_burst(_body.global_position + Vector2(randf_range(-22, 22), randf_range(-24, 18)))
	Juice.shake(0.3)


func _burst(at: Vector2, behind := false) -> void:
	if burst_theme == &"fire":
		var e := EXPLOSION.instantiate()
		e.harmless = true
		e.position = at
		if behind:
			e.z_index = -1
		_fx.add_child(e)
		return
	for i in 3:
		var a := randf() * TAU
		var m: Node2D = MUZZLE.instantiate()
		m.theme = BURST_LOOK.get(burst_theme, &"dust")
		m.tint = burst_tint
		if behind:
			m.z_index = -1
		_fx.add_child(m)
		m.global_position = at + Vector2.from_angle(a) * 5.0
		m.global_rotation = a


func death_boom() -> void:
	Juice.hitstop(0.12)
	_hit_react.impact_frame(0.035)
	Juice.shake(0.8)
	Juice.zoom(0.12)
	burst_ring(3, 6.0, 0.0, 360.0)
	arena_react(&"jolt")
	sfx("Boom")
	if _remains:
		_remains.show()
		var anim := _remains.get_node_or_null(^"Anim") as AnimationPlayer
		if anim and anim.has_animation(&"remains"):
			anim.play(&"remains")


func finish_death() -> void:
	died.emit()


func take_damage(amount: float, at: Vector2, dir := Vector2.ZERO, big := false, from := -1) -> void:
	if dead or String(_attack.current_animation).begins_with("phase_"):
		return
	var threshold := max_hp * phase_hp[phase - 1] if phase - 1 < phase_hp.size() else 0.0
	hp = maxf(hp - amount, threshold)
	hp_changed.emit(hp, max_hp)
	if hp <= 0.0:
		_die()
	elif hp <= threshold:
		_enter_phase(phase + 1)
	else:
		_recent_damage += amount
		if _stagger_window.is_stopped():
			_stagger_window.start()
		if _recent_damage >= stagger_threshold and _stagger_cooldown.is_stopped() \
				and not (from >= 0 and from == _reel_id) and _can_stagger():
			_stagger()
	if not dead:
		_react(&"hurt", 0.45 if big else 0.22)
	damaged.emit(amount, at, dir, big)


func counter(id: int, at: Vector2) -> void:
	var u: Variant = get(&"uncounterable")
	if u is Array and StringName(_attack.current_animation) in u:
		return
	var cut: bool = id == _cut[0] and _cut[1] == Engine.get_process_frames()
	if dead or id < 0 or not (id == live_attack or cut) or not _can_stagger():
		return
	var swap: Node2D = null
	if cut:
		if u is Array and _cut[2] in u:
			return
		_cut = [-1, -1, &""]
		_stagger_cooldown.stop()
		if is_instance_valid(_stagger_popup) and not _stagger_popup.is_queued_for_deletion():
			swap = _stagger_popup
		_stagger_popup = null
	_interrupt()
	_attack.speed_scale = 1.0
	_attack.play(&"countered" if _attack.has_animation(&"countered") else &"stagger")
	_reel_id = id
	if swap:
		swap.retally("COUNTERED!", true, COUNTER_COLOR)
		_place(swap, true, CALLOUT_ROW)
	else:
		_callout("COUNTERED!")
	_react(&"dizzy", 0.9)
	Juice.hitstop(0.1)
	_hit_react.impact_frame(1.0 / 60.0)
	var ring: Node2D = Juice.spawn(RING, at)
	if ring:
		ring.modulate = COUNTER_COLOR
		ring.scale = Vector2(2, 2)
		ring.z_index = -1
	if is_instance_valid(_player):
		Juice.kick(_player.global_position.direction_to(_center()), 4.0)
	Juice.slowmo(0.2, 0.6, 0.12)
	sfx("Counter")
	countered.emit(at)


func _callout(text: String) -> Node2D:
	return word(text, COUNTER_COLOR, true, 0.45, CALLOUT_ROW)


func word(text: String, color: Color, big := false, life := -1.0, row := 0.0) -> Node2D:
	var p := Juice.popup(text, _center(), color, big, life)
	if p:
		_place(p, big, row)
	return p


func _place(p: Node2D, big: bool, row: float) -> void:
	var c := _center()
	var w := (p.get_node(^"Pivot/Label") as Label).get_minimum_size().x
	var top := Juice.POPUP_TOP + (Juice.POPUP_BIG_REACH if big else Juice.POPUP_REACH)
	var me := _player.global_position if is_instance_valid(_player) else Vector2(160, 140)
	var off := _half() + 6.0 + w * 0.5
	var spots: Array[Vector2] = []
	for side: float in ([-1.0, 1.0] if me.x > c.x else [1.0, -1.0]):
		var x := c.x + side * off
		if x - w * 0.5 >= WORD_X.x and x + w * 0.5 <= WORD_X.y:
			spots.append(Vector2(x, maxf(c.y + row, top)))
	spots.append(Vector2(clampf(c.x, WORD_X.x + w * 0.5, WORD_X.y - w * 0.5), minf(maxf(c.y + _half() + 12.0 + row, top), 168.0)))
	var best := spots[0]
	var far := -INF
	for at in spots:
		var box := Rect2(at.x - w * 0.5, at.y - 18.0, w, 22.0)
		var gap := Vector2(maxf(maxf(box.position.x - me.x, me.x - box.end.x), 0.0),
			maxf(maxf(box.position.y - me.y, me.y - box.end.y), 0.0)).length()
		if gap >= Juice.POPUP_CLEAR:
			best = at
			break
		if gap > far:
			far = gap
			best = at
	p.position = best.round()
	_words = _words.filter(func(e: Array) -> bool: return is_instance_valid(e[0]) and e[0] != p)
	_words.append([p, p.position.x - roundf(c.x), w * 0.5])


func _ride_words() -> void:
	if _words.is_empty():
		return
	var cx := roundf(_center().x)
	for e: Array in _words:
		if is_instance_valid(e[0]):
			e[0].position.x = clampf(cx + e[1], WORD_X.x + e[2], WORD_X.y - e[2])
	_words = _words.filter(func(e: Array) -> bool: return is_instance_valid(e[0]))


func _can_stagger() -> bool:
	var a := String(_attack.current_animation)
	return not _flopping and a != "intro" and not a.begins_with("phase")


func _enter_phase(p: int) -> void:
	phase = p
	_interrupt()
	_flopping = false
	_move.play()
	shove_home(0.4)
	for b in _bullets.get_children():
		if b is Bullet and not b.reflected:
			b.pop()
	Juice.hitstop(0.15)
	Juice.flash(Color(1, 1, 1, 0.35), 0.12)
	Juice.shake(0.6)
	_phase_fresh = true
	Juice.zoom(0.12)
	if p - 2 < phase_names.size():
		get_tree().call_group(&"hud", &"banner", phase_names[p - 2])
	_aura.emitting = phase_aura
	if phase_aura and aura_seconds > 0.0:
		get_tree().create_timer(aura_seconds, false).timeout.connect(func() -> void:
			if phase == p:
				_aura.emitting = false)
	_react(&"rage", 0.5)
	phase_changed.emit(p)
	_on_phase(p)
	_attack.speed_scale = 1.0
	if _attack.has_animation("phase_%d" % p):
		_attack.play(StringName("phase_%d" % p))
	else:
		_on_attack_anim_animation_finished(&"")


func _on_stagger_window_timeout() -> void:
	_recent_damage = 0.0


func _stagger() -> void:
	_recent_damage = 0.0
	_stagger_cooldown.start()
	_cut = [live_attack, Engine.get_process_frames(), _attack.current_animation]
	_interrupt()
	_attack.speed_scale = 1.0
	_attack.play(&"stagger")
	_react(&"dizzy", 1.2)
	_stagger_popup = _callout("STAGGER!")
	if _dizzy:
		_dizzy.show()


func _interrupt() -> void:
	live_attack = -1
	_reel_id = -1
	_reach_want.clear()
	glow_off()
	_gap.stop()
	_dizzy_off()
	floor_clip_off()
	_on_interrupt()


func _dizzy_off() -> void:
	if _dizzy:
		_dizzy.hide()


func _die() -> void:
	dead = true
	_interrupt()
	_move.pause()
	for b in _bullets.get_children():
		b.pop()
	_attack.speed_scale = 1.0
	_attack.play(death_clip)
	_react(&"dead", 60.0)
	Juice.slowmo(1.4, 0.2)
	Juice.flash(Color(1, 1, 1, 0.4), 0.15)
	Juice.shake(0.7)
	sfx("Shout")
	killed.emit(_center())


func step_tween(obj: Object, prop: NodePath, to: Variant, time: float) -> Tween:
	var from: Variant = obj.get_indexed(prop)
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		var k := 1.0 if t >= time else smoothstep(0.0, 1.0, floorf(t / DRAW_STEP) * DRAW_STEP / time)
		obj.set_indexed(prop, lerp(from, to, k)), 0.0, time, maxf(time, 0.001))
	return tw


func tempo() -> float:
	return _attack.speed_scale


func _on_phase(_p: int) -> void:
	pass


func _on_interrupt() -> void:
	pass


func _route_time(ratio: float) -> float:
	var a := _move.get_animation(&"route")
	var best := 0.0
	var gap := INF
	var t := 0.0
	while t < a.length:
		var r: float = a.value_track_interpolate(0, t)
		var d := absf(r - ratio)
		d = minf(d, 1.0 - d)
		if d < gap:
			gap = d
			best = t
		t += 0.02
	return best


func _muzzle(kind := &"", at: Node2D = null, angle := NAN, skip := 0.0, wide := false) -> Node2D:
	var now: bool = _last_shot[2] == Engine.get_process_frames()
	if kind == &"" and now:
		kind = _last_shot[0]
	if is_nan(angle) and now:
		angle = _last_shot[1]
	var src := at if at else _mouth
	var look := Bullet.fx_for(kind)
	var m: Node2D = MUZZLE.instantiate()
	m.theme = look[0]
	m.tint = look[1]
	m.skip = skip
	m.wide = wide
	src.add_child(m)
	if is_nan(angle) and is_instance_valid(_player):
		angle = src.global_position.direction_to(_player.global_position).angle()
	if not is_nan(angle):
		m.global_rotation = angle
	return m


func glow(kind: String, seconds: float, at := "") -> Node2D:
	var src: Node2D = _mouth if at == "" else get_node(at)
	var m: Node2D = MUZZLE.instantiate()
	m.tint = Bullet.fx_for(StringName(kind))[1]
	m.hold(seconds / tempo())
	src.add_child(m)
	_glows.append(m)
	return m


func glow_off() -> void:
	for m in _glows:
		if is_instance_valid(m):
			m.fade()
	_glows.clear()


func _dust_ring(_n: int) -> void:
	var d: Node2D = DUST_RING.instantiate()
	d.position = Vector2(0, 26)
	d.scale = Vector2(2, 2)
	d.modulate = dust_ring_tint
	_body.add_child(d)
	var shadow := _body.get_node_or_null(^"Shadow") as CanvasItem
	if shadow:
		d.z_index = shadow.z_index
	_body.move_child(d, shadow.get_index() + 1 if shadow else 0)


func _extra() -> int:
	return (phase - 1) + tier


func _angle_to_player() -> float:
	return _mouth.global_position.direction_to(_player.global_position).angle()


func _shoot(kind: StringName, angle: float, speed: float, from := Vector2.INF, mods := {}) -> Bullet:
	var scene: PackedScene = projectiles.get(kind, BULLET)
	var b: Bullet = scene.instantiate()
	b.kind = kind
	b.attack_id = live_attack
	for k: String in mods:
		b.set(k, mods[k])
	b.position = _mouth.global_position if from == Vector2.INF else from
	if launch_height > 0.0 and from == Vector2.INF:
		b.position.y += launch_height
		b.height = launch_height
		b.height_fall = launch_fall
	b.velocity = Vector2.from_angle(angle) * speed * (1.0 + 0.1 * (phase - 1)) * (1.0 + 0.08 * tier)
	_bullets.add_child(b)
	_last_shot = [kind, angle, Engine.get_process_frames()]
	return b


static func hurtbox_for(tree: SceneTree, from: Vector2, dir := Vector2.ZERO) -> Node2D:
	var best: Node2D = null
	var score := INF
	for h: Node in tree.get_nodes_in_group(&"boss_hurtbox"):
		var n := h as Node2D
		if not n or (n.owner is Boss and (n.owner as Boss).dead):
			continue
		var to := n.global_position - from
		var s := to.length()
		if dir != Vector2.ZERO:
			s = absf(dir.angle_to(to)) * 400.0 + s
		if s < score:
			score = s
			best = n
	if best == null:
		best = tree.get_first_node_in_group(&"boss_hurtbox") as Node2D
	return best


static func live_of(n: Node) -> int:
	while n:
		if n is Boss:
			return (n as Boss).live_attack
		n = n.get_parent()
	return last_attack
