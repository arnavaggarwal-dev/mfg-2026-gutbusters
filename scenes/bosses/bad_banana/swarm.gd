extends Node2D

enum Mode { GATHER, GOTO, HOVER, CIRCLE, DIVE, PATH, HOME }
const FLOCK := 0
const LURED := 1
const HOME := 2
const LEAVE := 3
const PLAY := Rect2(6, 16, 308, 162)
const LURE_R := 56.0
const MAX_SPEED := 165.0
const HOME_SPEED := 70.0
const SWING_R := 14.0
const ROOM := Rect2(-24, -24, 368, 228)

var boss: Node
var attack_id := -1
var tempo := 1.0
var mult := 1.0
var members: Array = []
var mode := Mode.GATHER
var centre := Vector2.ZERO
var squeeze := 1.0
var lure_leader_only := false
var on_done := Callable()

var _arming := false
var _goal := Vector2.ZERO
var _speed := 60.0
var _dir := Vector2.ZERO
var _circle := {}
var _prev_centre := Vector2.INF
var _lure_t := 0.0
var _hover_t := 0.0
var _path := PackedVector2Array()
var _path_d := PackedFloat32Array()
var _trail := PackedVector2Array()
var _trail_d := PackedFloat32Array()
var _lead_d := 0.0
var _lead_gap := 49.0
var _moving := false
var _recording := true
var _head := 0.0
var _lead_fly: Node2D = null
var _followers: Array = []


func add(f: Node2D, ball_r: float, rng: RandomNumberGenerator) -> void:
	f.swarm = self
	var slot := Vector2.ZERO
	for i in 24:
		slot = Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * ball_r
		var ok := true
		for m in members:
			if is_instance_valid(m) and m.slot.distance_to(slot) < 3.0:
				ok = false
				break
		if ok:
			break
	f.slot = slot
	members.append(f)


func flock_count() -> int:
	var n := 0
	for m in members:
		if _live(m) and m.state == FLOCK:
			n += 1
	return n


func done() -> bool:
	for m in members:
		if _live(m) and m.state != HOME and m.state != LEAVE and not m.reflected:
			return false
	return true


func out_count() -> int:
	var n := 0
	for m in members:
		if _live(m) and not m.reflected:
			n += 1
	return n


func gather(at: Vector2, speed := 60.0) -> void:
	mode = Mode.GATHER
	centre = at
	_goal = at
	_speed = speed


func goto(at: Vector2, speed: float, then := Callable()) -> void:
	mode = Mode.GOTO
	_goal = at
	_speed = speed
	on_done = then


func hover() -> void:
	mode = Mode.HOVER
	_goal = centre
	_hover_t = 0.0


func circle(goal: Vector2, r0: float, r1: float, laps: float, time: float, way: float, then := Callable()) -> void:
	mode = Mode.CIRCLE
	_circle = {goal = goal, r0 = r0, r1 = r1, laps = laps, time = time, way = way, u = 0.0,
		a0 = (centre - goal).angle()}
	_speed = TAU * maxf(r0, r1) * laps / time * tempo / maxf(mult, 0.01)
	on_done = then


func dive(dir: Vector2, speed: float) -> void:
	mode = Mode.DIVE
	_dir = dir.normalized()
	_speed = speed


func hovered() -> float:
	return _hover_t if mode == Mode.HOVER else 0.0


func path(points: PackedVector2Array, coil: PackedVector2Array, gap: float) -> void:
	mode = Mode.PATH
	lure_leader_only = true
	_path = points
	_path_d = _lengths(points)
	_trail = coil.duplicate()
	_trail_d = _lengths(coil)
	_lead_gap = gap
	_lead_d = 0.0
	_lead_fly = members[0]
	_followers = members.slice(1)
	_moving = false
	_recording = true


func set_route(points: PackedVector2Array) -> void:
	_path = points
	_path_d = _lengths(points)


func depart(speed: float) -> void:
	_speed = speed
	_moving = true


