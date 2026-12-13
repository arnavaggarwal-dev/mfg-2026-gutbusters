class_name Bullet
extends Area2D

const DEATH := preload("res://scenes/fx/bullet_death.tscn")
const EXPLOSION := preload("res://scenes/explosion.tscn")
const IMPACT := preload("res://scenes/fx/impact.tscn")
const REFLECT_DAMAGE := {
	&"ember": 12.0,
	&"flame": 6.0,
	&"snot": 8.0,
	&"pellet": 6.0,
	&"fireball": 40.0,
	&"drop": 8.0,
	&"sauce": 8.0,
	&"lint": 8.0,
	&"noodle": 6.0,
	&"meatball": 20.0,
	&"pizza": 16.0,
	&"tp": 14.0,
	&"bubble": 10.0,
}
const FLAMMABLE: Array[StringName] = [&"ember", &"flame", &"fireball"]
const ASSIST_DEG := 30.0
const ANIM_FALLBACK := {&"fireball": &"flame"}
const MAX_SPEED := 170.0
const BOUNDS := Rect2(12, 22, 296, 150)
const WALL := Rect2(8, 18, 304, 158)
const REFLECT_TINT := Color(0.6, 1.0, 0.55)
const PERFECT_TINT := Color(1.0, 1.0, 0.45)
const FX := {
	&"ember": [&"fire", Color("f77622")],
	&"flame": [&"fire", Color("f77622")],
	&"fireball": [&"fire", Color("f77622")],
	&"bean": [&"fire", Color("f77622")],
	&"chili": [&"fire", Color("e43b44")],
	&"snot": [&"wet", Color("63c74d")],
	&"booger": [&"wet", Color("63c74d")],
	&"glob": [&"wet", Color("63c74d")],
	&"drip": [&"wet", Color("63c74d")],
	&"bomb": [&"wet", Color("63c74d")],
	&"droplet": [&"wet", Color("63c74d")],
	&"drop": [&"wet", Color("0099db")],
	&"bubble": [&"wet", Color("2ce8f5")],
	&"sauce": [&"wet", Color("e43b44")],
	&"noodle": [&"wet", Color("ead4aa")],
	&"germ": [&"dust", Color("b55088")],
	&"puff": [&"dust", Color("63c74d")],
	&"lint": [&"dust", Color("8b9bb4")],
	&"lint_bomb": [&"dust", Color("8b9bb4")],
	&"toenail": [&"dust", Color("ead4aa")],
	&"tp": [&"dust", Color("ffffff")],
	&"duck": [&"dust", Color("feae34")],
	&"duck_l": [&"dust", Color("feae34")],
	&"pizza": [&"dust", Color("e4a672")],
	&"meatball": [&"dust", Color("b86f50")],
	&"chunk": [&"dust", Color("b86f50")],
	&"tooth": [&"dust", Color("ffffff")],
	&"molar": [&"dust", Color("ffffff")],
	&"chip": [&"dust", Color("ffffff")],
	&"spittle": [&"wet", Color("c0cbdc")],
	&"fly": [&"dust", Color("63c74d")],
	&"fly_leader": [&"dust", Color("0099db")],
	&"giant_fly": [&"dust", Color("63c74d")],
	&"spot": [&"wet", Color("733e39")],
	&"mush": [&"wet", Color("e4a672")],
	&"nugget": [&"dust", Color("ead4aa")],
	&"grit": [&"dust", Color("c28569")],
	&"clod": [&"dust", Color("b86f50")],
	&"pin": [&"dust", Color("ead4aa")],
	&"pebble": [&"dust", Color("e4a672")],
	&"bead": [&"wet", Color("ead4aa")],
	&"pus": [&"wet", Color("ead4aa")],
	&"blob": [&"wet", Color("ead4aa")],
	&"blackhead": [&"dust", Color("262b44")],
	&"soldier": [&"wet", Color("e43b44")],
	&"squirt": [&"wet", Color("ffffff")],
	&"geyser": [&"wet", Color("ffffff")],
	&"spitball": [&"wet", Color("c0cbdc")],
	&"pencil": [&"dust", Color("feae34")],
	&"eraser": [&"dust", Color("f6757a")],
	&"clip": [&"dust", Color("c0cbdc")],
	&"fleck": [&"wet", Color("63c74d")],
}
const FX_THEMES: Array[StringName] = [&"fire", &"wet", &"dust"]

@export var kind := &"ember"
@export var damage := 0.0
@export var explodes := false
@export var reflectable := true
@export var ground := false
@export var face_velocity := false
@export var reflect_speed := 230.0
@export var homing := 900.0
@export var trail := false
@export var fx_theme := &""
@export var fx_tint := Color(0, 0, 0, 0)
@export var born_in := &""
@export var wall_pop := true

