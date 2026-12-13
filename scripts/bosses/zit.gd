extends Node2D

signal popped(zit: Node2D)

const MUZZLE := preload("res://scenes/fx/muzzle.tscn")
const CREAM := Color("ead4aa")

enum State { RISING, UP, RIPE, POPPED, GONE }

@export var kind := &"ring"
@export var stomp_radius := 8.0
@export var min_charge := 0.0
@export var auto_rise := true
@export var alt_texture: Texture2D

var attack_id := -1
var tempo := 1.0:
	set(v):
		tempo = v
		if is_node_ready():
			_anim.speed_scale = v
			_bounce.speed_scale = v
var cell := Vector2i.ZERO
var state := State.RISING
var quiet := false

@onready var _anim: AnimationPlayer = $Anim
@onready var _bounce: AnimationPlayer = $Bounce
@onready var _hit: Area2D = $Hit


func _ready() -> void:
	if alt_texture and (cell.x + cell.y) % 2 == 1:
		($Sprite as Sprite2D).texture = alt_texture
	_anim.speed_scale = tempo
	_bounce.speed_scale = tempo
	if auto_rise:
		rise()
	else:
		hide()


func rise_after(delay: float) -> void:
	if delay <= 0.0:
		rise()
		return
	hide()
	$RiseTimer.start(delay / tempo)


func rise() -> void:
	if state == State.GONE:
		return
	state = State.RISING
	_anim.play(&"rise")


func _rising() -> void:
	show()
	if not quiet:
		Juice.sfx(&"Rise")


func up() -> void:
	if state != State.GONE:
		state = State.UP


func ripen(tremble_after := -1.0) -> void:
	if state != State.UP and state != State.RISING:
		return
	state = State.RIPE
	_anim.play(&"ripen")
	if tremble_after >= 0.0:
		$TrembleTimer.start(maxf(tremble_after, 0.01) / tempo)


func tremble() -> void:
	if state == State.RIPE:
		_anim.play(&"tremble")


func burst() -> void:
	if state == State.GONE or state == State.POPPED:
		return
	state = State.POPPED
	$TrembleTimer.stop()
	_anim.play(&"pop_refill" if kind == &"checker" else &"pop")
	_anim.seek(0.0, true, true)


func _popped() -> void:
	if not quiet:
		Juice.sfx(&"Pop")
	if kind != &"checker":
		_puff()
	popped.emit(self)


func can_stomp(charge: float) -> bool:
	return (state == State.UP or state == State.RIPE) and charge >= min_charge


func squish() -> void:
	state = State.GONE
	$TrembleTimer.stop()
	$RiseTimer.stop()
	_hit.set_meta(&"harmless", true)
	_hit.get_node(^"Shape").set_deferred(&"disabled", true)
	_anim.play(&"squish")


func _squished() -> void:
	Juice.sfx(&"Splat")
	_puff()


func fizzle() -> void:
	if state == State.GONE or (state == State.POPPED and kind != &"checker"):
		return
	state = State.GONE
	$TrembleTimer.stop()
	$RiseTimer.stop()
	_hit.set_meta(&"harmless", true)
	if not visible:
		queue_free()
		return
	_anim.play(&"sink")


func jiggle() -> void:
	_bounce.stop()
	_bounce.play(&"jiggle")


func swell() -> void:
	if state == State.UP:
		_anim.play(&"swell")


func _swelling() -> void:
	Juice.sfx(&"Rise")


func _puff() -> void:
	var m: Node2D = MUZZLE.instantiate()
	m.theme = &"wet"
	m.tint = CREAM
	get_parent().add_child(m)
	m.global_position = global_position + Vector2(0, -3)
	m.rotation = -PI / 2.0
