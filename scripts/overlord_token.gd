extends Bullet

const SETTLE := 12.0
const FLAT_LIFE := 2.5

var settled := false


func _physics_process(delta: float) -> void:
	super(delta)
	if not settled and not reflected and _t > 0.05 and velocity.length() < SETTLE:
		_settle()


func _settle() -> void:
	settled = true
	velocity = Vector2.ZERO
	curve = 0.0
	accel = 0.0
	set_deferred(&"collision_layer", 0)
	var sprite: AnimatedSprite2D = $Sprite
	var flat := StringName(String(kind) + "_flat")
	if sprite.sprite_frames.has_animation(flat):
		sprite.play(flat)
	sprite.rotation = 0.0
	face_velocity = false
	$Life.start(FLAT_LIFE)