var velocity := Vector2.ZERO
var flammable := true
var reflected := false
var attack_id := -1
var size := 1.0
static var mega := 1.0
var curve := 0.0
var accel := 0.0
var bounces := 0
var wave_amp := 0.0
var wave_hz := 0.0
var boomerang := 0.0
var seek_for := 0.0
var delay := 0.0
var spin := 0.0
var height := 0.0
var height_fall := 24.0
var split_after := 0.0
var split_count := 0
var split_kind := &""
var split_speed := 55.0
var split_depth := 1

var _perfect := false
var _charge := 0.0
var _speed := 0.0
var _spent := false
var _target: Node2D
var _player: Node2D
var _t := 0.0
var _base := Vector2.ZERO
var _pull_dir := Vector2.ZERO
var _left := false
var _was_in := false
var _launched_at := Vector2.ZERO
var _z := 0
var _sprite_y := 0.0

@onready var _sprite: AnimatedSprite2D = $Sprite


func _enter_tree() -> void:
	if is_node_ready():
		return
	var sprite: AnimatedSprite2D = $Sprite
	var frames := sprite.sprite_frames
	var anim: StringName = kind if frames.has_animation(kind) else ANIM_FALLBACK.get(kind, &"default")
	sprite.play(anim if frames.has_animation(anim) else sprite.animation)
	var born: StringName = born_in if born_in != &"" else _look()[0]
	($Birth as AnimationPlayer).autoplay = &"" if born == &"none" else born


func _ready() -> void:
	if attack_id < 0:
		attack_id = Boss.last_attack
	flammable = explodes or kind in FLAMMABLE
	scale = Vector2.ONE * size * mega * (2.0 if kind == &"fireball" else 1.0)
	if face_velocity and velocity != Vector2.ZERO:
		_sprite.rotation = velocity.angle()
	$Trail.emitting = trail
	_base = position
	_launched_at = position
	if height > 0.0:
		_sprite_y = _sprite.position.y
		_z = z_index
		z_index = -1
		_shadow(true)
		_lift()
	_player = get_tree().get_first_node_in_group(&"player")
	if boomerang > 0.0:
		_pull_dir = -velocity.normalized()


func _physics_process(delta: float) -> void:
	_t += delta
	if spin != 0.0:
		_sprite.rotation += spin * delta
	if reflected:
		if is_instance_valid(_target):
			var want := global_position.direction_to(_target.global_position) * _speed
			velocity = velocity.move_toward(want, homing * delta)
		position += velocity * delta
	elif _t >= delay:
		_fly(delta)
	if face_velocity and velocity != Vector2.ZERO:
		_sprite.rotation = velocity.angle()
	if height > 0.0:
		_lift()
	_wall_check()


func _lift() -> void:
	var k := 1.0 - minf(position.distance_to(_launched_at) / maxf(height_fall, 1.0), 1.0)
	if reflected:
		k = 0.0
	_sprite.position.y = _sprite_y - roundf(height * k / mega)
	if k <= 0.0:
		height = 0.0
		z_index = _z
		_shadow(false)


func _shadow(on: bool) -> void:
	var sh := get_node_or_null(^"Shadow") as CanvasItem
	if sh:
		sh.visible = on


func _wall_check() -> void:
	var at := global_position
	var inside := WALL.has_point(at)
	if _was_in and not inside and wall_pop and bounces <= 0 and boomerang <= 0.0:
		var edge := at.clamp(WALL.position, WALL.end)
		var back := edge - at
		if back.is_zero_approx():
			back = -velocity
		if velocity.dot(back) < 0.0:
			var spark: Node2D = Juice.spawn(IMPACT, edge.round())
			if spark:
				spark.aim(back.normalized(), fx_tint if fx_tint.a > 0.0 else _look()[1])
			pop()
	_was_in = inside


func _fly(delta: float) -> void:
	var flying := _t - delay
	if flying < seek_for and is_instance_valid(_player):
		var want := global_position.direction_to(_player.global_position) * velocity.length()
		velocity = velocity.move_toward(want, 220.0 * delta)
	if curve != 0.0:
		velocity = velocity.rotated(curve * delta)
	if accel != 0.0:
		velocity = velocity.normalized() * clampf(velocity.length() + accel * delta, 4.0, MAX_SPEED)
	if boomerang > 0.0:
		velocity += _pull_dir * boomerang * delta
	_base += velocity * delta
	if bounces > 0:
		_bounce()
	var offset := Vector2.ZERO
	if wave_amp != 0.0 and velocity != Vector2.ZERO:
		offset = velocity.orthogonal().normalized() * sin(flying * wave_hz * TAU) * wave_amp
	position = _base + offset
	if split_count > 0 and flying >= split_after:
		_split()


