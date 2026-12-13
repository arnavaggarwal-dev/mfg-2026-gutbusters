extends Node2D

@export var moods := {&"idle": 0}
@export var pupil_reach := Vector2(1.5, 1.0)
@export var blink_gap := Vector2(1.8, 4.2)
@export var shut_moods: PackedStringArray = ["hurt", "laugh"]
@export var hide_pupil_moods: PackedStringArray = ["hurt", "laugh", "dizzy", "dead"]
@export var cross_moods: PackedStringArray = []
@export var local_look := false
@export var no_blink_moods: PackedStringArray = ["lock", "inhale", "shout", "rage"]
@export var min_hold := 0.3

var mood := &"idle"
var _clip_mood := &"idle"
var _react := &""
var _react_t := 0.0
var _blink_t := 0.0
var _blink := 0.0
var _looks: Array[Vector2] = []
var _pupils: Array[Sprite2D] = []
var _pupil_rest: Array[Vector2] = []
var _player: Node2D
var _last_us := 0
var _held := 100.0
var _pending := &""
var _stare := 0.0

@onready var _features := get_node_or_null(^"Features") as Sprite2D
@onready var _lids := get_node_or_null(^"Lids") as Sprite2D


func _ready() -> void:
	_player = get_tree().get_first_node_in_group(&"player")
	for n in [&"PupilL", &"PupilR", &"Pupil"]:
		var p := get_node_or_null(NodePath(n)) as Sprite2D
		if p:
			_pupils.append(p)
			_pupil_rest.append(p.position)
			_looks.append(Vector2.ZERO)
	_blink_t = randf_range(blink_gap.x, blink_gap.y)
	_apply()


func set_mood(m: StringName, force := false) -> void:
	var want := m if m != &"" else &"idle"
	if force or _held >= min_hold or _react != &"":
		_clip_mood = want
		_pending = &""
		_apply()
	else:
		_pending = want


func stare(seconds: float) -> void:
	_stare = maxf(_stare, seconds)
	_blink = 0.0


func watch(n: Node2D) -> void:
	_player = n if n else get_tree().get_first_node_in_group(&"player")


func react(m: StringName, hold: float) -> void:
	_react = m
	_react_t = hold
	_apply()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var real := 0.0 if _last_us == 0 else minf((now - _last_us) / 1000000.0, 0.1)
	_last_us = now
	_held += Juice.real_delta
	_stare = maxf(_stare - Juice.real_delta, 0.0)
	if _pending != &"" and _held >= min_hold:
		_clip_mood = _pending
		_pending = &""
		_apply()
	if _react_t > 0.0:
		_react_t -= real
		if _react_t <= 0.0:
			_react = &""
			_apply()
	_blink_t -= real
	if _stare > 0.0 or no_blink_moods.has(String(mood)):
		_blink = 0.0
		_blink_t = maxf(_blink_t, 0.4)
	elif _blink_t <= 0.0:
		_blink = 0.14
		_blink_t = randf_range(blink_gap.x, blink_gap.y)
		if randf() < 0.2:
			_blink_t = 0.3
	_blink = maxf(_blink - real, 0.0)
	_lids_and_pupils(real)


func _lids_and_pupils(real: float) -> void:
	var shut := shut_moods.has(String(mood))
	if _lids:
		var last := _lids.hframes * _lids.vframes - 1
		if shut:
			_lids.frame = last
		elif _blink > 0.0 and not hide_pupil_moods.has(String(mood)):
			_lids.frame = last if _blink < 0.1 and _blink > 0.04 else mini(1, last)
		else:
			_lids.frame = 0
	if _pupils.is_empty():
		return
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player")
	var cross := cross_moods.has(String(mood))
	var mid := 0.0
	for r in _pupil_rest:
		mid += r.x / _pupil_rest.size()
	var no_pupil := hide_pupil_moods.has(String(mood)) or _blink > 0.04
	for i in _pupils.size():
		var want := Vector2.ZERO
		var inward := Vector2.ZERO
		if is_instance_valid(_player) and mood != &"dizzy":
			var from := to_global(_pupil_rest[i]) if cross else global_position
			var d := _player.global_position - from
			if local_look:
				d = global_transform.orthonormalized().basis_xform_inv(d)
			want = (d / maxf(d.length(), 24.0)).clamp(-Vector2.ONE, Vector2.ONE)
			if cross:
				inward.x = signf(mid - _pupil_rest[i].x)
		elif mood == &"dizzy":
			var t := Time.get_ticks_msec() / 1000.0
			want = Vector2(cos(t * 14.0), sin(t * 14.0))
		_looks[i] = _looks[i].lerp(want, minf(1.0, real * 18.0))
		var p := _pupils[i]
		p.visible = not no_pupil
		p.position = (_pupil_rest[i] + _looks[i] * pupil_reach + inward).round()


func _apply() -> void:
	var was := mood
	mood = _react if _react != &"" else _clip_mood
	if mood != was:
		_held = 0.0
	if _features:
		_features.frame = moods.get(mood, moods.get(&"idle", 0))
	if is_inside_tree():
		_lids_and_pupils(0.0)
