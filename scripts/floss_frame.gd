class_name FlossFrame
extends Node2D

enum { FLY, LAND, LIE, YANK, WHIP }
const FLY_TIME := 1.1
const OPEN_TIME := 0.5
const LOB_HIGH := 44.0
const LAND_TIME := 0.15
const LIE_TIME := 1.05
const YANK_TIME := 0.8
const FOLDED := 10.0
const SPIN_FLY := 3.0
const SPIN_LIE := 1.0
const WHIP_SPIN := 12.0
const WHIP_DAMAGE := 10.0
const LIE_MAX := 3.0
const THUMP := 2
const TWANG := 12

var boss: Boss
var attack_id := -1
var target := Vector2.ZERO
var size_max := 64.0
var tempo := 1.0
var corners: Array = []

var state := FLY
var _t := 0.0
var _from := Vector2.ZERO
var _h0 := 0.0
var _centre := Vector2.ZERO
var _size := FOLDED
var _spin := 0.0
var _rate := SPIN_FLY
var _yank_from := Vector2.ZERO
var _yank_size := 0.0
var _lead: Variant
var _offsets: Array[Vector2] = []
var _whip := 0.0
var _released := false
var _over := false
var _thump := 0
var _twang := 0

@onready var _strands: Line2D = $Strands
@onready var _shadow: Line2D = $Shadow
@onready var _tether: Line2D = $Tether
@onready var _shapes: Array[CollisionShape2D] = [$Hit/Shape0, $Hit/Shape1, $Hit/Shape2, $Hit/Shape3]


func _ready() -> void:
	var ground := _ground_y()
	var at: Vector2 = corners[0].global_position
	_from = Vector2(at.x, ground)
	_h0 = ground - at.y
	_centre = _from
	for c in corners:
		c.collision_layer = 0
		c.reflectable = false
		(c.get_node(^"Sprite") as AnimatedSprite2D).pause()
	_physics_process(0.0)


func _ground_y() -> float:
	return boss.get_node(^"%Body").global_position.y + 26.0


func _physics_process(delta: float) -> void:
	if _over:
		return
	if state == WHIP:
		_cartwheel(delta)
		return
	_thump = maxi(_thump - 1, 0)
	_twang = maxi(_twang - 1, 0)
	for c in corners:
		if not _alive(c):
			fizzle()
			return
	for c in corners:
		if c.reflected:
			_start_whip(c)
			return
	_t += delta * tempo
	var h := 0.0
	match state:
		FLY:
			var k := minf(_t / FLY_TIME, 1.0)
			var u := 1.0 - pow(1.0 - k, 3.0)
			_centre = _from.lerp(target, u)
			h = LOB_HIGH * 6.75 * k * (1.0 - k) * (1.0 - k) + _h0 * (1.0 - u)
			_size = lerpf(FOLDED, size_max, minf(_t / OPEN_TIME, 1.0))
			_shadow.default_color.a = lerpf(0.15, 0.5, k)
			if k >= 1.0:
				_land()
		LAND:
			if _t >= LAND_TIME:
				_lie()
		LIE:
			_rate = lerpf(SPIN_FLY, SPIN_LIE, minf(_t / LIE_TIME, 1.0))
			if _t > LIE_MAX:
				fizzle()
				return
		YANK:
			var k := minf(_t / YANK_TIME, 1.0)
			var mouth := Vector2(boss._mouth.global_position.x, _ground_y())
			_centre = _yank_from.lerp(mouth, k * k)
			_size = lerpf(_yank_size, FOLDED, k)
			h = (_ground_y() - boss._mouth.global_position.y) * smoothstep(0.7, 1.0, k)
			var a := clampf((1.0 - k) / 0.2, 0.0, 1.0)
			for c in corners:
				c.modulate.a = a
			_strands.modulate.a = a
			if k >= 1.0:
				_gulp()
				return
	_spin += _rate * tempo * delta
	_lay(h)


