extends Bullet

signal broken(at: Vector2, dir: Vector2, perfect: bool, charge: float)

var flies := 0
var driven := true
var rev := 0.0:
	set(v):
		rev = v
		if is_node_ready():
			_sprite.play(&"giant_fly_blur" if v >= 0.5 else &"giant_fly")
			_sprite.speed_scale = lerpf(1.0, 3.0, clampf(v, 0.0, 1.0))


func _physics_process(delta: float) -> void:
	if not driven:
		super(delta)
		return
	_t += delta
	position += velocity * delta


func face_to(angle: float, shudder := 0.0) -> void:
	_sprite.rotation = angle
	_sprite.position = Vector2(roundf(randf_range(-shudder, shudder)), roundf(randf_range(-shudder, shudder)))


func zip() -> void:
	($ZipAnim as AnimationPlayer).play(&"zip")


func reflect(dir: Vector2, perfect: bool, charge := 0.0) -> void:
	if reflected or not reflectable:
		return
	if charge >= 0.99:
		driven = false
		face_velocity = true
		super(dir, perfect, charge)
		return
	reflected = true
	broken.emit(global_position, dir, perfect, charge)
	pop()


func _on_screen_exited() -> void:
	if reflected:
		super()
