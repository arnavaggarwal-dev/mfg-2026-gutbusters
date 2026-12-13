class_name Worm
extends Node2D

signal finished
signal emerged(at: Vector2)

const FLOOR := Rect2(24, 38, 272, 128)

@export var speed := 52.0
@export var turn := 2.2
@export var gap := 8.0
@export var snip_damage := 30.0
@export var snips_to_kill := 3

var active := false
var _dir := Vector2.DOWN
var _trail := PackedVector2Array()
var _chase := 0.0
var _chase_for := 5.0
var _stun := 0.0
var _sink := 0.0
var _snips := 0
var _attack_id := -1
var _burrowing := false
var _harmless := false
var _t := 0.0
var behind_y := -INF

@onready var _head: Node2D = $Head
@onready var _sprite: Sprite2D = $Head/Sprite
@onready var _head_shape: CollisionShape2D = $Head/Hit/Shape
@onready var _hole: Sprite2D = $Hole
@onready var _anim: AnimationPlayer = $Anim
@onready var _segments: Array[Node] = $Segments.get_children()


func dig(at: Vector2, chase_time: float, chase_speed: float) -> void:
	if busy():
		return
	_chase_for = chase_time
	_attack_id = Boss.live_of(self)
	speed = chase_speed
	_hole.global_position = at.clamp(FLOOR.position, FLOOR.end)
	_anim.play(&"dig")
	Juice.sfx(&"Thud")


func busy() -> bool:
	return active or _anim.current_animation == &"dig"


func stop() -> void:
	if active:
		_harmless = true
		burrow()
		for seg: Node in _segments:
			seg.get_node(^"Hit/Shape").set_deferred(&"disabled", true)
	elif _anim.current_animation == &"dig":
		_anim.stop()
		_hole.hide()


func emerge() -> void:
	if active:
		return
	active = true
	_burrowing = false
	_harmless = false
	_chase = _chase_for
	_stun = 0.0
	_sink = 0.0
	_snips = 0
	_head.global_position = _hole.global_position
	_trail = PackedVector2Array([_head.global_position])
	var player := _player()
	if player:
		_dir = _head.global_position.direction_to(player.global_position)
	_head.rotation = _dir.angle()
	_sprite.flip_v = _dir.x < 0.0
	_head.scale = Vector2(0.2, 0.2)
	_head.show()
	_head_shape.set_deferred(&"disabled", false)
	_anim.play(&"emerge")
	Juice.shake(0.3)
	Juice.sfx(&"Pop")
	emerged.emit(_hole.global_position)


func burrow() -> void:
	if not active or _burrowing:
		return
	_burrowing = true
	_hole.global_position = _head.global_position
	_head_shape.set_deferred(&"disabled", true)
	_anim.play(&"burrow")
	Juice.sfx(&"Thud")


func _physics_process(delta: float) -> void:
	if not active:
		return
	_t += delta
	if _burrowing:
		_sink += speed * 2.5 * delta
		if _sink >= gap * (_segments.size() + 1):
			_finish()
			return
	else:
		_chase -= delta
		if _chase <= 0.0:
			burrow()
		elif _stun > 0.0:
			_stun -= delta
		else:
			_crawl(delta)
	_head.z_index = -1 if _head.global_position.y < behind_y else 0
	_place_segments()


func _crawl(delta: float) -> void:
	var player := _player()
	if player:
		var want := _head.global_position.direction_to(player.global_position)
		_dir = _dir.rotated(clampf(_dir.angle_to(want), -turn * delta, turn * delta))
	var p := _head.global_position + _dir * speed * delta
	if p.x < FLOOR.position.x or p.x > FLOOR.end.x:
		_dir.x = -_dir.x
	if p.y < FLOOR.position.y or p.y > FLOOR.end.y:
		_dir.y = -_dir.y
	_head.global_position = p.clamp(FLOOR.position, FLOOR.end)
	_head.rotation = _dir.angle()
	_sprite.flip_v = _dir.x < 0.0
	_sprite.frame = int(_t * 4.0) % 2
	if _trail[_trail.size() - 1].distance_to(_head.global_position) >= 1.0:
		_trail.append(_head.global_position)
		if _trail.size() > 400:
			_trail = _trail.slice(-200)


func _place_segments() -> void:
	var idx := _trail.size() - 1
	var acc := 0.0
	for k in _segments.size():
		var seg: Sprite2D = _segments[k]
		var d := gap * (k + 1) - _sink
		var out := d > 0.0
		if out:
			while idx > 0 and acc + _trail[idx].distance_to(_trail[idx - 1]) < d:
				acc += _trail[idx].distance_to(_trail[idx - 1])
				idx -= 1
			out = idx > 0
		if out:
			var span := _trail[idx].distance_to(_trail[idx - 1])
			seg.global_position = _trail[idx].lerp(_trail[idx - 1], (d - acc) / maxf(span, 0.001))
			seg.frame = int(_t * 6.0 + k) % 2
			seg.z_index = -1 if seg.global_position.y < behind_y else 0
		_show_segment(seg, out)


func _show_segment(seg: Sprite2D, on: bool) -> void:
	if seg.visible == on:
		return
	seg.visible = on
	seg.get_node(^"Hit/Shape").set_deferred(&"disabled", not on or _harmless)


func _finish() -> void:
	active = false
	_burrowing = false
	_head.hide()
	for seg: Sprite2D in _segments:
		_show_segment(seg, false)
	finished.emit()


func tail() -> Vector2:
	if active:
		for k in range(_segments.size() - 1, -1, -1):
			var seg: Sprite2D = _segments[k]
			if seg.visible:
				return seg.global_position
		if _head.visible:
			return _head.global_position
	return _hole.global_position


func _player() -> Node2D:
	return get_tree().get_first_node_in_group(&"player") as Node2D


func slap(perfect: bool) -> bool:
	if not active or _burrowing or _stun > 0.0:
		return false
	_stun = 0.7
	_snips += 1
	var at := _head.global_position
	owner.take_damage(snip_damage * (2.0 if perfect else 1.0), at, -_dir, perfect)
	$HeadAnim.play(&"snip")
	Juice.hitstop(0.08)
	Juice.shake(0.3)
	Juice.sfx(&"Crack")
	if owner.has_method(&"counter"):
		owner.counter.call_deferred(_attack_id, at)
	if _snips >= snips_to_kill:
		_chase = minf(_chase, 0.35)
	return true
