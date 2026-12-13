class_name Explosion
extends Area2D

@export var damage := 12.0
@export var big := false
@export var harmless := false
@export var dir := Vector2.ZERO
@export var hit_big := false
var attack_id := -1

var _hit_boss := false


func _ready() -> void:
	Juice.sfx(&"Boom")
	if big:
		scale = Vector2(1.6, 1.6)
		($Shock as Node2D).scale = Vector2(2, 2) / scale
	if harmless:
		collision_mask = 0
		return
	Juice.shake(0.35 if big else 0.16)


func _on_area_entered(area: Area2D) -> void:
	if area is Bullet and not area.reflected:
		area.pop()
	elif area.is_in_group(&"boss_hurtbox") and not _hit_boss:
		_hit_boss = true
		var d := dir if dir != Vector2.ZERO else global_position.direction_to(area.global_position)
		area.owner.take_damage(damage, global_position, d, hit_big or big, attack_id)
		if big:
			Juice.hitstop(0.12)
			Juice.kick(d, 3.0)
