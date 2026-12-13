class_name PixelSprite
extends Node2D

signal docked

const RUNNER_EYE: Array[Vector2] = [Vector2(6, 4), Vector2(6, 5), Vector2(6, 4), Vector2(6, 5), Vector2(5, 2),
	Vector2(5, 3), Vector2(5, 2), Vector2(5, 3), Vector2(5, 4), Vector2(5, 5), Vector2(5, 4), Vector2(5, 5),
	Vector2(5, 3), Vector2(5, 3), Vector2(5, 4), Vector2(5, 8)]
const STOP_SHORT := 10.0
const JET_BANK := 7.0
const JET_UP := 6.0
const CELL := 10.0

@export var mode := &"runner"

var boss: Node
var attack_id := -1
var dir := Vector2i.ZERO
var speed := 72.0
var gone := false
var stopped := false
var tag := 0
var cells: Array[Vector2] = []
var color := Color.WHITE
var piece_frame := 0
var landed := false

var _glance := Vector2.ZERO
var _ang := 0.0
var _want_ang := 0.0
var _home := false
var _arc_t := -1.0
var _arc_time := 0.15
var _arc_from := Vector2.ZERO
var _arc_to := Vector2.ZERO
var _arc_lift := 0.0
var _arc_dir := Vector2i.ZERO
var _drop_t := -1.0
var _drop_time := 0.08
var _flick := 0.0
var _step_t := 0.0

@onready var _art: Node2D = $Art
@onready var _hit: Area2D = $Hit
@onready var _anim: AnimationPlayer = $Anim


func _ready() -> void:
	_anim.animation_finished.connect(_on_anim_finished)
	if mode == &"jet":
		_ang = Vector2(dir).angle() if dir != Vector2i.ZERO else PI * 0.5
		_want_ang = _ang
		_jet_look(0.0)
		Juice.sfx(&"Step")
	elif mode == &"piece":
		_place_cells()
	else:
		_run_look()


func _tempo() -> float:
	return boss.tempo() if is_instance_valid(boss) else 1.0


func _physics_process(delta: float) -> void:
	if gone:
		return
	if _arc_t >= 0.0:
		_arc_step(delta)
		return
	if _drop_t >= 0.0:
		_drop_step(delta)
		return
	match mode:
		&"runner":
			_run(delta)
		&"jet":
			_fly(delta)


func _process(delta: float) -> void:
	if mode == &"jet" and is_instance_valid(boss):
		var r: Rect2 = boss._body_rect()
		r.end.y += 12.0
		($Shadow as CanvasItem).visible = not r.has_point(global_position)
	if mode == &"runner" and not gone:
		_run_look()
	elif mode == &"jet" and not gone and not _home:
		_flick += delta
		_jet_look(delta)


func _run(delta: float) -> void:
	if stopped or dir == Vector2i.ZERO:
		return
	var step := Vector2(dir) * speed * _tempo() * delta
	var next := position + step
	if not Bullet.BOUNDS.grow(-STOP_SHORT).has_point(next):
		return
	position = next
	_step_t += delta
	if _step_t >= 0.2:
		_step_t = 0.0
		Juice.sfx(&"Step")


func predict(dt: float) -> Vector2:
	if _arc_t >= 0.0:
		var p0 := _arc_to + Vector2(_arc_dir) * speed * maxf(dt - (_arc_time - _arc_t), 0.0)
		var r0 := Bullet.BOUNDS.grow(-STOP_SHORT)
		return p0.clamp(r0.position, r0.end)
	if stopped or dir == Vector2i.ZERO:
		return position
	var p := position + Vector2(dir) * speed * maxf(dt, 0.0)
	var r := Bullet.BOUNDS.grow(-STOP_SHORT)
	return p.clamp(r.position, r.end)


func _run_look() -> void:
	var art := _art as Sprite2D
	var clip := _anim.current_animation
	if not (clip == &"swell" or clip == &"splat" or clip == &"poof"):
		var want := &"run_down"
		if dir.y < 0:
			want = &"run_up"
		elif dir.x != 0:
			want = &"run_side"
		if clip != want:
			_anim.play(want)
		if dir.x != 0:
			art.flip_h = dir.x < 0
		_anim.speed_scale = 0.4 if (stopped or dir == Vector2i.ZERO) else 1.0
	var pupil := art.get_node(^"Pupil") as Sprite2D
	var e: Vector2 = RUNNER_EYE[clampi(art.frame, 0, RUNNER_EYE.size() - 1)]
	var g := _glance
	if art.frame >= 4 and art.frame < 8:
		g.y = 0.0
	if art.flip_h:
		e.x = 12.0 - e.x - 2.0
	pupil.visible = art.frame < 15
	pupil.position = Vector2(-6.0, -12.0) + e + g


func glance(d: Vector2i) -> void:
	_glance = Vector2(d).clamp(-Vector2.ONE, Vector2.ONE)


func arc(from: Vector2, to: Vector2, time: float, lift: float, then: Vector2i) -> void:
	_arc_from = from
	_arc_to = to
	_arc_time = maxf(time, 0.01)
	_arc_lift = lift
	_arc_dir = then
	_arc_t = 0.0
	global_position = from
	_harmless(true)


