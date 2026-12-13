extends Node

const FRAMES := 5
static var clock: Node

@export var targets: Array[NodePath] = []
@export var players: Array[NodePath] = []

var _nodes: Array[Node2D] = []
var _real: Array = []
var _shown: Array = []
var _anims: Array[AnimationPlayer] = []
var _acc := 0.0


func _ready() -> void:
	for p in targets:
		var n := get_node_or_null(p) as Node2D
		if n:
			_nodes.append(n)
			_real.append(null)
			_shown.append(null)
	for p in players:
		var a := get_node_or_null(p) as AnimationPlayer
		if a:
			_anims.append(a)
	RenderingServer.frame_pre_draw.connect(_hold)
	get_tree().process_frame.connect(_unhold)


func _process(delta: float) -> void:
	_acc += delta
	if DisplayServer.get_name() == "headless":
		_advance()


func _advance() -> void:
	for a in _anims:
		if is_instance_valid(a):
			a.advance(_acc)
	_acc = 0.0


func _hold() -> void:
	if not is_inside_tree():
		return
	var tick: bool = clock.ticked if is_instance_valid(clock) else Engine.get_process_frames() % FRAMES == 0
	if tick:
		_advance()
	for i in _nodes.size():
		var n := _nodes[i]
		if not is_instance_valid(n):
			continue
		_real[i] = n.position
		if tick or _shown[i] == null:
			_shown[i] = n.global_position
		else:
			n.global_position = _shown[i]


func _unhold() -> void:
	for i in _nodes.size():
		if _real[i] != null and is_instance_valid(_nodes[i]):
			_nodes[i].position = _real[i]
			_real[i] = null
