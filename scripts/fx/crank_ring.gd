extends Node2D

const FRONT_SPEED := 400.0
const FRONT_START := 0.12

@onready var _anim: AnimationPlayer = $Anim
var _t := 0.0
var _pending: Array = []
var _lit: Array = []


func flash_bullets(bullets: Array, origin: Vector2) -> void:
	for b: Node2D in bullets:
		_pending.append([b, FRONT_START + origin.distance_to(b.global_position) / FRONT_SPEED])


func _process(_delta: float) -> void:
	for e in _lit:
		if is_instance_valid(e[0]):
			e[0].modulate = e[1]
	_lit.clear()
	_t += Juice.real_delta
	for e in _pending.duplicate():
		if _t >= e[1]:
			_pending.erase(e)
			if is_instance_valid(e[0]):
				_lit.append([e[0], e[0].modulate])
				e[0].modulate = Color(3, 3, 3, 1)
	_anim.advance(Juice.real_delta)


func _exit_tree() -> void:
	for e in _lit:
		if is_instance_valid(e[0]):
			e[0].modulate = e[1]
