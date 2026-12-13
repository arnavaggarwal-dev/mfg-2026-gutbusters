extends StaticBody2D

const SIZE := 10.0

var boss: Node
var piece_id := -1
var attack_id := -1
var color := Color.WHITE
var crumbling := false

var _bullets: Node
var _t := 0.0


func _ready() -> void:
	_bullets = get_tree().get_first_node_in_group(&"bullets_layer")


func _physics_process(_delta: float) -> void:
	if crumbling or not _bullets:
		return
	var r := Rect2(global_position - Vector2(SIZE, SIZE) * 0.5, Vector2(SIZE, SIZE)).grow(1.0)
	for b in _bullets.get_children():
		if b is Bullet and not b.is_queued_for_deletion() and r.has_point(b.global_position):
			b.pop()


func _process(delta: float) -> void:
	if crumbling:
		_t += delta
		var dust := $Dust as Sprite2D
		dust.frame = mini(int(_t / 0.075), 3)


func tooted(dir: Vector2, charge: float) -> int:
	if crumbling or not is_instance_valid(boss):
		return 0
	return boss.shatter(piece_id, dir, charge)


func crumble() -> void:
	if crumbling:
		return
	crumbling = true
	$Shape.set_deferred(&"disabled", true)
	$Toot.remove_from_group(&"toot_target")
	($Art as CanvasItem).hide()
	var dust := $Dust as Sprite2D
	dust.modulate = color
	dust.show()
	$Crumble.start()
