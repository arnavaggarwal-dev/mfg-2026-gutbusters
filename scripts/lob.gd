class_name Lob
extends Node2D

signal landed(at: Vector2)

const DUST := preload("res://scenes/fx/dust_ring.tscn")
const SKIP_TIME: Array[float] = [0.42, 0.32]
const SKIP_HEIGHT: Array[float] = [26.0, 14.0]

var kind := &"meatball"
var from := Vector2.ZERO
var flight := 0.9
var height := 35.0
var lift := 0.0
var size := 1.0
var hops := PackedVector2Array()
var attack_id := -1

var _t := 0.0
var _arc := 0
var _landed := false

@onready var _sprite: AnimatedSprite2D = $Sprite
@onready var _shadow: Node2D = $Shadow
@onready var _hit: Node2D = $Hit


func _ready() -> void:
	_sprite.play(kind if _sprite.sprite_frames.has_animation(kind) else &"meatball")
	_sprite.scale = Vector2.ONE * size
	hops.resize(mini(hops.size(), SKIP_TIME.size()))
	_hit.global_position = global_position
	_update()


func _physics_process(delta: float) -> void:
	if _landed:
		return
	_t += delta / (flight if _arc == 0 else SKIP_TIME[_arc - 1])
	if _t < 1.0:
		_update()
		return
	_hit.global_position = global_position
	Juice.spawn(DUST, global_position, &"trails_layer")
	if _arc < hops.size():
		from = global_position
		global_position = hops[_arc]
		_arc += 1
		_t = 0.0
		_update()
		$Anim.play(&"bounce")
		Juice.sfx(&"Boing")
		return
	_landed = true
	_sprite.position = Vector2.ZERO
	_shadow.position = Vector2.ZERO
	$Anim.play(&"land")


func _update() -> void:
	var lob := _arc == 0
	var u := 1.0 - pow(1.0 - _t, 3.0) if lob else _t
	var ground := (from - global_position).lerp(Vector2.ZERO, u)
	var up := height * 6.75 * _t * (1.0 - _t) * (1.0 - _t) + lift * (1.0 - u) if lob \
		else SKIP_HEIGHT[_arc - 1] * 4.0 * _t * (1.0 - _t)
	var near := 1.0 - minf(up / 70.0, 1.0)
	_shadow.position = ground
	_shadow.scale = Vector2(0.4, 0.6) * lerpf(0.45, 1.0, near) * size
	_shadow.modulate.a = lerpf(0.45, 0.75, near)
	_sprite.position = ground + Vector2(0, -up)


func land() -> void:
	Juice.shake(0.15)
	Juice.sfx(&"Thud")
	landed.emit(global_position)


func fizzle() -> void:
	if not is_in_group(&"chef_hazard"):
		return
	remove_from_group(&"chef_hazard")
	_landed = true
	$Hit/Shape.set_deferred(&"disabled", true)
	$Splash.position = _sprite.position
	$Anim.play(&"fizzle")