func _lay(h: float) -> void:
	var g := PackedVector2Array()
	var up := PackedVector2Array()
	for i in 4:
		var p := _centre + Vector2(_size, _size).rotated(_spin + i * PI / 2.0) * 0.5
		g.append(p)
		up.append(p - Vector2(0, roundf(h)))
		corners[i].global_position = p
		(corners[i].get_node(^"Sprite") as Node2D).position.y = -roundf(h) + (1.0 if _thump > 0 else 0.0)
	_strands.points = _twanged(up) if _twang > 0 else up
	_shadow.points = g
	for i in 4:
		var s: SegmentShape2D = _shapes[i].shape
		s.a = g[i]
		s.b = g[(i + 1) % 4]
	_draw_tether(up)


func _twanged(up: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var k := 1.0 if int(_twang / 2.0) % 2 == 0 else -1.0
	for i in 4:
		var a := up[i]
		var b := up[(i + 1) % 4]
		out.append(a)
		out.append(((a + b) * 0.5 + (b - a).orthogonal().normalized() * k).round())
	return out


func _draw_tether(up: PackedVector2Array) -> void:
	if not _tether.visible or not is_instance_valid(boss):
		return
	var m: Vector2 = boss._mouth.global_position
	var best := up[0]
	for p in up:
		if p.distance_squared_to(m) < best.distance_squared_to(m):
			best = p
	_tether.points = PackedVector2Array([m, best])


func _land() -> void:
	state = LAND
	_t = 0.0
	for c in corners:
		c.collision_layer = 4
		c.reflectable = true
	for s in _shapes:
		s.disabled = false
	Juice.sfx(&"Thud")
	Juice.shake(0.35)
	Juice.kick(Vector2.DOWN, 2.0)
	_thump = THUMP
	_twang = TWANG
	for i in 4:
		var d := Vector2(_size, _size).rotated(_spin + i * PI / 2.0) * 0.5
		if boss.has_method(&"_puff_at"):
			boss.call(&"_puff_at", _centre + d, &"dust", Color("c0cbdc"), d.angle(), -1)
	if is_instance_valid(boss):
		boss.arena_react(&"thud")


func _lie() -> void:
	state = LIE
	_t = 0.0
	$Hit.add_to_group(&"ground_hazard")
	for c in corners:
		c.ground = true


func yank() -> void:
	if state != LAND and state != LIE:
		return
	if state == LAND:
		_lie()
	state = YANK
	_t = 0.0
	_yank_from = _centre
	_yank_size = _size


func _gulp() -> void:
	_over = true
	remove_from_group(&"chompers_hazard")
	for c in corners:
		if _alive(c):
			c.queue_free()
	queue_free()


func _start_whip(lead: Bullet) -> void:
	state = WHIP
	_lead = lead
	_offsets.clear()
	for c in corners:
		c.damage = WHIP_DAMAGE
		_offsets.append(c.global_position - lead.global_position)
		(c.get_node(^"Sprite") as Node2D).position.y = 0.0
		(c.get_node(^"Sprite") as AnimatedSprite2D).play()
		if c != lead:
			c.reflect(lead.velocity.normalized(), lead._perfect, lead._charge)
			c.homing = 0.0
	for s in _shapes:
		s.set_deferred(&"disabled", true)
	_tether.hide()
	_shadow.hide()
	Juice.sfx(&"Whoosh")


func _cartwheel(delta: float) -> void:
	var live: Array = []
	for c in corners:
		if _alive(c):
			live.append(c)
	if live.is_empty():
		_over = true
		queue_free()
		return
	if _alive(_lead):
		_whip += WHIP_SPIN * delta
		for i in 4:
			var c: Variant = corners[i]
			if c != _lead and _alive(c) and c.homing == 0.0:
				c.global_position = _lead.global_position + _offsets[i].rotated(_whip)
				c.velocity = _lead.velocity
	elif not _released:
		_released = true
		for c in live:
			c.homing = 900.0
	var pts := PackedVector2Array()
	for c in live:
		pts.append(c.global_position)
	_strands.points = pts
	for i in live.size() - 1:
		Bola.chop(get_tree(), live[i].global_position, live[i + 1].global_position, corners)


func fizzle() -> void:
	if _over or state == WHIP:
		return
	_over = true
	remove_from_group(&"chompers_hazard")
	for s in _shapes:
		s.set_deferred(&"disabled", true)
	for c in corners:
		if _alive(c) and not c.reflected:
			c.pop()
	$Anim.play(&"drop")


static func _alive(c: Variant) -> bool:
	return is_instance_valid(c) and not c.is_queued_for_deletion()
