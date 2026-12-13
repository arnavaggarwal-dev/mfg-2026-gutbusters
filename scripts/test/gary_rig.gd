extends Node2D

const CLIPS: Array[StringName] = [&"idle", &"wave", &"hop", &"reach", &"faces", &"poses", &"forms"]

var _clip := 0

@onready var _anim: AnimationPlayer = %Anim
@onready var _name: Label = %ClipName
@onready var _hand: Marker2D = $Gary/Skeleton/Belly/IKHandR


func _ready() -> void:
	_play()


func _process(_delta: float) -> void:
	if CLIPS[_clip] == &"reach":
		_hand.global_position = get_global_mouse_position()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_accept"):
		_clip = (_clip + 1) % CLIPS.size()
		_play()


func _play() -> void:
	_anim.play(&"RESET")
	_anim.advance(0)
	_anim.play(CLIPS[_clip])
	_name.text = "%s   (space: next clip)" % CLIPS[_clip]
