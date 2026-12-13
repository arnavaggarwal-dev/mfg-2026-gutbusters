class_name Beam
extends Node2D

signal faded(beam: Beam)

const FIRE_TIME := 0.6

var sweep := 0.0
var tempo := 1.0
var anchor: Node2D
var attack_id := -1
var spent := false
var _firing := false

@onready var _anim: AnimationPlayer = $Anim


func _ready() -> void:
	_anim.speed_scale = tempo
	$Ray/Fumes.speed_scale = tempo


func _process(delta: float) -> void:
	if is_instance_valid(anchor):
		global_position = anchor.global_position
	if _firing:
		rotation += deg_to_rad(sweep) * delta * _anim.speed_scale


func fire() -> void:
	_firing = true
	Juice.shake(0.25)
	Juice.sfx(&"Zap")


func stop() -> void:
	_firing = false
	spent = true
	faded.emit(self)


func cut() -> void:
	remove_from_group(&"stink_beam")
	if spent:
		return
	_firing = false
	spent = true
	$Hit/Shape.set_deferred(&"disabled", true)
	_anim.speed_scale = 1.0
	_anim.play(&"cut")
