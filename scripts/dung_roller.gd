class_name DungRoller
extends Node2D

signal shoved(roller: DungRoller)

const RADIUS := 10.0
const HALF_RADIUS := 7.0
const FRICTION := 55.0
const STOP := 6.0
const HARM := 40.0
const BANK := 0.85
const MAX := 220.0
const GRACE := 0.25
const WALLS := Rect2(12, 22, 296, 150)
const SQUASH := [&"nugget", &"grit", &"clod", &"pebble", &"pin"]
const WAKE := 150.0
const BANK_SHAKE := 0.18
const BANK_KICK := 1.5
const DUST_TINT := Color("c28569")
const MUZZLE := preload("res://scenes/fx/muzzle.tscn")
const UNDER := -5

@export var whole: Texture2D
@export var half_tex: Texture2D
@export var half := false:
	set(v):
		half = v
		if is_node_ready():
			_set_look()

var velocity := Vector2.ZERO
var mine := false
var attack_id := -1
var grace := 0.0
var boss_cooldown := 0.0
var rail: PackedVector2Array = []
var rail_speed := 0.0
var rail_wait := 0.0
var _roll := 0.0
var _dir := 1.0
var _last := Vector2.ZERO
var _nudge: Tween
var jolt := 0.0
var _jolt_dir := Vector2.ZERO
var _shiver := Vector2.ZERO
var _tremble := 0.0

@onready var _sprite: Sprite2D = $Sprite
@onready var _spray: CPUParticles2D = $Spray
@onready var _hit: Area2D = $Hit
@onready var _hit_shape: CollisionShape2D = $Hit/Shape
@onready var _wake: CPUParticles2D = $Wake
@onready var _anim: AnimationPlayer = $Anim


func _ready() -> void:
	_set_look()


func _set_look() -> void:
	_sprite.texture = half_tex if half else whole
	_sprite.hframes = 4 if half else 8
	_sprite.frame = 0
	(_hit_shape.shape as CircleShape2D).radius = radius() - 1.0
	$Shadow.scale = Vector2(0.35, 0.4) if half else Vector2(0.5, 0.5)


func radius() -> float:
	return HALF_RADIUS if half else RADIUS


func speed() -> float:
	return velocity.length()


func on_rail() -> bool:
	return not rail.is_empty()


func harmful() -> bool:
	return visible and not mine and grace <= 0.0 and speed() >= HARM


func kick(v: Vector2, id: int) -> void:
	rail = []
	velocity = v.limit_length(MAX)
	mine = false
	attack_id = id
	grace = GRACE
	_kill_nudge()
	Juice.sfx(&"Whirr")


func tooted(dir: Vector2, charge: float) -> int:
	if not visible:
		return 0
	rail = []
	rail_wait = 0.0
	velocity = dir.normalized() * lerpf(110.0, 210.0, clampf(charge, 0.0, 1.0))
	mine = true
	grace = GRACE
	_kill_nudge()
	Juice.sfx(&"Whoosh")
	Juice.shake(0.12)
	shoved.emit(self)
	return 1


func trap() -> void:
	velocity = Vector2.ZERO
	rail = []
	mine = false


func nudge(offset: Vector2, time := 0.08) -> void:
	_kill_nudge()
	velocity = Vector2.ZERO
	var to := (global_position + offset).clamp(Bullet.BOUNDS.position + Vector2.ONE * radius(),
		Bullet.BOUNDS.end - Vector2.ONE * radius())
	_nudge = create_tween()
	_nudge.tween_property(self, ^"global_position", to, time).set_trans(Tween.TRANS_SINE)


func tremble(seconds: float) -> void:
	_tremble = seconds


func smack(toward: Vector2) -> void:
	_jolt(global_position.direction_to(toward), &"smack")


func _jolt(dir: Vector2, clip: StringName) -> void:
	_jolt_dir = dir
	_anim.stop()
	_anim.play(clip)
	_anim.advance(0.0)


func _process(_delta: float) -> void:
	_sprite.position = _shiver + (_jolt_dir * jolt).round()


func _kill_nudge() -> void:
	if _nudge:
		_nudge.kill()
		_nudge = null


