extends CPUParticles2D


func burst(dir := Vector2.ZERO, colors := PackedColorArray(), count := 0) -> void:
	if dir != Vector2.ZERO:
		direction = dir
	if count > 0:
		amount = count
	if not colors.is_empty() and color_initial_ramp:
		var offsets := PackedFloat32Array()
		for i in colors.size():
			offsets.append(float(i) / colors.size())
		color_initial_ramp.offsets = offsets
		color_initial_ramp.colors = colors
	restart()
