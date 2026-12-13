extends Node2D

var target: Node2D

@onready var _trail: CPUParticles2D = $Trail


func _process(_delta: float) -> void:
	if is_instance_valid(target) and not target.is_queued_for_deletion():
		global_position = target.global_position
	elif _trail.emitting:
		_trail.emitting = false
		$Glint.hide()
		$FreeTimer.start()
