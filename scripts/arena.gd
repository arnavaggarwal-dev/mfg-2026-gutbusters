extends Node2D

@onready var _react: AnimationPlayer = $React


func react(clip: StringName) -> void:
	if not _react.has_animation(clip):
		return
	if _react.is_playing():
		_react.seek(_react.current_animation_length, true)
	_react.stop()
	_react.play(clip)
