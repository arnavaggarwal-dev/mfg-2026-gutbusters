class_name ReelWindow
extends Node2D

signal clunked(k: int, sym: StringName)
signal nudged(k: int, before: StringName, after: StringName)
signal teetering(k: int, sym: StringName)
signal lamp_broken(k: int)
signal fed(k: int)
signal foiled(k: int)

const STRIPS := [
	[&"cherry", &"lemon", &"gas", &"grape", &"cherry", &"lemon", &"gas", &"grape", &"cherry", &"lemon", &"gas", &"grape"],
	[&"bar2", &"bar", &"bar3", &"gas", &"bar2", &"bar", &"bar3", &"gas", &"bar2", &"bar", &"bar3", &"gas"],
	[&"bell", &"bell3", &"gas", &"bell2", &"bell", &"bell3", &"gas", &"bell2", &"bell", &"bell3", &"gas", &"bell2"],
]
const STAR_CELLS := {1: [], 2: [4], 3: [4, 8]}
const RANK := {&"cherry": 1, &"lemon": 2, &"grape": 3, &"bar": 1, &"bar2": 2, &"bar3": 3,
	&"bell": 1, &"bell2": 2, &"bell3": 3, &"gas": 0, &"star": 3, &"seven": 3}
const CELL := [&"cherry", &"lemon", &"grape", &"bar", &"bar2", &"bar3", &"bell", &"bell2", &"bell3", &"gas",
	&"star", &"seven"]
const CELLS := preload("res://assets/sprites/one_armed_bandit/rig/reel_cells.png")
const STRIP_PATH := "res://assets/sprites/one_armed_bandit/rig/reel_strip_%d_%d.png"
const STEPS: Array[float] = [0.06, 0.08, 0.10]
const BIG_STEPS: Array[float] = [0.10, 0.14, 0.18]
const FED_MAX := 2
const JAM_GAP := 0.08
const BLUR_FPS := 12.0
const STEP := 1.0 / 12.0

enum { STILL, SPIN, SLOW, TEETER, JAM }

var strips: Array = []
var stops: Array[int] = [0, 1, 0]
var fed_count: Array[int] = [0, 0, 0]
var form := 1
var lamps: Array[int] = [0, 0, 0]
var hold_open := false
var foil_k := -1
var foils: Array[bool] = [false, false, false]
var nudged_this_spin: Array[bool] = [false, false, false]

var _mode: Array[int] = [STILL, STILL, STILL]
var _t: Array[float] = [0.0, 0.0, 0.0]
var _big: Array[bool] = [false, false, false]
var _tempo: Array[float] = [1.0, 1.0, 1.0]
var _jerks: Array[int] = [0, 0, 0]
var _slide: Array[float] = [0.0, 0.0, 0.0]
var _blur_t := 0.0
var _deferred: Array = []
var _restore := false
var _shown: Array = []
var _restore_ticks := 0

@onready var _strip: Array[Sprite2D] = [$"../Reel1/Strip", $"../Reel2/Strip", $"../Reel3/Strip"]
@onready var _blur: Array[Sprite2D] = [$"../Reel1/Blur", $"../Reel2/Blur", $"../Reel3/Blur"]
@onready var _seven: Array[Sprite2D] = [$"../Reel1/Seven", $"../Reel2/Seven", $"../Reel3/Seven"]
@onready var _lamp: Array[Sprite2D] = [$"../HoldLamp1", $"../HoldLamp2", $"../HoldLamp3"]
@onready var _tally: Sprite2D = $"../Door/GasTally"


func _ready() -> void:
	set_form(1)


func _process(delta: float) -> void:
	_blur_t += delta
	for k in 3:
		_step(k, delta)
		_draw_reel(k)


func _step(k: int, delta: float) -> void:
	match _mode[k]:
		SPIN:
			pass
		SLOW:
			_t[k] += delta
			var steps := BIG_STEPS if _big[k] else STEPS
			var total := 0.0
			for s in steps:
				total += s
			if _t[k] >= total / _tempo[k]:
				_mode[k] = TEETER
				_t[k] = 0.0
				teetering.emit(k, symbol(k))
		TEETER:
			_t[k] += delta
		JAM:
			_t[k] += delta
			while _jerks[k] > 0 and _t[k] >= JAM_GAP:
				_t[k] -= JAM_GAP
				_jerks[k] -= 1
				stops[k] = (stops[k] + 1) % 12
			if _jerks[k] <= 0:
				_mode[k] = STILL
		STILL:
			_slide[k] = maxf(_slide[k] - delta / 0.12, 0.0)


