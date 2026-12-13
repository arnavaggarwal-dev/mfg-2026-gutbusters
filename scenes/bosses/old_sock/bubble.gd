extends Bullet

const DROPLET := preload("res://scenes/bosses/old_sock/droplet.tscn")
const POP := preload("res://scenes/bosses/old_sock/bubble_pop.tscn")
const LOCK_ON := preload("res://scenes/fx/lock_on.tscn")

@export var droplets := 4


func _ready() -> void:
	super()
	$Life.timeout.disconnect(queue_free)
	$Life.timeout.connect(pop)


func reflect(dir: Vector2, perfect: bool, charge := 0.0) -> void:
	if reflected:
		return
	reflected = true
	var boss := get_tree().get_first_node_in_group(&"boss_hurtbox") as Node2D
	for i in droplets:
		var d: Bullet = DROPLET.instantiate()
		d.kind = &"droplet"
		d.attack_id = attack_id
		d.position = position + Vector2.from_angle(TAU * i / droplets) * 3.0
		get_parent().add_child(d)
		var aim := dir.rotated(deg_to_rad(lerpf(-14.0, 14.0, float(i) / maxi(droplets - 1, 1))))
		d.reflect(aim, perfect, charge)
		if boss and absf(aim.angle_to(boss.global_position - d.global_position)) <= deg_to_rad(ASSIST_DEG):
			var fx := Juice.spawn(LOCK_ON, d.global_position)
			if fx:
				fx.target = d
	pop()


func pop() -> void:
	if is_queued_for_deletion():
		return
	Juice.spawn.call_deferred(POP, global_position)
	Juice.sfx(&"Pop")
	queue_free()
