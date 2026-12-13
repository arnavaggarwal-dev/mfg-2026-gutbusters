extends Node2D

const COAST := 0.08

var _theme := &"dust"
var _velocity := Vector2.ZERO


func setup(b: Node2D, theme: StringName, tint: Color) -> void:
	position = b.global_position
	scale = b.global_scale
	z_index = b.z_index
	modulate = b.modulate
	var src := b.get_node_or_null(^"Sprite") as AnimatedSprite2D
	var g: AnimatedSprite2D = $Squash/Ghost
	if src:
		g.sprite_frames = src.sprite_frames
		g.animation = src.animation
		g.frame = src.frame
		g.position = src.position
		g.rotation = src.rotation
		g.offset = src.offset
		g.flip_h = src.flip_h
		g.flip_v = src.flip_v
		g.modulate = src.modulate
	$Glow.modulate = tint
	$Puff.modulate = Color.WHITE if theme == &"fire" else tint
	$Drops.color = tint
	var v: Variant = b.get(&"velocity")
	_velocity = v if v is Vector2 else Vector2.ZERO
	_theme = theme


func _ready() -> void:
	create_tween().tween_property(self, ^"position", position + _velocity * COAST, 0.25) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	($Anim as AnimationPlayer).play(_theme)