func _draw_reel(k: int) -> void:
	var spins := _mode[k] == SPIN
	_blur[k].visible = spins
	_strip[k].visible = not spins
	if spins:
		_blur[k].frame = (int(_blur_t * BLUR_FPS) + k) % 3
		return
	var pos := float(stops[k])
	match _mode[k]:
		SLOW:
			var steps := BIG_STEPS if _big[k] else STEPS
			var n := 0
			var acc := 0.0
			for s in steps:
				acc += s
				if _t[k] >= acc / _tempo[k]:
					n += 1
			pos = stops[k] - 3 + n
		TEETER:
			var wob := 1.0 if int(_t[k] / STEP) % 2 == 0 else 3.0
			pos = stops[k] - wob / 9.0
		STILL:
			pos = stops[k] - ceilf(_slide[k] * 3.0) / 3.0
	var y := roundi(102.0 - 9.0 * fposmod(pos, 12.0))
	if y < 0:
		y += 108
	_strip[k].region_rect = Rect2(0, y, 10, 21)


func spin(new_stops: Array) -> void:
	_apply_deferred()
	_unshow()
	for k in 3:
		stops[k] = int(new_stops[k]) % 12
		_mode[k] = SPIN
		nudged_this_spin[k] = false
		foils[k] = false
	hold_open = false


func spin_one(k: int, stop: int) -> void:
	stops[k] = stop % 12
	_mode[k] = SPIN
	nudged_this_spin[k] = false


func slow(k: int, big := false) -> void:
	if _mode[k] == STILL:
		return
	_mode[k] = SLOW
	_t[k] = 0.0
	_big[k] = big
	_tempo[k] = maxf(owner.tempo(), 0.1) if owner and owner.has_method(&"tempo") else 1.0


func clunk(k: int) -> StringName:
	_mode[k] = STILL
	_slide[k] = 0.0
	var sym := symbol(k)
	clunked.emit(k, sym)
	return sym


func land_all() -> void:
	for k in 3:
		if _mode[k] != STILL:
			_mode[k] = STILL
			_slide[k] = 0.0


func land_on(k: int, sym: StringName) -> void:
	for i in 12:
		var at := (stops[k] + i) % 12
		if strips[k][at] == sym:
			stops[k] = at
			break
	_mode[k] = STILL
	_slide[k] = 1.0


func jam() -> void:
	for k in 3:
		_mode[k] = JAM
		_t[k] = JAM_GAP
		_jerks[k] = 3
	hold_open = false


func idle_tick() -> void:
	if _restore:
		_restore_ticks += 1
		if _restore_ticks >= 3:
			_unshow()
	for k in 3:
		if _mode[k] == STILL:
			stops[k] = (stops[k] + 1) % 12
			_slide[k] = 1.0


func spinning() -> bool:
	for m in _mode:
		if m != STILL:
			return true
	return false


func is_slowing(k: int) -> bool:
	return _mode[k] == SLOW or _mode[k] == TEETER


func symbol(k: int) -> StringName:
	return strips[k][stops[k]]


func rank(sym: StringName) -> int:
	return RANK.get(sym, 0)


func tooted(dir: Vector2, _charge: float) -> int:
	if foil_k >= 0 and not foils[foil_k]:
		foils[foil_k] = true
		var k := foil_k
		foil_k = -1
		foiled.emit(k)
		return 1
	for k in 3:
		if is_slowing(k) and not nudged_this_spin[k]:
			nudge(k)
			return 1
	if hold_open:
		var k := _lamp_on_line(dir)
		if k >= 0:
			break_lamp(k)
			return 1
	return 0


func nudge(k: int) -> void:
	var before := symbol(k)
	nudged_this_spin[k] = true
	stops[k] = (stops[k] + 1) % 12
	nudged.emit(k, before, symbol(k))


func break_lamp(k: int) -> void:
	lamps[k] = 2
	_lamp[k].frame = 2
	lamp_broken.emit(k)