func lead_point(ahead: float) -> Vector2:
	if _path.is_empty():
		return centre
	return _sample(_path, _path_d, _lead_d + ahead)


func leader() -> Node2D:
	return _lead_fly if is_instance_valid(_lead_fly) and not _lead_fly.is_queued_for_deletion() else null


func arm(on: bool) -> void:
	_arming = on
	if on:
		return
	for m in members:
		if _live(m) and m.state == FLOCK and not m.reflected:
			m.set_deferred(&"collision_layer", 0)
			m.set_meta(&"harmless", true)


func scatter() -> void:
	for m in members:
		if _live(m) and not m.reflected and m.state != LEAVE:
			m.home()


func member_reflected(f: Node2D, dir: Vector2, _perfect: bool, charge: float) -> void:
	if mode != Mode.PATH or f != _lead_fly:
		return
	for m in _followers:
		if _live(m) and m.state == FLOCK and not m.reflected:
			m.follow_trail = true
			m.reflect(dir, false, charge)


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	for m in members:
		if not _live(m) or m.reflected:
			continue
		m.z_index = -1 if boss.behind_body(m.global_position) else 0
		if m.state == FLOCK and mode == Mode.DIVE and not PLAY.has_point(m.global_position):
			m.leave()
		if (m.state == FLOCK or m.state == LEAVE) and not ROOM.has_point(m.global_position):
			m.queue_free()
	members = members.filter(_live)
	if members.is_empty():
		queue_free()
		return
	var dt := delta * tempo
	_lure_t -= delta
	if _lure_t <= 0.0:
		_lure_t = 0.1
		_lure()
	if mode == Mode.PATH:
		_conga(delta)
	else:
		_move_centre(delta, dt)
	var cv := Vector2.ZERO if _prev_centre == Vector2.INF else (centre - _prev_centre) / delta
	_prev_centre = centre
	global_position = centre
	var cap := minf(MAX_SPEED, maxf(_speed * mult * 1.3, 90.0))
	for m in members:
		if m.reflected or (m.state == FLOCK and mode == Mode.PATH):
			continue
		if m.state == LURED and not is_instance_valid(m.puff):
			m.home()
		var target: Vector2
		var ff := Vector2.ZERO
		var lim := cap
		match m.state:
			FLOCK, LEAVE:
				target = centre + m.slot * squeeze
				ff = cv
				if _arming and m.state == FLOCK and m.has_meta(&"harmless") \
						and m.global_position.distance_to(target) < 4.0:
					m.set_deferred(&"collision_layer", 4)
					m.remove_meta(&"harmless")
			LURED:
				var p: Node2D = m.puff
				var a: float = m.slot.angle() + 4.0 * m._t
				target = p.global_position + Vector2.from_angle(a) * (5.0 + 4.0 * m.slot.length() / 8.0)
			_:
				target = boss.halo_point() + m.slot * 0.4
				lim = HOME_SPEED
				if m.global_position.distance_to(target) < 8.0:
					m.queue_free()
					continue
		var want: Vector2 = ff + (target - m.global_position) * 6.0
		if m.state == LURED or m.state == HOME:
			want += _swing(m)
		want = want.limit_length(lim + ff.length())
		m.velocity = m.velocity.move_toward(want, 600.0 * delta)


func _move_centre(delta: float, dt: float) -> void:
	match mode:
		Mode.GOTO:
			centre = centre.move_toward(_goal, _speed * mult * delta)
			if centre.distance_to(_goal) < 0.5:
				hover()
				_finish()
		Mode.HOVER:
			_hover_t += dt
		Mode.CIRCLE:
			var c: Dictionary = _circle
			c.u = minf(c.u + dt / c.time, 1.0)
			var u: float = c.u
			centre = c.goal + Vector2.from_angle(c.a0 + c.way * TAU * c.laps * u) * lerpf(c.r0, c.r1, u)
			if u >= 1.0:
				hover()
				_finish()
		Mode.DIVE:
			centre += _dir * _speed * mult * delta


