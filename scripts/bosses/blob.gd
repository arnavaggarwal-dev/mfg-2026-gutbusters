extends Bullet

@export var fork_deg := 20.0
@export var forks_left := 2
var tempo := 1.0


func _ready() -> void:
	super()
	if forks_left > 0:
		$Wobble.speed_scale = tempo
		$Wobble.play(&"fork")


func stop_forking() -> void:
	forks_left = 0
	$Wobble.stop()
	_sprite.scale = Vector2.ONE


func fork() -> void:
	if forks_left <= 0 or reflected or is_queued_for_deletion():
		return
	var scene: PackedScene = load(scene_file_path)
	for s in [-1.0, 1.0]:
		var b: Bullet = scene.instantiate()
		b.kind = kind
		b.attack_id = attack_id
		b.forks_left = forks_left - 1
		b.tempo = tempo
		b.velocity = velocity.rotated(deg_to_rad(fork_deg) * s)
		b.position = position
		get_parent().add_child.call_deferred(b)
	pop()
