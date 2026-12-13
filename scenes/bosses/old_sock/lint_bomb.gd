extends Bullet

const LINT := preload("res://scenes/bosses/old_sock/lint.tscn")
const PUFF := preload("res://scenes/bosses/old_sock/lint_puff.tscn")
const LINT_HALO := preload("res://scenes/bosses/old_sock/lint_halo.tscn")
const HOLD := 0.4
const HALO := Vector2(12.0, 17.0)

@export var burst_count := 8
@export var burst_speed := 40.0


func _ready() -> void:
	super()
	$Birth.stop()
	_sprite.self_modulate = Color.WHITE
	_sprite.scale = Vector2.ONE


func halt() -> void:
	velocity = Vector2.ZERO
	accel = 0.0


func burst() -> void:
	if reflected or is_queued_for_deletion():
		return
	var offset := randf() * TAU
	for i in burst_count:
		var dir := Vector2.from_angle(offset + TAU * (i + randf_range(0.2, 0.8)) / burst_count)
		var b: Bullet = LINT.instantiate()
		b.kind = &"lint"
		b.attack_id = attack_id
		b.position = position + dir * randf_range(HALO.x, HALO.y)
		b.velocity = dir * burst_speed * randf_range(0.75, 1.15)
		b.delay = HOLD
		b.wave_amp = 2.0
		b.wave_hz = randf_range(0.8, 1.4)
		get_parent().add_child(b)
	Juice.spawn(PUFF, global_position)
	Juice.shake(0.2)
	queue_free()


func reflect(dir: Vector2, perfect: bool, charge := 0.0) -> void:
	if reflected or not reflectable:
		return
	$Anim.stop()
	_sprite.scale = Vector2.ONE
	_sprite.play(&"lint_bomb")
	super(dir, perfect, charge)


func _on_area_entered(area: Area2D) -> void:
	var home := reflected and not _spent and area.is_in_group(&"boss_hurtbox")
	super(area)
	if home:
		Juice.spawn(PUFF, global_position, &"trails_layer")
		Juice.spawn(LINT_HALO, global_position, &"trails_layer")
