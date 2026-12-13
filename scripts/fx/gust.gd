extends Node2D

const GAS := Color("63c74d")
const GOLD := Color("feae34")
const ARC := 12

@export var front := 1.0:
	set(value):
		front = value
		_build()

@export var step := 0:
	set(value):
		step = value
		if is_node_ready():
			($Sprite as Sprite2D).frame = _size * 4 + step

var _dir := Vector2.UP
var _size := 0
var _reach := 30.0
var _half := deg_to_rad(40.0)


func setup(dir: Vector2, reach: float, half_deg: float, power: float) -> void:
	_dir = dir.normalized()
	_reach = reach
	_half = deg_to_rad(half_deg)
	var cone: CPUParticles2D = $Cone
	cone.rotation = _dir.angle()
	cone.spread = half_deg
	cone.initial_velocity_min = reach * 8.0
	cone.initial_velocity_max = reach * 8.0
	cone.damping_min = reach * 32.0
	cone.damping_max = reach * 32.0
	var lines: CPUParticles2D = $Lines
	lines.rotation = _dir.angle()
	lines.spread = half_deg * 0.7
	lines.amount = 3 + roundi(power * 5.0)
	lines.initial_velocity_min = reach * 7.0
	lines.initial_velocity_max = reach * 9.0
	lines.damping_min = reach * 30.0
	lines.damping_max = reach * 30.0
	($Sprite as Node2D).position = (_dir * 5.0).round()
	_size = 0 if power < 0.35 else (1 if power < 1.0 else 2)
	step = 0
	($Front as Line2D).visible = power >= 1.0
	_build()


func mega() -> void:
	($Fill as CanvasItem).hide()
	($Edge as CanvasItem).hide()
	($Front as CanvasItem).hide()
	var lines: CPUParticles2D = $Lines
	lines.amount = 16
	lines.spread = 180.0


func perfect() -> void:
	($Fill as Polygon2D).color = GOLD
	($Cone as CanvasItem).modulate = GOLD
	($Lines as CanvasItem).modulate = GOLD
	($Sprite as CanvasItem).modulate = GOLD


func _ready() -> void:
	step = step
	_build()


func _build() -> void:
	if not is_node_ready():
		return
	var r := _reach * front
	var arc := PackedVector2Array()
	for i in ARC + 1:
		arc.append((_dir.rotated(lerpf(-_half, _half, float(i) / ARC)) * r).round())
	var fan := arc.slice(0, ARC) if _half >= PI - 0.01 else PackedVector2Array([Vector2.ZERO]) + arc
	($Fill as Polygon2D).polygon = fan
	($Edge as Line2D).points = arc
	var reach := PackedVector2Array()
	for p in arc:
		reach.append((p.normalized() * _reach).round() if p != Vector2.ZERO else p)
	($Front as Line2D).points = reach
