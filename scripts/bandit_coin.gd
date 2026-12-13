extends Bullet


func _on_area_entered(area: Area2D) -> void:
	var hit := not _spent and reflected and area.is_in_group(&"boss_hurtbox")
	var at := global_position
	super(area)
	if not hit:
		return
	var boss := area.owner
	if boss and boss.has_method(&"feed"):
		boss.feed()
	if kind == &"draw_coin" and _perfect and boss and boss.has_method(&"hat_off"):
		boss.hat_off(at)
