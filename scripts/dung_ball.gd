class_name DungBall
extends Node2D

signal shoved(roller: DungRoller)
signal met(at: Vector2)

const HARM := DungRoller.HARM

@onready var whole: DungRoller = $Whole
@onready var halves: Array[DungRoller] = [$Half1, $Half2, $Half3]
@onready var _anim: AnimationPlayer = $Anim
var _out: Array[DungRoller] = []
var _meet := Vector2.ZERO
var _calm: Tween
var _gathering := false


func _ready() -> void:
	for r: DungRoller in [whole] + halves:
		r.shoved.connect(func(x: DungRoller) -> void: shoved.emit(x))


func pieces() -> Array[DungRoller]:
	var out: Array[DungRoller] = []
	if whole.visible:
		out.append(whole)
	out.append_array(_out)
	return out


func split_now() -> bool:
	return not _out.is_empty()


func speed() -> float:
	return whole.speed() if whole.visible else 0.0


func at() -> Vector2:
	return whole.global_position


func predict(t: float) -> Vector2:
	var v := whole.velocity
	var s := v.length()
	if s < DungRoller.STOP or whole.on_rail():
		return whole.global_position
	var run := minf(t, s / DungRoller.FRICTION)
	var lo := DungRoller.WALLS.position + Vector2.ONE * DungRoller.RADIUS
	var hi := DungRoller.WALLS.end - Vector2.ONE * DungRoller.RADIUS
	return (whole.global_position + v / s * (s * run - 0.5 * DungRoller.FRICTION * run * run)).clamp(lo, hi)


func intro_roll() -> void:
	whole.global_position = Vector2(200, 92)
	whole.velocity = Vector2.ZERO


func calm() -> void:
	reassemble()
	if _calm:
		_calm.kill()
	whole.mine = false
	whole.grace = maxf(whole.grace, 0.35)
	_calm = create_tween()
	_calm.tween_property(whole, ^"velocity", Vector2.ZERO, 0.3)


func split(paths: Array, t_meet: float, id: int) -> void:
	$Crack.global_position = whole.global_position
	_anim.play(&"crack")
	whole.trap()
	whole.hide()
	_out.clear()
	_meet = paths[0][-1]
	for i in paths.size():
		var h := halves[i]
		var pts: PackedVector2Array = paths[i]
		var length := 0.0
		var from := whole.global_position
		for p in pts:
			length += from.distance_to(p)
			from = p
		h.global_position = whole.global_position + Vector2(-3 + 6 * i, 0)
		h.velocity = Vector2.ZERO
		h.mine = false
		h.attack_id = id
		h.grace = 0.0
		h.rail = pts
		h.rail_speed = maxf(length / t_meet, 60.0)
		h.rail_wait = maxf(t_meet - length / h.rail_speed, 0.0)
		h.velocity = whole.global_position.direction_to(pts[0])
		h.show()
		_out.append(h)


func check_meet() -> bool:
	if _out.is_empty() or _gathering:
		return false
	for h in _out:
		if h.on_rail() or h.rail_wait > 0.0:
			return false
	var riders := _out.filter(func(h: DungRoller) -> bool: return h.global_position.distance_to(_meet) < 2.0)
	if riders.size() < 2:
		reassemble()
		return false
	reassemble(_meet)
	met.emit(_meet)
	return true


func reassemble(to := Vector2.INF) -> void:
	if _out.is_empty() or _gathering:
		return
	var mid := Vector2.ZERO
	for h in _out:
		mid += h.global_position
	mid = to if to != Vector2.INF else mid / _out.size()
	_gathering = true
	var t := create_tween().set_parallel()
	for h in _out:
		h.rail = []
		h.rail_wait = 0.0
		h.velocity = Vector2.ZERO
		h.mine = true
		t.tween_property(h, ^"global_position", mid, 0.3 if h.global_position.distance_to(mid) > 1.0 else 0.05) 			.set_trans(Tween.TRANS_SINE)
	t.chain().tween_callback(_reform_at.bind(mid))


func _reform_at(p: Vector2) -> void:
	_gathering = false
	if _out.is_empty():
		return
	for h in _out:
		h.hide()
		h.rail = []
		h.velocity = Vector2.ZERO
		h.mine = false
	_out.clear()
	whole.global_position = p
	whole.trap()
	whole.show()
	$Reform.global_position = p
	_anim.play(&"reform")
	Juice.sfx(&"Clank")
	Juice.shake(0.25)
