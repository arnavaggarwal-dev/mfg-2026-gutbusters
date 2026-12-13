extends Area2D

const HELD := preload("res://scripts/overlord_held.gd")

var side := &"top"
var rect := Rect2()
var goal := Rect2()
var sliding := false
var _frame := 0
var _tween: Tween
var _want: Variant = null
var _roll := false
var _drawn := DisplayServer.get_name() != "headless"

@onready var _shape: CollisionShape2D = $Shape
@onready var _snow: Sprite2D = $Snow
@onready var _edge: Sprite2D = $Edge


func _ready() -> void:
	goal = rect
	set_rect(rect)
	if _drawn:
		RenderingServer.frame_pre_draw.connect(_on_draw)


func _put(r: Rect2) -> void:
	if _drawn:
		_want = r
	else:
		set_rect(r)


func _on_draw() -> void:
	var c := HELD.clock
	if not is_inside_tree() or not (c.ticked if is_instance_valid(c) else Engine.get_process_frames() % 5 == 0):
		return
	if _roll:
		_roll = false
		_frame = (_frame + 1) % 4
	if _want != null:
		set_rect(_want)
		_want = null
	else:
		_snow.region_rect.position.x = 16 * _frame
		_edge.region_rect.position.x = 16 * _frame


func normal() -> Vector2:
	match side:
		&"top":
			return Vector2.DOWN
		&"bottom":
			return Vector2.UP
		&"left":
			return Vector2.RIGHT
	return Vector2.LEFT


func set_rect(r: Rect2) -> void:
	rect = r
	global_position = r.position
	var shape := _shape.shape as RectangleShape2D
	shape.size = r.size.max(Vector2(0.5, 0.5))
	_shape.position = r.size * 0.5
	_snow.region_rect = Rect2(16 * _frame, 0, maxf(r.size.x, 0.0), maxf(r.size.y, 0.0))
	_snow.visible = r.size.x >= 1.0 and r.size.y >= 1.0
	var horiz := side == &"top" or side == &"bottom"
	_edge.visible = _snow.visible
	if horiz:
		_edge.rotation = 0.0
		_edge.region_rect = Rect2(16 * _frame, 0, r.size.x, 2)
		_edge.position = Vector2(0, r.size.y - 2.0 if side == &"top" else 0.0)
	else:
		_edge.rotation = PI * 0.5
		_edge.region_rect = Rect2(16 * _frame, 0, r.size.y, 2)
		_edge.position = Vector2(r.size.x if side == &"left" else 2.0, 0.0)


func slide(to: Rect2, time: float) -> void:
	if _tween:
		_tween.kill()
	sliding = true
	goal = to
	var from := rect
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.tween_method(func(u: float) -> void:
		_put(Rect2(from.position.lerp(to.position, u), from.size.lerp(to.size, u)).abs()),
		0.0, 1.0, maxf(time, 0.01)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(func() -> void:
		_put(to)
		sliding = false
		_swallow())


func _swallow() -> void:
	var inside := rect.grow(-1.0)
	var layer := get_tree().get_first_node_in_group(&"bullets_layer")
	if not layer or inside.size.x <= 0.0 or inside.size.y <= 0.0:
		return
	for b in layer.get_children():
		if b.get(&"kind") == &"snow" and not b.reflected and not b.is_queued_for_deletion() 				and inside.has_point(b.global_position):
			b.pop()


func edge_point(rng: RandomNumberGenerator) -> Vector2:
	var r := rect
	match side:
		&"top":
			return Vector2(rng.randf_range(r.position.x + 4, r.end.x - 4), r.end.y)
		&"bottom":
			return Vector2(rng.randf_range(r.position.x + 4, r.end.x - 4), r.position.y)
		&"left":
			return Vector2(r.end.x, rng.randf_range(r.position.y + 4, r.end.y - 4))
	return Vector2(r.position.x, rng.randf_range(r.position.y + 4, r.end.y - 4))


func dissolve(time := 0.3) -> void:
	if _tween:
		_tween.kill()
	sliding = false
	set_deferred(&"monitorable", false)
	collision_layer = 0
	var tw := create_tween()
	tw.tween_property(self, ^"modulate:a", 0.0, time).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(self, ^"position:y", position.y + 3.0, time)
	tw.tween_callback(queue_free)


func _on_frames_timeout() -> void:
	if _drawn:
		_roll = true
		return
	_frame = (_frame + 1) % 4
	_snow.region_rect.position.x = 16 * _frame
	_edge.region_rect.position.x = 16 * _frame
