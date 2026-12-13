class_name Game
extends Node2D

const ROSTER := [
	{name = "BIG GARY", scene = "res://scenes/bosses/gary.tscn", arena = "res://scenes/arenas/gary.tscn",
		sheet = "res://assets/sprites/gary.png", frames = 12},
	{name = "THE CHOMPERS", scene = "res://scenes/bosses/chompers.tscn", arena = "res://scenes/arenas/chompers.tscn",
		sheet = "res://assets/sprites/chompers.png", frames = 8},
	{name = "THE BAD BANANA", scene = "res://scenes/bosses/bad_banana.tscn", arena = "res://scenes/arenas/bad_banana.tscn",
		sheet = "res://assets/sprites/bad_banana.png", frames = 3},
	{name = "LORD FLUSH", scene = "res://scenes/bosses/lord_flush.tscn", arena = "res://scenes/arenas/lord_flush.tscn",
		sheet = "res://assets/sprites/lord_flush.png", frames = 8},
	{name = "DUNG FU", scene = "res://scenes/bosses/dung_fu.tscn", arena = "res://scenes/arenas/dung_fu.tscn",
		sheet = "res://assets/sprites/dung_fu.png", frames = 8},
	{name = "CHEF GROSSO", scene = "res://scenes/bosses/chef_grosso.tscn", arena = "res://scenes/arenas/chef_grosso.tscn",
		sheet = "res://assets/sprites/chef_grosso.png", frames = 8},
	{name = "MAJOR BREAKOUT", scene = "res://scenes/bosses/major_breakout.tscn", arena = "res://scenes/arenas/major_breakout.tscn",
		sheet = "res://assets/sprites/major_breakout.png", frames = 8},
	{name = "OLD CHEWY", scene = "res://scenes/bosses/old_chewy.tscn", arena = "res://scenes/arenas/old_chewy.tscn",
		sheet = "res://assets/sprites/old_chewy.png", frames = 8},
	{name = "THE OLD SOCK", scene = "res://scenes/bosses/old_sock.tscn", arena = "res://scenes/arenas/old_sock.tscn",
		sheet = "res://assets/sprites/old_sock.png", frames = 8},
	{name = "GAME OVERLORD", scene = "res://scenes/bosses/game_overlord.tscn", arena = "res://scenes/arenas/game_overlord.tscn",
		sheet = "res://assets/sprites/game_overlord.png", frames = 8},
	{name = "THE ONE-ARMED BANDIT", scene = "res://scenes/bosses/one_armed_bandit.tscn", arena = "res://scenes/arenas/one_armed_bandit.tscn",
		sheet = "res://assets/sprites/one_armed_bandit.png", frames = 8},
]

static var stage := 0
static var retry_count := 0
static var logo_seen := false
static var beaten := {}
const RETRY_AFTER := 0.3
const DEBUG_KEYS := false
@export var cranked_bonus := 110.0

var streak := 0
var best_streak := 0
var _time := 0.0
var _over := false
var _won := false
var _leaving := false
var _dead_ms := 0
var _counters := 0
var _boss: Boss
var _cut: LoseCut
const CUT_ROOM := Rect2(24, 48, 272, 124)

@onready var _player: Player = $Player
@onready var _hud: CanvasLayer = $HUD


func _ready() -> void:
	Juice.reset()
	Bullet.mega = 11.0 if beaten.has(stage) else 1.0
	var arena := load(ROSTER[stage].arena) as PackedScene
	var boss_scene := load(ROSTER[stage].scene) as PackedScene
	if not arena or not boss_scene:
		_load_failed(ROSTER[stage].arena if not arena else ROSTER[stage].scene)
		return
	$ArenaSlot.add_child(arena.instantiate())
	_boss = boss_scene.instantiate() as Boss
	if not _boss:
		_load_failed(ROSTER[stage].scene)
		return
	$BossSlot.add_child(_boss)
	_boss.hp_changed.connect(_hud.set_boss_hp)
	_boss.phase_changed.connect(_hud.set_phase)
	_boss.died.connect(_on_boss_died)
	_hook(&"killed", _hud.boss_dead)
	_hook(&"countered", _on_boss_countered)
	_hud.set_boss(_boss.boss_name, _boss.taunt, _boss.phase_hp, retry_count > 0)
	_hud.set_hp(_player.hp, _player.max_hp)
	_hud.set_gut(_player.gut, _player.max_gut)
	_hud.set_boss_hp(_boss.hp, _boss.max_hp)
	_hud.wipe_in()
	($Music as AudioStreamPlayer).play()


