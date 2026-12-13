class_name BanditLob
extends Lob

@export var squash := false
@export var home: PackedScene
var dir := Vector2.RIGHT
var flip := false

var _gone := false


func _ready() -> void:
	remove_from_group(&"chef_hazard")
	add_to_group(&"bandit_hazard")
	super()
	_sprite.flip_h = flip
	if squash:
		_hit.rotation = dir.angle() + PI / 2.0


func _update() -> void:
	super()
	_sprite.position = _sprite.position.round()
	_shadow.position = _shadow.position.round()
	if not squash:
		return
	var up := -_sprite.position.y + _shadow.position.y
	_shadow.scale = Vector2.ONE
	_shadow.rotation = dir.angle()
	_shadow.frame = _sprite.frame % _shadow.hframes
	_shadow.modulate.a = 0.6 if up < 24.0 else 0.4
	_sprite.rotation = dir.angle()


func _physics_process(delta: float) -> void:
	super(delta)
	if squash and not _landed:
		_shadow.frame = _sprite.frame % _shadow.hframes


func tooted(d: Vector2, charge: float) -> int:
	if not squash or _landed or _gone or home == null:
		return 0
	var layer := get_tree().get_first_node_in_group(&"bullets_layer")
	if not layer:
		return 0
	_gone = true
	var b: Bullet = home.instantiate()
	b.kind = &"roll"
	b.attack_id = attack_id
	b.position = _sprite.global_position.round()
	layer.add_child(b)
	b.reflect(d, false, charge)
	queue_free()
	return 1


func fizzle() -> void:
	if _gone:
		return
	_gone = true
	remove_from_group(&"bandit_hazard")
	_landed = true
	$Hit/Shape.set_deferred(&"disabled", true)
	$Splash.position = _sprite.position
	$Anim.play(&"fizzle")