func _physics_process(delta: float) -> void:
	if not visible:
		_set_harm(false)
		return
	grace = maxf(grace - delta, 0.0)
	boss_cooldown = maxf(boss_cooldown - delta, 0.0)
	_tremble = maxf(_tremble - delta, 0.0)
	_shiver = Vector2(signf(sin(Time.get_ticks_msec() * 0.06)), 0.0) if _tremble > 0.0 else Vector2.ZERO
	if on_rail():
		_ride(delta)
	elif velocity != Vector2.ZERO:
		var s := maxf(speed() - FRICTION * delta, 0.0)
		velocity = velocity.normalized() * s if s >= STOP else Vector2.ZERO
		if velocity == Vector2.ZERO:
			mine = false
		global_position += velocity * delta
		_bank(BANK)
	var step := global_position - _last
	_last = global_position
	if step.length() < 40.0:
		_dir = -1.0 if step.x < -0.01 else (1.0 if step.x > 0.01 else _dir)
		_roll += step.length() * _dir
	_sprite.flip_h = half and _dir < 0.0
	var per := TAU * radius() / float(_sprite.hframes)
	_sprite.frame = posmod(int(_roll / per), _sprite.hframes)
	var fast := speed() >= HARM
	_spray.emitting = fast
	_wake.emitting = harmful() and speed() >= WAKE
	if fast:
		_spray.direction = -velocity.normalized() + Vector2(0, -0.4)
		_wake.direction = -velocity.normalized()
		_squash()
	_set_harm(harmful())


func _set_harm(on: bool) -> void:
	if _hit.monitorable != on:
		_hit.set_deferred(&"monitorable", on)
		_hit_shape.set_deferred(&"disabled", not on)


func _bank(keep: float) -> void:
	var lo := Bullet.BOUNDS.position + Vector2.ONE * radius()
	var hi := Bullet.BOUNDS.end - Vector2.ONE * radius()
	var p := global_position
	var hit := false
	var normal := Vector2.ZERO
	var was := speed()
	if (p.x < lo.x and velocity.x < 0.0) or (p.x > hi.x and velocity.x > 0.0):
		velocity.x = -velocity.x
		normal.x = signf(velocity.x)
		hit = true
	if (p.y < lo.y and velocity.y < 0.0) or (p.y > hi.y and velocity.y > 0.0):
		velocity.y = -velocity.y
		normal.y = signf(velocity.y)
		hit = true
	if hit:
		velocity *= keep
		Juice.sfx(&"Thud")
		_banked(normal.normalized(), was)


func _banked(normal: Vector2, at_speed: float) -> void:
	if at_speed < HARM or normal == Vector2.ZERO:
		return
	var trails := get_tree().get_first_node_in_group(&"trails_layer")
	if trails:
		var m: Node2D = MUZZLE.instantiate()
		m.theme = &"dust"
		m.tint = DUST_TINT
		m.z_index = UNDER
		m.position = (global_position - normal * radius()).round()
		trails.add_child(m)
		m.global_rotation = normal.angle()
	Juice.shake(clampf(at_speed / MAX, 0.0, 1.0) * BANK_SHAKE * (0.5 if half else 1.0))
	if mine:
		Juice.kick(normal, BANK_KICK)
	_jolt(-normal, &"bank")


func _wall_normal(at: Vector2) -> Vector2:
	var lo := Bullet.BOUNDS.position + Vector2.ONE * radius()
	var hi := Bullet.BOUNDS.end - Vector2.ONE * radius()
	var best := 3.0
	var n := Vector2.ZERO
	for e: Array in [[at.x - lo.x, Vector2.RIGHT], [hi.x - at.x, Vector2.LEFT], [at.y - lo.y, Vector2.DOWN],
			[hi.y - at.y, Vector2.UP]]:
		if e[0] < best:
			best = e[0]
			n = e[1]
	return n


func _ride(delta: float) -> float:
	if rail_wait > 0.0:
		rail_wait -= delta
		velocity = Vector2.ZERO
		_shiver = Vector2(randf_range(-0.6, 0.6), 0).round()
		return 0.0
	var left := rail_speed * delta
	var moved := 0.0
	while left > 0.0 and not rail.is_empty():
		var to := rail[0]
		var d := global_position.distance_to(to)
		velocity = global_position.direction_to(to) * rail_speed if d > 0.01 else velocity
		if d <= left:
			global_position = to
			left -= d
			moved += d
			rail.remove_at(0)
			if not rail.is_empty():
				Juice.sfx(&"Thud")
				_banked(_wall_normal(to), rail_speed)
			else:
				velocity = Vector2.ZERO
		else:
			global_position += global_position.direction_to(to) * left
			moved += left
			left = 0.0
	return moved


func _squash() -> void:
	var layer := get_tree().get_first_node_in_group(&"bullets_layer")
	if not layer:
		return
	for b in layer.get_children():
		if b is Bullet and not b.reflected and b.kind in SQUASH and not b.is_queued_for_deletion() \
				and b.velocity != Vector2.ZERO \
				and b.global_position.distance_to(global_position) <= radius() + 3.0:
			b.pop()
			Juice.sfx(&"Splat")
