extends Skeleton2D

const SAFE := 3.0
const LEAN_CAP := 0.03

@export var springy: PackedStringArray = []
@export var hz := 7.0
@export var soften := 0.86
@export_range(0.1, 1.5) var damping := 0.55
@export var spring_damping := {}
@export var spring_positions := true
@export var skip: PackedStringArray = []
@export var lean_per_speed := 0.0022
@export var lean_max := 0.0
@export var draw_fps := 12.0
@export var hold_also: Array[NodePath] = []
const JUMP_PX := 2.0
const JUMP_RAD := 0.08
const JUMP_SCALE := 0.02
const MIN_HOLD := 0.045

var _bones: Array[Bone2D] = []
var _k: PackedFloat32Array = []
var _d: PackedFloat32Array = []
var _state := {}
var _root: Bone2D
var _last_pos := Vector2.INF
var _vel := Vector2.ZERO
var _lean := 0.0
var _lean_v := 0.0
var _hold := false
var _draw: Array = []
var _draw_acc := 0.0
var _draw_now := true
var ticked := true


func _ready() -> void:
	process_priority = 100
	_collect(self, 0)
	if draw_fps > 0.0:
		var nodes: Array = [self] + find_children("*", "Bone2D", true, false)
		for p in hold_also:
			if get_node_or_null(p) is Node2D:
				nodes.append(get_node(p))
		var up := get_parent()
		while hold_also.is_empty() and up is Node2D and not (up is Boss):
			nodes.append(up)
			if up is PathFollow2D:
				break
			up = up.get_parent()
		for n: Node2D in nodes:
			_draw.append([n, n.transform, n.transform, n.transform, n.get_node_or_null(^"Art") as Sprite2D, -1,
				_props(n), _props(n)])
		get_tree().process_frame.connect(_unhold)
		RenderingServer.frame_pre_draw.connect(_hold_drawing)


func _collect(n: Node, depth: int) -> void:
	for c in n.get_children():
		if c is Bone2D:
			if not _root:
				_root = c
			var path := String(get_path_to(c))
			if (springy.has(path) or springy.has(String(c.name))) and not skip.has(path):
				_bones.append(c)
				_k.append(TAU * hz * pow(soften, depth))
				_d.append(float(spring_damping.get(path, spring_damping.get(String(c.name), -1.0))))
				_state[c] = {"rt": c.rotation, "rx": c.rotation, "rv": 0.0, "rw": c.rotation,
					"pt": c.position, "px": c.position, "pv": Vector2.ZERO, "pw": c.position}
			_collect(c, depth + 1)


func _process(delta: float) -> void:
	_draw_acc += maxf(delta, 0.0)
	if delta <= 0.0 or not is_visible_in_tree():
		return
	var dt := minf(delta, 1.0 / 30.0)
	_travel(dt)
	for i in _bones.size():
		var b := _bones[i]
		var s: Dictionary = _state[b]
		var w := _k[i]
		var damp := _d[i] if _d[i] >= 0.0 else damping
		var c := 2.0 * damp * w
		var n := 1
		while (w * dt / n) * (w * dt / n) + 4.0 * damp * w * dt / n > SAFE:
			n += 1
		var h := dt / n
		if absf(angle_difference(b.rotation, s["rw"])) > 1e-4:
			s["rt"] = b.rotation
		var target: float = s["rt"]
		if b == _root:
			target += _lean
		var x: float = s["rx"]
		var v: float = s["rv"]
		if _hold:
			x = target
			v = 0.0
		for j in n:
			v += (w * w * angle_difference(x, target) - c * v) * h
			x += v * h
		s["rv"] = v
		s["rx"] = x
		b.rotation = x
		s["rw"] = b.rotation
		if spring_positions:
			if not b.position.is_equal_approx(s["pw"]):
				s["pt"] = b.position
			var p: Vector2 = s["px"]
			var pv: Vector2 = s["pv"]
			var pt: Vector2 = s["pt"]
			if _hold:
				p = pt
				pv = Vector2.ZERO
			for j in n:
				pv += (w * w * (pt - p) - c * pv) * h
				p += pv * h
			s["pv"] = pv
			s["px"] = p
			b.position = p.round()
			s["pw"] = b.position
	if _hold:
		_draw_now = true
	_hold = false