func _finish() -> void:
	var f := on_done
	on_done = Callable()
	if f.is_valid():
		f.call()


func _swing(m: Node2D) -> Vector2:
	var p: Node2D = boss._player
	if not is_instance_valid(p):
		return Vector2.ZERO
	var d: float = p.global_position.distance_to(m.global_position)
	return p.global_position.direction_to(m.global_position) * 140.0 if d < SWING_R else Vector2.ZERO


func _lure() -> void:
	var puff: Node2D = boss.newest_puff()
	for m in members:
		if m.reflected or m.state == HOME or m.state == LEAVE:
			continue
		if m.state == LURED:
			if not is_instance_valid(m.puff) or m.puff.is_queued_for_deletion():
				if m == _lead_fly:
					scatter()
				m.home()
			elif puff and puff != m.puff and m.global_position.distance_to(puff.global_position) < LURE_R:
				m.puff = puff
			continue
		if puff == null or (lure_leader_only and m != _lead_fly):
			continue
		if m.global_position.distance_to(puff.global_position) < LURE_R:
			m.state = LURED
			m.puff = puff
			boss.baited(puff)


func _conga(delta: float) -> void:
	var lead: Node2D = leader()
	if lead and lead.state == FLOCK and not lead.reflected and lead.driven:
		if _moving:
			_lead_d += _speed * mult * delta
		var to := _sample(_path, _path_d, _lead_d)
		var v := Vector2.ZERO
		if _moving:
			v = to.direction_to(_sample(_path, _path_d, _lead_d + 1.0)) * _speed * mult
		lead.velocity = v + (to - lead.global_position) * 10.0
		if _moving and _lead_d >= _path_d[_path_d.size() - 1]:
			_recording = false
			scatter()
	if lead and _recording:
		_record(lead.global_position)
	elif not lead:
		_recording = false
	var length := _trail_d[_trail_d.size() - 1]
	if _recording:
		_head = length
	elif _moving:
		_head += _speed * mult * delta
	for i in _followers.size():
		var m = _followers[i]
		if not _live(m) or (m.state != FLOCK and not (m.reflected and m.follow_trail)):
			continue
		if m.reflected and not _recording:
			m.driven = false
			continue
		var d := _head - _lead_gap - 7.0 * i
		if not _recording and d >= length - 0.5:
			m.home()
			continue
		var to := _sample(_trail, _trail_d, d)
		var ahead := _sample(_trail, _trail_d, d + 1.0)
		var speed: float = m.velocity.length() if m.reflected else (_speed * mult if _moving else 0.0)
		var v: Vector2 = to.direction_to(ahead) * speed + (to - m.global_position) * 10.0
		m.velocity = v if m.reflected else v.limit_length(MAX_SPEED)


func _record(at: Vector2) -> void:
	var last := _trail[_trail.size() - 1]
	var d := last.distance_to(at)
	if d < 0.5:
		return
	_trail.append(at)
	_trail_d.append(_trail_d[_trail_d.size() - 1] + d)


static func _lengths(pts: PackedVector2Array) -> PackedFloat32Array:
	var out := PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		out.append(out[i - 1] + pts[i - 1].distance_to(pts[i]))
	return out


static func _sample(pts: PackedVector2Array, ds: PackedFloat32Array, d: float) -> Vector2:
	if pts.size() == 1 or d <= 0.0:
		return pts[0]
	var i := ds.bsearch(d)
	if i >= pts.size():
		return pts[pts.size() - 1]
	var span := ds[i] - ds[i - 1]
	return pts[i - 1].lerp(pts[i], (d - ds[i - 1]) / span if span > 0.0 else 1.0)


func _live(m: Variant) -> bool:
	return is_instance_valid(m) and not m.is_queued_for_deletion() and not (m.reflected and not m.driven)
