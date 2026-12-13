extends Node2D

const IMPACT := preload("res://scenes/fx/impact.tscn")
const DEBRIS := preload("res://scenes/fx/debris.tscn")
const RING := preload("res://scenes/fx/ring.tscn")
enum { NORMAL, BIG, BREAK }

@export var body: Node2D
@export var spark_color := Color("fee761")
@export var debris_colors := PackedColorArray()
@export var weight := 1.0

@export_group("Tuning")
@export var stops := PackedFloat32Array([0.035, 0.07, 0.2])
@export var recoils := PackedFloat32Array([2.0, 3.0, 3.0])
@export var squashes := PackedFloat32Array([0.05, 0.08, 0.08])
@export var debris_counts := PackedInt32Array([6, 11, 18])

var _target: Node2D
var _rest: Transform2D
var _materials: Array[ShaderMaterial] = []
var _phase_break := false
var _dir := Vector2.RIGHT
var _local_dir := Vector2.RIGHT
var _local_push := Vector2.ZERO
var _squash := 0.0
var _flash_tween: Tween
var _shape_tween: Tween

@onready var _stop_gap: Timer = $StopGap
@onready var _impact_gap: Timer = $ImpactGap


func _ready() -> void:
	if not body:
		body = owner.get_node(^"%Visual")
	var rig := body.get_node_or_null(^"Rig") as Node2D
	_target = rig if rig and rig.visible else body.get_node_or_null(^"Sprite") as Node2D
	if not _target:
		_target = body
	_rest = _target.transform
	_collect(body)
	owner.damaged.connect(_on_damaged)
	owner.phase_changed.connect(_on_phase_changed)


func _collect(n: Node) -> void:
	var item := n as CanvasItem
	if item and item.material is ShaderMaterial and not _materials.has(item.material):
		var m := item.material as ShaderMaterial
		if m.shader and m.shader.get_shader_uniform_list().any(func(u: Dictionary) -> bool: return u.name == "flash"):
			_materials.append(m)
	for c in n.get_children():
		_collect(c)


func _on_phase_changed(_phase: int) -> void:
	_phase_break = true


func _on_damaged(_amount: float, at: Vector2, dir: Vector2, big: bool) -> void:
	if owner.get(&"quiet_hit"):
		_dir = dir.normalized() if dir != Vector2.ZERO else _guess_dir(at)
		_flash(2.0 / 60.0)
		_shove(NORMAL)
		owner.sfx("Shout")
		return
	var tier := BREAK if _phase_break or owner.dead else (BIG if big else NORMAL)
	_phase_break = false
	_dir = dir.normalized() if dir != Vector2.ZERO else _guess_dir(at)
	if tier == BREAK or _stop_gap.is_stopped():
		_stop_gap.start()
		Juice.hitstop(stops[tier])
	_flash(maxf(stops[tier], 2.0 / 60.0))
	_shove(tier)
	_burst(at, tier)
	Juice.kick(_dir, [1.5, 3.0, 4.5][tier])
	Juice.shake([0.1, 0.22, 0.4][tier])
	if tier == BREAK:
		Juice.slowmo(0.3, 0.5, 0.15)
		Juice.impact(2.0 / 60.0, true)
		_impact_gap.start()
		Juice.sfx(&"Crack")
	elif tier == BIG:
		impact_frame(1.0 / 60.0)
		Juice.sfx(&"Boom")
	else:
		Juice.sfx(&"Bonk")
	get_tree().call_group(&"hud", &"boss_hit", tier != NORMAL)
	owner.sfx("Shout")


func _guess_dir(at: Vector2) -> Vector2:
	var player := get_tree().get_first_node_in_group(&"player") as Node2D
	if player and player.global_position.distance_to(at) > 1.0:
		return player.global_position.direction_to(at)
	return Vector2.UP


func impact_frame(duration: float) -> void:
	if _impact_gap.is_stopped():
		_impact_gap.start()
		Juice.impact(duration)


func flash_body(hold: float) -> void:
	_flash(hold)


func _flash(hold: float) -> void:
	if _flash_tween:
		_flash_tween.kill()
	_set_flash(1.0)
	_flash_tween = create_tween().set_ignore_time_scale(true)
	_flash_tween.tween_interval(hold)
	_flash_tween.tween_callback(_set_flash.bind(0.0))


func _set_flash(value: float) -> void:
	for m in _materials:
		m.set_shader_parameter(&"flash", value)
		m.set_shader_parameter(&"flash_color", Color.WHITE)


func _shove(tier: int) -> void:
	if _shape_tween and _shape_tween.is_running():
		_shape_tween.kill()
	else:
		_rest = _target.transform
	var parent := _target.get_parent() as Node2D
	var local_xf := Transform2D.IDENTITY
	if parent and absf(parent.global_transform.determinant()) > 0.0001:
		local_xf = parent.global_transform.affine_inverse()
	_local_dir = local_xf.basis_xform(_dir).normalized()
	_local_push = local_xf.basis_xform(_dir * recoils[tier] / maxf(weight, 0.1))
	_squash = squashes[tier]
	_set_shape(1.0)
	_shape_tween = create_tween()
	var hold := 0.05 if tier == NORMAL else 0.08
	_shape_tween.tween_interval(1.0 / 60.0 + hold)
	_shape_tween.tween_callback(_set_shape.bind(0.5))
	_shape_tween.tween_interval(hold)
	_shape_tween.tween_callback(_set_shape.bind(0.0))


func _set_shape(k: float) -> void:
	var a := 1.0 - _squash * k
	var b := 1.0 + _squash * 0.8 * k
	var d := _local_dir
	var cross := (a - b) * d.x * d.y
	var squash := Transform2D(Vector2(a * d.x * d.x + b * d.y * d.y, cross),
		Vector2(cross, a * d.y * d.y + b * d.x * d.x), Vector2.ZERO)
	_target.transform = Transform2D(_rest.x, _rest.y, _rest.origin + _local_push * k) * squash


func _burst(at: Vector2, tier: int) -> void:
	var spark: Node2D = Juice.spawn(IMPACT, at)
	if not spark:
		return
	spark.aim(_dir, spark_color, tier != NORMAL)
	var colors := debris_colors if not debris_colors.is_empty() else PackedColorArray([spark_color, Color.WHITE])
	Juice.spawn(DEBRIS, at).burst(_dir, colors, debris_counts[tier])
	if tier != NORMAL:
		var ring: Node2D = Juice.spawn(RING, at)
		ring.modulate = Color.WHITE if tier == BREAK else spark_color
		if tier == BREAK:
			ring.scale = Vector2(2, 2)