func _lamp_on_line(dir: Vector2) -> int:
	var player := get_tree().get_first_node_in_group(&"player") as Node2D
	var from := player.global_position if player else global_position + Vector2(0, 40)
	var d := dir.normalized() if dir != Vector2.ZERO else from.direction_to(global_position)
	var best := -1
	var gap := INF
	for k in 3:
		if lamps[k] != 1:
			continue
		var to := _lamp[k].global_position + Vector2(3, 2) - from
		var off := absf(d.cross(to)) + (100.0 if d.dot(to) < 0.0 else 0.0)
		if off < gap:
			gap = off
			best = k
	return best


func hold(keep: Array) -> void:
	for k in 3:
		lamps[k] = 1 if keep[k] else 0
		_lamp[k].frame = lamps[k]
	hold_open = true


func close_hold() -> void:
	hold_open = false


func lamps_off() -> void:
	hold_open = false
	for k in 3:
		lamps[k] = 0
		_lamp[k].frame = 0


func feed() -> int:
	var k := -1
	for r in 3:
		if fed_count[r] < FED_MAX and (k < 0 or fed_count[r] < fed_count[k]):
			k = r
	if k < 0:
		return -1
	var cell := _feed_cell(k)
	if cell < 0:
		return -1
	fed_count[k] += 1
	_tally.frame = mini(fed_count[0] + fed_count[1] + fed_count[2], 6)
	if is_slowing(k) and cell == stops[k]:
		_deferred.append([k, cell])
	else:
		strips[k][cell] = &"gas"
		_rebuild(k)
	fed.emit(k)
	return k


func _feed_cell(k: int) -> int:
	var pending := []
	for d in _deferred:
		if d[0] == k:
			pending.append(d[1])
	for want in [3, 2, 1]:
		for i in 12:
			var s: StringName = strips[k][i]
			if s != &"gas" and s != &"star" and rank(s) == want and i not in pending:
				return i
	return -1


func _apply_deferred() -> void:
	for d in _deferred:
		strips[d[0]][d[1]] = &"gas"
		_rebuild(d[0])
	_deferred.clear()


func set_form(p: int) -> void:
	form = clampi(p, 1, 3)
	strips.clear()
	for k in 3:
		var s: Array = STRIPS[k].duplicate()
		for i: int in STAR_CELLS[form]:
			s[i] = &"star"
		strips.append(s)
	fed_count = [0, 0, 0]
	_deferred.clear()
	_restore = false
	_shown.clear()
	if _tally:
		_tally.frame = 0
	_rebuild_all()


func show_cell(k: int, i: int, sym: StringName) -> void:
	_shown.append([k, i, strips[k][i]])
	strips[k][i] = sym
	_restore = true
	_restore_ticks = 0
	_rebuild(k)


func _unshow() -> void:
	if not _restore:
		return
	_restore = false
	for e: Array in _shown:
		strips[e[0]][e[1]] = e[2]
	_shown.clear()
	_rebuild_all()


func rig_seven(k: int, on: bool) -> void:
	_seven[k].visible = on


func sevens_off() -> void:
	for s in _seven:
		s.visible = false


func foil_open(k: int, on: bool) -> void:
	if on:
		foil_k = k
	elif foil_k == k:
		foil_k = -1


func _rebuild_all() -> void:
	for k in 3:
		_rebuild(k)


func _rebuild(k: int) -> void:
	if _strip.is_empty():
		return
	var img: Image = (load(STRIP_PATH % [k + 1, form]) as Texture2D).get_image()
	img.convert(Image.FORMAT_RGBA8)
	var cells: Image = CELLS.get_image()
	cells.convert(Image.FORMAT_RGBA8)
	var base: Array = STRIPS[k].duplicate()
	for i: int in STAR_CELLS[form]:
		base[i] = &"star"
	for i in 12:
		if strips[k][i] == base[i]:
			continue
		var src := Rect2i(CELL.find(strips[k][i]) * 10, 0, 10, 9)
		var r0 := (12 - i) % 12
		for row in [r0, r0 + 12]:
			img.blit_rect(cells, src, Vector2i(0, row * 9))
	_strip[k].texture = ImageTexture.create_from_image(img)