static func debug_die(tree: SceneTree) -> void:
	var game := tree.current_scene as Game
	if game == null or tree.paused:
		return
	var player := game._player
	if player.dead or player.won:
		return
	player.hp = 1
	player.hit()


func _load_failed(path: String) -> void:
	push_error("GUST BUSTER: could not load %s (stage %d)" % [path, stage])
	_over = true
	_dead_ms = 0
	_player.won = true
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_hud.show_error(path.get_file())


func _process(delta: float) -> void:
	if not _over:
		_time += delta


func _on_player_gusted(reflected: int, perfect: bool) -> void:
	if _over:
		return
	if reflected == 0:
		_break_streak()
		return
	if not perfect:
		return
	streak += 1
	best_streak = maxi(best_streak, streak)
	_hud.set_chain(streak)
	_player.set_streak(streak)
	if streak >= 3:
		Juice.slowmo(0.3, lerpf(0.85, 0.55, minf(streak, 10) / 10.0))
	if streak % 11 == 0:
		_crank()


func _on_player_hurt() -> void:
	_break_streak()


func _break_streak() -> void:
	if streak > 0:
		streak = 0
		_hud.set_chain(0)
		_player.set_streak(0)


func _crank() -> void:
	Juice.slowmo(0.9, 0.25)
	Juice.flash(Color(0.996, 0.682, 0.204, 0.35), 0.15)
	Juice.shake(0.8)
	Juice.zoom(0.18)
	Juice.hitstop(0.18)
	Juice.sfx(&"Fanfare")
	_hud.banner("CRANKED TO 11!")
	_hud.confetti()
	_player.mega_gust()
	if is_instance_valid(_boss) and not _boss.dead:
		_boss.take_damage(cranked_bonus, _boss.get_node(^"%Body").global_position)


func _hook(sig: StringName, to: Callable) -> void:
	for s in _boss.get_signal_list():
		if s.name == sig:
			_boss.connect(sig, to.unbind(s.args.size()))


func _on_boss_countered() -> void:
	_counters += 1
	_hud.countered()


func _on_player_died() -> void:
	_over = true
	_dead_ms = Time.get_ticks_msec()
	$GameOverDelay.start()


func _on_game_over_delay_timeout() -> void:
	if _won:
		return
	var killer := _boss if is_instance_valid(_boss) else null
	var cut := load("res://scenes/lose/" + ROSTER[stage].scene.get_file()) as PackedScene
	if not cut:
		_show_game_over()
		return
	var boss_from := killer.ground_spot() if killer else Vector2.INF
	var gus_from := _player.global_position + (_player.get_node(^"Visual") as Node2D).position
	for n: CanvasItem in [$BossSlot, $Bullets, _player]:
		n.hide()
	$BossSlot.process_mode = Node.PROCESS_MODE_DISABLED
	Juice.reset()
	_cut = cut.instantiate() as LoseCut
	_cut.setup(boss_from, gus_from, CUT_ROOM)
	_cut.finished.connect(_show_game_over)
	add_child(_cut)


func _show_game_over() -> void:
	_hud.show_game_over(_boss.hp / _boss.max_hp, _boss.phase_hp)


func _on_boss_died() -> void:
	_over = true
	_won = true
	_player.win()
	beaten[stage] = true
	var next: String = ROSTER[(stage + 1) % ROSTER.size()].name
	_hud.show_victory(_boss.boss_name, _time, best_streak, next, _counters, _boss.victory_word,
		beaten.size() == ROSTER.size())


func _unhandled_input(event: InputEvent) -> void:
	if not _over and not _leaving and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		_hud.pause()
	elif _over and event.is_action_pressed(&"back"):
		_to_title()
	elif _over and not _leaving and event.is_action_pressed(&"retry") \
			and (_won or Time.get_ticks_msec() - _dead_ms >= RETRY_AFTER * 1000.0):
		_leave(_won)


func _leave(next: bool) -> void:
	_leaving = true
	if next:
		stage = (stage + 1) % ROSTER.size()
		retry_count = 0
	else:
		retry_count += 1
	Juice.reset()
	_hud.wipe_out()


func _to_title() -> void:
	Juice.reset()
	get_tree().change_scene_to_file("res://scenes/title.tscn")


func _on_pause_picked(what: StringName, by_toot: bool) -> void:
	match what:
		&"retry":
			_leave(false)
		&"title":
			_to_title()
		_:
			_player.wait_release = by_toot


func _on_hud_wiped_out() -> void:
	if _leaving:
		get_tree().reload_current_scene()
