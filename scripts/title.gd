extends Control

@onready var _preview: Sprite2D = $Preview
var _starting := false


func _ready() -> void:
	Juice.reset()
	($Music as AudioStreamPlayer).play()
	Game.retry_count = 0
	_show(Game.stage)
	if not Game.logo_seen:
		Game.logo_seen = true
		$LogoAnim.play(&"squeeze")
		$LogoAnim.advance(0.0)


func _unhandled_input(event: InputEvent) -> void:
	if _starting:
		return
	var step := Juice.nav_step(event).x
	if step:
		_show(Game.stage + step, step)
	elif event.is_action_pressed(&"fart") or event.is_action_pressed(&"retry"):
		_starting = true
		Juice.sfx(&"Fanfare")
		Juice.kick(Vector2.UP, 2.0)
		$PickAnim.play(&"start")
		$WipeAnim.play(&"out")
	elif event.is_action_pressed(&"back"):
		get_tree().quit()


func _on_wipe_anim_animation_finished(_clip: StringName) -> void:
	get_tree().change_scene_to_file("res://scenes/game.tscn")


func sfx(slot: StringName) -> void:
	Juice.sfx(slot)


func _show(stage: int, step := 0) -> void:
	Game.stage = posmod(stage, Game.ROSTER.size())
	var boss: Dictionary = Game.ROSTER[Game.stage]
	$Pick.text = "%d/%d  %s" % [Game.stage + 1, Game.ROSTER.size(), boss.name]
	$PickAnim.stop()
	$PickAnim.play(&"pick" if step == 0 else (&"pick_right" if step > 0 else &"pick_left"))
	if step:
		Juice.sfx(&"Click")
	_preview.visible = ResourceLoader.exists(boss.sheet)
	if not _preview.visible:
		return
	_preview.texture = load(boss.sheet)
	_preview.frame = 0
	_preview.hframes = boss.frames
	$Anim.get_animation(&"loop").track_set_enabled(0, boss.frames >= 6)
	var frame_w: float = _preview.texture.get_width() / float(boss.frames)
	_preview.offset = Vector2(-roundf(frame_w / 2.0), -_preview.texture.get_height())
