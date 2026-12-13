extends TextureRect

@export var key_tex: Texture2D
@export var pad_tex: Texture2D


func _ready() -> void:
	Juice.device_changed.connect(_show)
	_show(Juice.pad)


func _show(pad: bool) -> void:
	texture = pad_tex if pad else key_tex