func _arc_step(delta: float) -> void:
	_arc_t += delta * _tempo()
	var u := minf(_arc_t / _arc_time, 1.0)
	var e := u if mode == &"runner" else ease(u, -1.6)
	var lift := _arc_lift * sin(PI * u)
	global_position = _arc_from.lerp(_arc_to, e) + Vector2(0, -lift)
	if mode == &"runner" and is_instance_valid(boss):
		var sh := $Shadow as Node2D
		sh.position = Vector2(0, roundf(lift))
		var r: Rect2 = boss._body_rect()
		r.end.y += 12.0
		sh.visible = u < 1.0 and not r.has_point(global_position + sh.position)
	if mode == &"piece":
		_art.position.y = roundf(-40.0 * e)
		for i in 4:
			(get_node("Shadow%d" % i) as CanvasItem).modulate.a = lerpf(0.2, 0.5, u)
	if u >= 1.0:
		_arc_t = -1.0
		global_position = _arc_to
		if mode == &"piece":
			_anim.play(&"hang")
			return
		_harmless(false)
		turn(_arc_dir)


func _fly(delta: float) -> void:
	var step := JET_BANK * _tempo() * delta
	_want_ang = _ang + wrapf(_want_ang - _ang, -PI, PI)
	_ang = move_toward(_ang, _want_ang, step)
	var next := position + Vector2.from_angle(_ang) * speed * _tempo() * delta
	var r := Bullet.BOUNDS.grow(-6.0)
	position = next.clamp(r.position, r.end)


func _jet_look(_delta: float) -> void:
	var art := _art as Sprite2D
	var h := posmod(roundi(_ang / (PI / 4.0)), 8)
	var bank := 0
	var turn_left := wrapf(_want_ang - _ang, -PI, PI)
	if absf(turn_left) > 0.05:
		bank = 1 if turn_left < 0.0 else 2
	art.frame = h * 3 + bank
	art.position = Vector2(0, -JET_UP)
	(art.get_node(^"Flame") as Sprite2D).frame = h * 2 + (int(_flick / 0.05) % 2)


func heading() -> Vector2:
	return Vector2.from_angle(_ang)


func nose() -> Vector2:
	return global_position + Vector2(0, -JET_UP) + Vector2.from_angle(_ang) * 7.0


func predict_jet(dt: float) -> Vector2:
	var p := position + Vector2.from_angle(_ang) * speed * maxf(dt, 0.0)
	var r := Bullet.BOUNDS.grow(-6.0)
	return p.clamp(r.position, r.end)


func go_home(to: Node2D, time: float) -> void:
	_home = true
	Juice.bank(&"Step").stop()
	_harmless(true)
	(_art as CanvasItem).hide()
	var climb := $Climb as Sprite2D
	climb.show()
	climb.position = Vector2(0, -JET_UP - 2)
	_anim.play(&"flicker")
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var from := global_position
	tw.tween_method(func(u: float) -> void:
		if is_instance_valid(to):
			global_position = from.lerp(to.global_position, u) + Vector2(0, 8.0 * u)
		($Shadow as CanvasItem).modulate.a = 0.6 * (1.0 - u)
		climb.position.y = -JET_UP - 2.0 - 8.0 * u, 0.0, 1.0, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		gone = true
		docked.emit()
		queue_free())


func _place_cells() -> void:
	for i in 4:
		var c: Vector2 = cells[i] * CELL if i < cells.size() else Vector2.ZERO
		var cell := get_node("Art/Cell%d" % i) as Sprite2D
		cell.position = c
		cell.frame = piece_frame
		(get_node("Shadow%d" % i) as Node2D).position = c


func rest_spot() -> Vector2:
	return _arc_to if _arc_t >= 0.0 else global_position


func cell_points() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for c in cells:
		out.append(global_position + c * CELL)
	return out


func rotate_cw() -> void:
	for i in cells.size():
		cells[i] = Vector2(-cells[i].y, cells[i].x)
	_place_cells()
	_art.scale = Vector2(1, 1)


func slide(d: Vector2i, time: float) -> void:
	var to := global_position + Vector2(d) * CELL
	create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).tween_property(self, ^"global_position", to,
		maxf(time, 0.01)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func slam(time: float) -> void:
	_anim.stop()
	_drop_time = maxf(time, 0.01)
	_drop_t = 0.0


func _drop_step(delta: float) -> void:
	_drop_t += delta * _tempo()
	var u := minf(_drop_t / _drop_time, 1.0)
	_art.position.y = roundf(lerpf(-40.0, 0.0, u * u))
	if u >= 1.0:
		_drop_t = -1.0
		landed = true
		if is_instance_valid(boss):
			boss.piece_landed(self)


func turn(d: Vector2i) -> void:
	_harmless(_home)
	match mode:
		&"runner":
			dir = d
			stopped = d == Vector2i.ZERO
		&"jet":
			if d != Vector2i.ZERO:
				_want_ang = Vector2(d).angle()


func stop_swell() -> void:
	stopped = true
	dir = Vector2i.ZERO
	_anim.play(&"swell")
	_anim.speed_scale = _tempo()


func _harmless(on: bool) -> void:
	if on:
		_hit.set_meta(&"harmless", true)
	elif _hit.has_meta(&"harmless"):
		_hit.remove_meta(&"harmless")


func fizzle() -> void:
	if gone and _anim.current_animation == &"poof":
		return
	gone = true
	_poof()


func _poof() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_hit.set_deferred(&"monitorable", false)
	Juice.bank(&"Step").stop()
	var poof := $Poof as Sprite2D
	poof.modulate = color
	for n in get_children():
		if n.name.begins_with("Shadow") or n.name == &"Climb":
			(n as CanvasItem).hide()
	_anim.speed_scale = 1.0
	_anim.play(&"poof")


func _on_anim_finished(clip: StringName) -> void:
	if clip == &"poof":
		queue_free()
