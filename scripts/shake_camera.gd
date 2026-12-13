extends Camera2D

@export var max_offset := Vector2(9, 7)
@export var decay := 1.7
@export var noise_speed := 95.0
@export var noise: FastNoiseLite
@export var punch_zoom := 1.25
@export var punch_frames := 2
@export var punch_min := 0.1
@export var kick_time := 0.08
@export var max_kick := 6.0

var _trauma := 0.0
var _punch := 0
var _t := 0.0
var _kick := Vector2.ZERO


func _ready() -> void:
	Juice.shake_requested.connect(add_trauma)
	Juice.zoom_requested.connect(punch)
	Juice.kick_requested.connect(kick)


func add_trauma(amount: float) -> void:
	_trauma = minf(_trauma + amount, 1.0)


func punch(amount: float) -> void:
	if amount >= punch_min:
		_punch = punch_frames


func kick(dir: Vector2, amount: float) -> void:
	_kick = (_kick + dir.normalized() * amount).limit_length(max_kick)


func _process(_delta: float) -> void:
	var real_dt := Juice.real_delta
	zoom = Vector2.ONE * (punch_zoom if _punch > 0 else 1.0)
	_punch = maxi(_punch - 1, 0)
	_kick *= pow(0.05, real_dt / kick_time)
	var shake := Vector2.ZERO
	if _trauma > 0.0:
		_trauma = maxf(_trauma - decay * real_dt, 0.0)
		_t += real_dt * noise_speed
		var s := _trauma * _trauma * 1.6
		shake = Vector2(max_offset.x * s * noise.get_noise_2d(_t, 0.0), max_offset.y * s * noise.get_noise_2d(0.0, _t))
	offset = (shake + _kick).round()