func _unhold() -> void:
	for d: Array in _draw:
		var n: Node2D = d[0]
		if is_instance_valid(n) and n.transform.is_equal_approx(d[3]):
			_set_props(n, d[6])


func _hold_drawing() -> void:
	if not is_inside_tree():
		return
	var now := (_draw_now and _draw_acc >= MIN_HOLD) or _draw_acc >= 1.0 / draw_fps
	for d: Array in _draw:
		var t: Transform2D = (d[0] as Node2D).transform
		var was: Transform2D = d[1]
		if not (d[0] is Bone2D):
			var ds := (t.get_scale() - was.get_scale()).abs()
			var turn := absf(angle_difference(t.get_rotation(), was.get_rotation()))
			if t.origin.distance_to(was.origin) >= JUMP_PX or turn >= JUMP_RAD or maxf(ds.x, ds.y) >= JUMP_SCALE:
				now = true
		var art := d[4] as Sprite2D
		if art and is_instance_valid(art) and art.is_visible_in_tree():
			if art.frame != d[5]:
				now = d[5] != -1 or now
				d[5] = art.frame
		d[1] = t
		d[6] = _props(d[0])
	ticked = now
	if now:
		_draw_acc = 0.0 if _draw_now or _draw_acc < 1.0 / draw_fps else fmod(_draw_acc, 1.0 / draw_fps)
		_draw_now = false
	for d: Array in _draw:
		var n: Node2D = d[0]
		if now:
			d[2] = d[1]
			d[7] = d[6]
		elif n.transform != d[2]:
			_set_props(n, d[7])
		d[3] = n.transform


func _props(n: Node2D) -> Array:
	return [n.position, n.rotation, n.scale, n.skew]


func _set_props(n: Node2D, p: Array) -> void:
	if n.position != p[0]:
		n.position = p[0]
	if n.rotation != p[1]:
		n.rotation = p[1]
	if n.scale != p[2]:
		n.scale = p[2]
	if n.skew != p[3]:
		n.skew = p[3]


func _travel(dt: float) -> void:
	var at := global_position
	if _last_pos != Vector2.INF:
		_vel = _vel.lerp((at - _last_pos) / dt, minf(1.0, dt * 12.0))
	_last_pos = at
	var cap := minf(lean_max, LEAN_CAP)
	var want := clampf(_vel.x * lean_per_speed, -cap, cap)
	var w := TAU * 3.0
	_lean_v += (w * w * (want - _lean) - 2.0 * 0.35 * w * _lean_v) * dt
	_lean += _lean_v * dt
	if cap <= 0.0:
		_lean = 0.0
		_lean_v = 0.0


func hold() -> void:
	_hold = true


func will_tick() -> bool:
	return draw_fps <= 0.0 or _draw_acc >= 1.0 / draw_fps or (_draw_now and _draw_acc >= MIN_HOLD)


func will_tick_after(delta: float) -> bool:
	return draw_fps <= 0.0 or _draw_acc + maxf(delta, 0.0) >= 1.0 / draw_fps


func tick() -> void:
	_draw_now = true


func snap() -> void:
	_draw_now = true
	for b in _bones:
		_state[b]["rt"] = b.rotation
		_state[b]["pt"] = b.position
	snap_to_targets()
	_lean = 0.0
	_lean_v = 0.0
	_last_pos = Vector2.INF


func snap_to_targets() -> void:
	for b in _bones:
		var s: Dictionary = _state[b]
		s["rx"] = s["rt"]
		s["rv"] = 0.0
		b.rotation = s["rt"]
		s["rw"] = b.rotation
		if spring_positions:
			s["px"] = s["pt"]
			s["pv"] = Vector2.ZERO
			b.position = s["pt"]
			s["pw"] = b.position