func _bounce() -> void:
	if _base.x < BOUNDS.position.x or _base.x > BOUNDS.end.x:
		velocity.x = -velocity.x
		bounces -= 1
	elif _base.y < BOUNDS.position.y or _base.y > BOUNDS.end.y:
		velocity.y = -velocity.y
		bounces -= 1
	else:
		return
	_base = _base.clamp(BOUNDS.position, BOUNDS.end)
	var birth: AnimationPlayer = $Birth
	if birth.is_playing() and birth.current_animation != &"bounce":
		birth.seek(birth.current_animation_length, true)
	birth.stop(true)
	birth.play(&"bounce")


func _split() -> void:
	var scene: PackedScene = load(scene_file_path)
	var offset := attack_rng(get_tree()).randf() * TAU
	for i in split_count:
		var b: Bullet = scene.instantiate()
		b.kind = split_kind
		b.attack_id = attack_id
		b.velocity = Vector2.from_angle(offset + TAU * i / split_count) * split_speed
		b.position = position
		if split_depth > 1:
			b.size = maxf(size * 0.7, 1.0)
			b.split_after = split_after * 0.8
			b.split_count = split_count
			b.split_kind = split_kind
			b.split_speed = split_speed
			b.split_depth = split_depth - 1
		get_parent().add_child.call_deferred(b)
	pop()


func reflect(dir: Vector2, perfect: bool, charge := 0.0) -> void:
	if reflected or not reflectable:
		return
	reflected = true
	_perfect = perfect
	_charge = clampf(charge, 0.0, 1.0)
	curve = 0.0
	accel = 0.0
	bounces = 0
	wave_amp = 0.0
	boomerang = 0.0
	seek_for = 0.0
	split_count = 0
	delay = 0.0
	_speed = reflect_speed * lerpf(1.0, 1.4, _charge)
	velocity = dir.normalized() * _speed
	var boss := Boss.hurtbox_for(get_tree(), global_position, dir)
	if boss and absf(dir.angle_to(boss.global_position - global_position)) <= deg_to_rad(ASSIST_DEG):
		_target = boss
	set_deferred(&"collision_layer", 0)
	set_deferred(&"collision_mask", 16)
	set_deferred(&"monitoring", true)
	modulate = PERFECT_TINT if perfect else REFLECT_TINT
	var t := get_node_or_null(^"Trail") as CPUParticles2D
	if t:
		t.emitting = true
	$Life.start(4.0)


func pop() -> void:
	if is_queued_for_deletion():
		return
	_leave_look()
	queue_free()


func _on_life_timeout() -> void:
	if $Life.timeout.is_connected(queue_free):
		_leave_look()


func _leave_look() -> void:
	var fx := _fx()
	if fx and not _left:
		_left = true
		var look := _look()
		var d: Node2D = DEATH.instantiate()
		d.setup(self, look[0], fx_tint if fx_tint.a > 0.0 else look[1])
		var t := get_node_or_null(^"Trail") as CPUParticles2D
		if t and t.emitting:
			t.emitting = false
			remove_child(t)
			d.add_child(t)
		fx.add_child.call_deferred(d)


static func attack_rng(tree: SceneTree) -> RandomNumberGenerator:
	var hurtbox := tree.get_first_node_in_group(&"boss_hurtbox")
	var boss := hurtbox.owner as Boss if hurtbox else null
	return boss.rng if boss else RandomNumberGenerator.new()


func _look() -> Array:
	return fx_for(kind if fx_theme == &"" else fx_theme)


static func fx_for(k: StringName) -> Array:
	if k in FX_THEMES:
		return [k, Color("f77622") if k == &"fire" else Color("c0cbdc")]
	return FX.get(k, [&"dust", Color("c0cbdc")])


func _on_area_entered(area: Area2D) -> void:
	if not reflected or _spent or not area.is_in_group(&"boss_hurtbox"):
		return
	_spent = true
	var base: float = damage if damage > 0.0 else REFLECT_DAMAGE.get(kind, 8.0)
	var dmg := base * size * lerpf(1.0, 2.0, _charge) * (2.0 if _perfect else 1.0)
	var boss := area.owner
	if flammable:
		var e: Explosion = EXPLOSION.instantiate()
		e.damage = dmg
		e.big = kind == &"fireball" or base >= 40.0
		e.dir = velocity.normalized()
		e.hit_big = _perfect or _charge >= 0.5
		e.attack_id = attack_id
		e.position = global_position
		_fx().add_child.call_deferred(e)
		queue_free()
	else:
		boss.take_damage(dmg, global_position, velocity.normalized(), _perfect or _charge >= 0.5)
		pop()
	if boss.has_method(&"counter"):
		boss.counter(attack_id, global_position)


func _on_screen_exited() -> void:
	if bounces <= 0 and boomerang <= 0.0:
		queue_free()


func _fx() -> Node:
	return get_tree().get_first_node_in_group(&"fx_layer")
