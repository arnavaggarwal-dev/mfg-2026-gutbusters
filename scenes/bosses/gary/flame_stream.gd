extends Node2D

const MAX := 12
const REACH := 52.0

@export var pilot := 0.0
@export var blue := 1.0
@export var flare := 1.0

var aim := -PI * 0.5
var _beans: Array = []
var _streaming := false
var _t := 0.0

@onready var _mats: Array[ShaderMaterial] = [$Glow.material, $Core.material]
@onready var _smoke: CPUParticles2D = %FlameSmoke
@onready var _sparks: CPUParticles2D = %FlameSparks


func _ready() -> void:
	for m in _mats:
		m.set_shader_parameter(&"reach", REACH)


func start() -> void:
	_streaming = true
	_beans.clear()


func add(bean: Node2D) -> void:
	_beans.push_front(bean)


func stop() -> void:
	_streaming = false


func _process(delta: float) -> void:
	var root := global_position
	_beans = _beans.filter(func(b: Variant) -> bool: return is_instance_valid(b) and b.is_inside_tree() \
		and not b.reflected)
	var pts := PackedVector3Array()
	var split := 0
	if pilot > 0.1:
		_t += delta
		var sway := 0.22 * sin(_t * 13.0) + 0.12 * sin(_t * 29.0)
		var tip := root + Vector2.from_angle(aim + sway) * pilot * (0.9 + 0.1 * sin(_t * 21.0))
		pts.append_array([Vector3(root.x, root.y, 0.0), Vector3(tip.x, tip.y, pilot)])
		split = 2
	var detached := 0.0
	var s_start := 0.0
	var at := root
	var s := 0.0
	if _streaming:
		pts.append(Vector3(root.x, root.y, 0.0))
	for b in _beans:
		var seen: Vector2 = (b.get_node(^"Sprite") as Node2D).global_position
		s += at.distance_to(seen)
		at = seen
		if s > REACH + 6.0 or pts.size() >= MAX:
			break
		if pts.size() == split:
			detached = 1.0
			s_start = s
		pts.append(Vector3(at.x, at.y, s))
	var count := pts.size()
	while pts.size() < MAX:
		pts.append(Vector3.ZERO)
	for m in _mats:
		m.set_shader_parameter(&"pts", pts)
		m.set_shader_parameter(&"count", count)
		m.set_shader_parameter(&"split", split)
		m.set_shader_parameter(&"pilot_len", pilot)
		m.set_shader_parameter(&"root_r", 2.5 * flare)
		m.set_shader_parameter(&"body_r", 4.5 * flare)
		m.set_shader_parameter(&"detached", detached)
		m.set_shader_parameter(&"s_start", s_start)
		m.set_shader_parameter(&"blue", blue)
	visible = count > 0
	_emit(pts.slice(split, count))


func _emit(pts: PackedVector3Array) -> void:
	var count := pts.size()
	var on := count >= 2 and pts[count - 1].z > 14.0
	_smoke.emitting = on
	_sparks.emitting = on
	if not on:
		return
	var tip := _along(pts, count, REACH * 0.8)
	_smoke.global_position = Vector2(tip.x, tip.y)
	_smoke.global_rotation = tip.z
	_sparks.global_position = Vector2(tip.x, tip.y)
	_sparks.global_rotation = tip.z


func _along(pts: PackedVector3Array, count: int, s: float) -> Vector3:
	for i in count - 1:
		var a := pts[i]
		var b := pts[i + 1]
		if s <= b.z or i == count - 2:
			var u := clampf(inverse_lerp(a.z, b.z, s), 0.0, 1.0) if b.z > a.z else 1.0
			var p := Vector2(a.x, a.y).lerp(Vector2(b.x, b.y), u)
			return Vector3(p.x, p.y, Vector2(a.x, a.y).angle_to_point(Vector2(b.x, b.y)))
	return pts[0]
