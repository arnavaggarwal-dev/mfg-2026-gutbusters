extends Area2D

const FLOOR := Rect2(12, 22, 296, 150)
const STEP_DEG := 4.0
const BORN := 0.12

@export var bits: Texture2D
@export var bit_frames := 3
@export var spacing := 34.0
@export var speed := 62.0
@export var reach := 170.0
@export var start_radius := 10.0
@export var gap_deg := 0.0
@export var y_ratio := 0.6
@export var edge_color := Color("181425")
@export var body_color := Color("63c74d")
@export var crest_color := Color("fee761")

var gap_at := 0.0
var radius := 0.0
var _gap_p := 0.0
var _gap_w := 0.0

var _live := false
var _t := 0.0
var _spin := randf()

@onready var _shape: CollisionShape2D = $Shape
@onready var _band: Polygon2D = $Band
@onready var _mat: ShaderMaterial = _band.material


func _ready() -> void:
	_shape.shape = _shape.shape.duplicate()
	var r := reach + 8.0
	_band.polygon = PackedVector2Array([Vector2(-r, -r), Vector2(r, -r), Vector2(r, r), Vector2(-r, r)])
	_band.hide()
	_mat.set_shader_parameter(&"edge_color", edge_color)
	_mat.set_shader_parameter(&"body_color", body_color)
	_mat.set_shader_parameter(&"crest_color", crest_color)
	_mat.set_shader_parameter(&"gap_deg", gap_deg)
	_mat.set_shader_parameter(&"floor_rect", Vector4(FLOOR.position.x, FLOOR.position.y, FLOOR.size.x, FLOOR.size.y))


func _physics_process(delta: float) -> void:
	if not _live:
		return
	_t += delta
	radius += speed * delta
	if radius >= reach:
		queue_free()
		return
	modulate.a = clampf((reach - radius) / 20.0, 0.0, 1.0)
	var segments := PackedVector2Array()
	if modulate.a > 0.5:
		var n := _steps()
		for i in n:
			if not _in_gap(TAU * i / n) and not _in_gap(TAU * (i + 1) / n):
				segments.append(_at(i, n, radius))
				segments.append(_at(i + 1, n, radius))
	(_shape.shape as ConcavePolygonShape2D).segments = segments
	_draw_band()
	queue_redraw()


func _draw_band() -> void:
	_mat.set_shader_parameter(&"center", global_position)
	_mat.set_shader_parameter(&"radius", radius)
	_mat.set_shader_parameter(&"t", _t)
	_mat.set_shader_parameter(&"born", clampf(_t / BORN, 0.15, 1.0))


func launch() -> void:
	_live = true
	radius = start_radius
	_gap_p = atan2(sin(gap_at) / y_ratio, cos(gap_at))
	var stretch := sqrt(pow(sin(_gap_p), 2) + pow(y_ratio * cos(_gap_p), 2))
	_gap_w = deg_to_rad(gap_deg) / maxf(stretch, 0.3)
	_mat.set_shader_parameter(&"gap_at", _gap_p)
	_mat.set_shader_parameter(&"gap_deg", rad_to_deg(_gap_w))
	_mat.set_shader_parameter(&"y_ratio", y_ratio)
	_band.show()
	_draw_band()


func fizzle() -> void:
	set_physics_process(false)
	_shape.set_deferred(&"disabled", true)
	var t := create_tween()
	t.tween_property(self, ^"modulate:a", 0.0, 0.2)
	t.tween_callback(queue_free)


func _draw() -> void:
	if not _live:
		return
	_draw_bits()


func _draw_bits() -> void:
	if not bits:
		return
	var cell := Vector2(bits.get_width() / float(bit_frames), bits.get_height())
	var n := maxi(roundi(TAU * radius / spacing), 5)
	for k in n:
		var a := TAU * (k + _spin + 0.35 * sin(k * 2.7)) / n
		if _in_gap(a):
			continue
		var p := Vector2.from_angle(a) * (radius + sin(_t * 8.0 + k * 1.7)) * Vector2(1.0, y_ratio)
		if not FLOOR.has_point(global_position + p):
			continue
		var f := (k * 7 + roundi(_spin * 5.0)) % bit_frames
		draw_texture_rect_region(bits, Rect2((p - cell * 0.5).round(), cell), Rect2(cell.x * f, 0, cell.x, cell.y))


func _steps() -> int:
	return roundi(360.0 / STEP_DEG)


func _at(i: int, n: int, r: float) -> Vector2:
	return Vector2.from_angle(TAU * i / n) * r * Vector2(1.0, y_ratio)


func _in_gap(a: float) -> bool:
	return gap_deg > 0.0 and absf(angle_difference(a, _gap_p)) < _gap_w * 0.5
