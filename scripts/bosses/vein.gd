extends Node2D

signal arrived(vein: Node2D)
signal backfired(vein: Node2D)

@export var reveal := 0.0:
	set(v):
		reveal = v
		_trim()
@export var back := 0.0

var attack_id := -1
var tempo := 1.0
var from := Vector2.ZERO
var to := Vector2.ZERO
var bow := 14.0
var charge := 0.0
var backfiring := false
var _baked := PackedVector2Array()
var _back_from := 1.0

@onready var _line: Line2D = $Line
@onready var _bulge: PathFollow2D = $Path/Bulge
@onready var _zit: Node2D = $Zit
@onready var _anim: AnimationPlayer = $Anim
@onready var _swell: Node2D = $Path/Bulge/Swell


func _ready() -> void:
	global_position = from
	var span := to - from
	var c := Curve2D.new()
	var mid := span * 0.5 + span.orthogonal().normalized() * bow
	c.add_point(Vector2.ZERO)
	c.add_point(mid, -span * 0.25, span * 0.25)
	c.add_point(span)
	$Path.curve = c
	_baked = c.get_baked_points()
	_zit.position = span
	_zit.tempo = tempo
	_zit.attack_id = attack_id
	_anim.speed_scale = tempo
	_anim.play(&"run")
	_trim()


func _process(_delta: float) -> void:
	if backfiring:
		_bulge.progress_ratio = _back_from * (1.0 - back)
	var ahead: Vector2 = $Path.curve.sample_baked(minf(_bulge.progress + 2.0, $Path.curve.get_baked_length()))
	var behind: Vector2 = $Path.curve.sample_baked(maxf(_bulge.progress - 2.0, 0.0))
	if ahead != behind:
		_swell.global_rotation = snappedf(behind.angle_to_point(ahead), PI / 4.0)


func _trim() -> void:
	if not is_node_ready() or _baked.is_empty():
		return
	var n := clampi(int(ceil(reveal * (_baked.size() - 1))) + 1, 0, _baked.size())
	_line.points = _baked.slice(0, n) if reveal > 0.0 else PackedVector2Array()


func _grow() -> void:
	Juice.sfx(&"Rise")


func zit_rise() -> void:
	if is_instance_valid(_zit):
		_zit.rise()


func zit_ripen() -> void:
	if is_instance_valid(_zit):
		_zit.ripen(0.15)


func _arrive() -> void:
	if not is_instance_valid(_zit) or _zit.state == _zit.State.GONE:
		return
	Juice.sfx(&"Chomp")
	_zit.burst()
	arrived.emit(self)


func zit_fizzle() -> void:
	if is_instance_valid(_zit):
		_zit.fizzle()


func backfire(hop_charge: float) -> void:
	if backfiring:
		return
	charge = hop_charge
	backfiring = true
	_back_from = _bulge.progress_ratio
	_anim.play(&"backfire")


func _backfired() -> void:
	backfired.emit(self)


func fizzle() -> void:
	if backfiring or _anim.current_animation == &"fizzle":
		return
	_anim.play(&"fizzle")
