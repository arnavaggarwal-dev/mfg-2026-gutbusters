class_name LoseCut
extends Node2D

signal finished

const DUST_RING := preload("res://scenes/fx/dust_ring.tscn")
const WALK_MAX := 1.0

@export var gus_at := Vector2.ZERO
@export var extent := Rect2()
@export var gait_frames := PackedInt32Array([0])
@export var hop_height := 6.0
@export var hop_time := 0.2
@export var hop_step := 24.0
@export var stiff := false

var _boss_from := Vector2.INF
var _gus_from := Vector2.INF
var _room := Rect2()

@onready var _stage: Node2D = $Stage
@onready var _boss: Sprite2D = $Stage/Boss
@onready var _shadow: Node2D = $Stage/BossShadow


func setup(boss_from: Vector2, gus_from: Vector2, room: Rect2) -> void:
	_boss_from = boss_from
	_gus_from = gus_from
	_room = room


func _ready() -> void:
	if _gus_from.is_finite():
		var want := _gus_from - gus_at
		var lo := _room.position - extent.position
		var hi := _room.end - extent.end
		_stage.position = Vector2(_fit(want.x, lo.x, hi.x), _fit(want.y, lo.y, hi.y)).round()
	if _boss_from.is_finite():
		await _walk((_boss_from - _stage.position).round(), _boss.position)
	$Anim.play(&"lose")


static func _fit(v: float, lo: float, hi: float) -> float:
	return 0.0 if lo > hi else clampf(v, lo, hi)


func _walk(from: Vector2, to: Vector2) -> void:
	var hops := ceili(from.distance_to(to) / hop_step)
	if hops == 0:
		return
	hops = mini(hops, maxi(1, floori(WALK_MAX / hop_time)))
	var frame := _boss.frame
	var tween := create_tween()
	tween.tween_method(func(u: float) -> void:
		var k := minf(u * hops, hops - 0.001)
		var i := int(k)
		var v := k - i
		var at := from.lerp(to, (i + minf(v / 0.3, 1.0)) / hops if stiff else u)
		_boss.position = (at - Vector2(0, hop_height * 4.0 * v * (1.0 - v))).round()
		_shadow.position = (at + Vector2(0, 6)).round()
		_boss.frame = gait_frames[i % gait_frames.size()]
		var land := clampf(1.0 - v / 0.25, 0.0, 1.0) if i > 0 else 0.0
		if stiff:
			land = 0.3 if v < 0.3 else 0.0
		_boss.scale = Vector2(1.0 + 0.12 * land, 1.0 - 0.12 * land),
		0.0, 1.0, hops * hop_time)
	await tween.finished
	_boss.position = to
	_boss.scale = Vector2.ONE
	_boss.frame = frame


func punch(arm: NodePath, target: Vector2, windup: float, hold: float) -> void:
	get_node(arm).call(&"punch", _stage.to_global(target), windup, hold)


func shake(amount: float) -> void:
	Juice.shake(amount)


func flash(alpha: float) -> void:
	Juice.flash(Color(1, 1, 1, alpha), 0.1)


func word(text: String, at: Vector2, color: Color, life: float) -> void:
	var p := Juice.popup(text, _stage.to_global(at), color, true, life)
	if p:
		p.z_index = z_index + 1


func sfx(slot: String) -> void:
	Juice.sfx(slot)


func dust(at: Vector2) -> void:
	Juice.spawn(DUST_RING, _stage.to_global(at), &"trails_layer")


func done() -> void:
	finished.emit()
