class_name RollingPin
extends Node2D

const BOTTOM := 176.0
const OFF := 200.0
const MUZZLE := preload("res://scenes/fx/muzzle.tscn")
const FLOUR_XS: Array[float] = [-110.0, -66.0, -22.0, 22.0, 66.0, 110.0]
const FLOUR := Color("ead4aa")

@export var speed := 84.0
var back := false
var tempo := 1.0
var attack_id := -1
var _dir := 0.0
var _top := 0.0
var _off := false

@onready var _sprite: Sprite2D = $Grip/Sprite
@onready var _anim: AnimationPlayer = $Anim


func _ready() -> void:
	_top = position.y
	_anim.speed_scale = tempo
	_anim.play(&"warn")


func _physics_process(delta: float) -> void:
	if _dir == 0.0:
		return
	position.y += _dir * speed * tempo * delta
	_sprite.frame = posmod(int(position.y / 3.0), _sprite.hframes)
	if _off:
		if position.y >= OFF:
			queue_free()
	elif _dir > 0.0 and position.y >= BOTTOM:
		if back:
			_dir = 0.0
			_anim.play(&"turn")
		else:
			_off = true
			$Hit/Shape.set_deferred(&"disabled", true)
			remove_from_group(&"chef_hazard")
	elif _dir < 0.0 and position.y <= _top:
		fizzle()


func roll() -> void:
	_dir = 1.0
	Juice.shake(0.35)
	Juice.kick(Vector2.DOWN, 2.0)
	_flour()
	Juice.sfx(&"Thud")
	Juice.sfx(&"Whirr")


func and_back() -> void:
	Juice.shake(0.3)
	_flour()
	Juice.sfx(&"Thud")


func _flour() -> void:
	var layer := get_tree().get_first_node_in_group(&"trails_layer")
	if not layer:
		return
	var y: float = $Grip.global_position.y + 6.0
	for x in FLOUR_XS:
		var m: Node2D = MUZZLE.instantiate()
		m.theme = &"dust"
		m.tint = FLOUR
		m.wide = true
		m.skip = 0.05
		m.z_index = -1
		layer.add_child(m)
		m.global_position = Vector2(global_position.x + x, y).round()
		m.global_rotation = -PI / 2.0
	get_tree().call_group(&"arena", &"react", &"thud")


func roll_back() -> void:
	_dir = -1.0
	Juice.sfx(&"Whirr")


func fizzle() -> void:
	if not is_in_group(&"chef_hazard"):
		return
	remove_from_group(&"chef_hazard")
	_dir = 0.0
	$Hit/Shape.set_deferred(&"disabled", true)
	_anim.speed_scale = 1.0
	_anim.play(&"fizzle")
