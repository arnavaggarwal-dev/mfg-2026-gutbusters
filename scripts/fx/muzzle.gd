extends Node2D

@export var theme := &"dust"
@export var tint := Color.WHITE
@export var skip := 0.0
@export var wide := false

var _hold := 0.0
var _was := 1.0

@onready var _anim: AnimationPlayer = $Anim


func _ready() -> void:
	$Glow.modulate = tint
	$Puff.modulate = Color.WHITE if theme == &"fire" else tint
	$Drops.color = tint
	_snap_glow.call_deferred()
	if theme != &"glow":
		var wide_clip := StringName(theme + "_wide")
		_anim.play(wide_clip if wide and _anim.has_animation(wide_clip) else theme)
		_anim.advance(skip)
		return
	_anim.play(&"glow_in")
	_anim.queue(&"glow")
	_anim.advance(0.0)
	if _hold > 0.0:
		$Hold.start(_hold)


func _process(delta: float) -> void:
	var real := 1.0 / maxf(maxf(Engine.time_scale, _was), 0.001)
	_was = Engine.time_scale
	_anim.advance(minf(delta * real, 0.1))
	$Sparks.speed_scale = real
	$Drops.speed_scale = real
	_snap_glow()


func _snap_glow() -> void:
	$Glow.global_transform = Transform2D(0.0, global_position.round())


func hold(seconds: float) -> void:
	theme = &"glow"
	_hold = seconds


func fade() -> void:
	if is_inside_tree():
		_anim.play(&"glow_out")
