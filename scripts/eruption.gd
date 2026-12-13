class_name Eruption
extends Node2D

const BEAN := preload("res://scenes/bosses/gary/bean.tscn")

var burst_count := 3
var burst_speed := 50.0
var wait := 0.0
var burst_dir := Vector2.ZERO
var attack_id := -1


func _ready() -> void:
	if wait > 0.0:
		hide()
		$Wait.start(wait)
	else:
		_go()


func _go() -> void:
	show()
	$Anim.play(&"erupt")


func clank() -> void:
	Juice.sfx(&"Clank")


func burst() -> void:
	Juice.shake(0.12)
	Juice.sfx(&"Boom")
	var layer := get_tree().get_first_node_in_group(&"bullets_layer")
	if not layer:
		return
	var rng := Bullet.attack_rng(get_tree())
	var offset := rng.randf() * TAU
	for i in burst_count:
		var b: Bullet = BEAN.instantiate()
		b.kind = &"bean"
		b.attack_id = attack_id
		b.position = global_position + Vector2(0, -6)
		var a := offset + TAU * (i + rng.randf_range(-0.2, 0.2)) / burst_count
		if burst_dir != Vector2.ZERO:
			a = burst_dir.angle() + (0.0 if i % 2 == 0 else PI) + rng.randf_range(-0.25, 0.25)
		b.velocity = Vector2.from_angle(a) * burst_speed * rng.randf_range(0.85, 1.15)
		layer.add_child(b)


func fizzle() -> void:
	$Wait.stop()
	$Anim.pause()
	$Smoke.emitting = false
	$Hit/Shape.set_deferred(&"disabled", true)
	var t := create_tween()
	t.tween_property(self, ^"modulate:a", 0.0, 0.2)
	t.tween_callback(queue_free)
