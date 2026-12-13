extends Bullet

const HOME_ALPHA := 0.6
const WING_STEP := 5

var driven := true
var follow_trail := false
var swarm: Node = null
var slot := Vector2.ZERO
var state := 0
var puff: Node2D = null
var homing_home := false


func _physics_process(delta: float) -> void:
	if _sprite.animation == &"fly":
		var n := _sprite.sprite_frames.get_frame_count(&"fly")
		_sprite.set_frame_and_progress(int(Engine.get_physics_frames() / float(WING_STEP)) % n, 0.0)
	if not driven:
		super(delta)
		return
	_t += delta
	position += velocity * delta
	if spin != 0.0:
		_sprite.rotation += spin * delta
	elif absf(velocity.x) > 4.0:
		_sprite.flip_h = velocity.x < 0.0


func reflect(dir: Vector2, perfect: bool, charge := 0.0) -> void:
	if reflected or not reflectable:
		return
	super(dir, perfect, charge)
	_sprite.play(&"fly_dizzy")
	_sprite.flip_h = false
	spin = 12.0
	driven = follow_trail
	if follow_trail:
		_target = get_tree().get_first_node_in_group(&"boss_hurtbox") as Node2D
	if is_instance_valid(swarm):
		swarm.member_reflected(self, dir, perfect, charge)


func home() -> void:
	if homing_home or reflected:
		return
	homing_home = true
	state = 2
	reflectable = false
	set_meta(&"harmless", true)
	set_deferred(&"collision_layer", 0)
	modulate.a = HOME_ALPHA
	_sprite.play(&"fly_sleepy")


func leave() -> void:
	state = 3
	reflectable = false
	set_meta(&"harmless", true)
	set_deferred(&"collision_layer", 0)


func _on_screen_exited() -> void:
	if not homing_home:
		super()
