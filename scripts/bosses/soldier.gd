extends Bullet

const MUZZLE := preload("res://scenes/fx/muzzle.tscn")
const SKIN_DUST := Color("e4a672")

var stomp_radius := 7.0
var tempo := 1.0
var _risen := false
var _out := false


func _ready() -> void:
	super()
	add_to_group(&"stompable")
	reflectable = false
	_sprite.play(&"soldier_rise")
	_sprite.speed_scale = tempo
	$RiseTimer.start(0.35 / tempo)


func _on_rise_timer_timeout() -> void:
	if _out or reflected:
		return
	_risen = true
	reflectable = true
	$Shape.set_deferred(&"disabled", false)
	_sprite.play(&"soldier")


func march(step: Vector2, time: float) -> void:
	if not _risen or _out or reflected:
		return
	velocity = step / time
	reflectable = false
	_sprite.flip_h = step.x < 0.0
	_sprite.play(&"soldier_step")
	$StepTimer.start(time)
	var hop := $Step as AnimationPlayer
	hop.speed_scale = 0.2 / time
	hop.stop()
	hop.play(&"step")
	var layer := get_tree().get_first_node_in_group(&"trails_layer")
	if layer:
		var m: Node2D = MUZZLE.instantiate()
		m.theme = &"dust"
		m.tint = SKIN_DUST
		m.skip = 0.18
		m.z_index = -4
		layer.add_child(m)
		m.global_position = (global_position + Vector2(-signf(step.x) * 4.0, 4.0)).round()
		m.global_rotation = PI if step.x > 0.0 else 0.0


func _on_step_timer_timeout() -> void:
	if _out or reflected:
		return
	velocity = Vector2.ZERO
	if _base.x < 16.0 or _base.x > 304.0:
		fall_out()
		return
	reflectable = true
	_sprite.play(&"soldier")


func can_stomp(_power: float) -> bool:
	return _risen and not _out and not reflected


func fall_out() -> void:
	if _out:
		return
	_out = true
	reflected = true
	reflectable = false
	velocity = Vector2.ZERO
	$StepTimer.stop()
	$Shape.set_deferred(&"disabled", true)
	_sprite.play(&"soldier_squish")
	$OutTimer.start(0.2)
