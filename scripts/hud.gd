extends CanvasLayer

signal wiped_out

@export var pip_empty: Texture2D
@export var pip_lit: Texture2D
@export var pip_gold: Texture2D
@export var pip_white: Texture2D

const STREAK := 11
const YELLOW := Color("fee761")
const ORANGE := Color("f77622")
const GOLD := Color("feae34")
const BAR_PX := 118.0
const BAR := Vector2(101, 10)
const TRAIL_HANG := 0.35
const TRAIL_DRAIN := 0.3
const BANNER_Y := Vector2(24, 150)
const BANNER_STEP := 2.0
const BANNER_GUS := 12.0
const BANNER_BOSS_PAD := 12.0
const BANNER_EXIT := 1.3
const STRIP_PX := 120.0
const MARKER_STEP := 4.0
const MARKER_TIME := 0.4
const COUNT_STEP := 0.04

var _last_hp := -1
var _last_gut := -1
var _anims: Array[AnimationPlayer] = []
var _banners: Array = []
var _ko := false
var _bar_max := 1.0
var _bar_px := BAR_PX
var _trail_px := BAR_PX
var _trail_from := BAR_PX
var _trail_age := 99.0
var _filling := false
var _fill_px := -1.0
var _fill_rate := 100.0
var _tick_flash := [0.0, 0.0]
var _chain := 0
var _blink_t := 0.0
var _fresh := 0
var _graze := 0
var _graze_per := 8
var _over_left := 1.0
var _over_t := -1.0
var _counts := {}
var _stats := {}
var _charge_shown := -1

@onready var _hearts: Array[Node] = $TopLeft/Hearts.get_children()
@onready var _guts: Array[Node] = $TopLeft/Gut.get_children()
@onready var _boss_bar: ProgressBar = $BossBar
@onready var _trail_bar: ProgressBar = $BossTrail
@onready var _trail_style: StyleBoxFlat = $BossTrail.get_theme_stylebox(&"fill")
@onready var _ticks: Array[Node] = $BossBar/Ticks.get_children()
@onready var _pips: Array[Node] = $TopLeft/ChainPips.get_children()
@onready var _flash_rect: ColorRect = $FlashRect


func _ready() -> void:
	Juice.flash_requested.connect(flash)
	Juice.impact_requested.connect(impact)
	for a in find_children("*", "AnimationPlayer", true, false):
		_anims.append(a)


func _process(_delta: float) -> void:
	var dt: float = Juice.real_delta
	for a in _anims:
		if a.is_playing():
			a.advance(dt)
	_bar_process(dt)
	if _fresh > 0:
		_fresh -= 1
		if _fresh == 0 and _chain > 0:
			_pips[mini(_chain, _pips.size()) - 1].texture = pip_gold if _chain >= STREAK else pip_lit
	if _chain >= 8 and _chain < STREAK:
		_blink_t += dt
		var on := fmod(_blink_t, 0.2) < 0.1
		for i in mini(_chain, _pips.size()):
			_pips[i].texture = pip_white if on else pip_lit
	if _over_t >= 0.0:
		_over_t += dt
		_place_marker()
	for k: String in _counts.keys():
		_counts[k] += dt
		var n := mini(int(_counts[k] / COUNT_STEP), int(_stats[k][1]))
		(_stats[k][0] as Label).text = _stats[k][2] % n
		if n >= int(_stats[k][1]):
			_counts.erase(k)


func _play(anim: AnimationPlayer, clip: StringName) -> void:
	anim.stop()
	anim.play(clip)
	anim.advance(0.0)


func set_boss(boss_name: String, taunt: String, phase_hp: PackedFloat32Array, quick := false) -> void:
	$BossName.text = boss_name
	for i in _ticks.size():
		_ticks[i].visible = i < phase_hp.size()
		if _ticks[i].visible:
			_ticks[i].position.x = roundf(BAR_PX * phase_hp[i])
	$IntroCard/Name.text = boss_name
	$IntroCard/Taunt.text = taunt
	_fill_px = 0.0
	_play($IntroAnim, &"intro_quick" if quick else &"intro")


func intro_beat(shake: float) -> void:
	Juice.shake(shake)
	land_beat()


func land_beat() -> void:
	if $IntroCard.visible:
		_play($NameAnim, &"slam")


func fill_bar(time := 1.2) -> void:
	_filling = true
	_fill_px = 0.0
	_fill_rate = _bar_px / maxf(time, 0.05)


func pffft() -> void:
	Juice.sfx(&"Fanfare")
	Juice.shake(0.6)
	flash(Color(0.388, 0.78, 0.302, 0.2), 0.3)


func wipe_in() -> void:
	_play($WipeAnim, &"in")


func wipe_out() -> void:
	_play($WipeAnim, &"out")


func _on_wipe_anim_animation_finished(clip: StringName) -> void:
	if clip == &"out":
		wiped_out.emit()


func set_phase(phase: int) -> void:
	_play($PhaseAnim, &"pulse")
	var tick := StringName("tick_%d" % (phase - 1))
	if $TickAnim.has_animation(tick):
		_play($TickAnim, tick)


func boss_hit(big: bool) -> void:
	if big and not _ko:
		_play($BarAnim, &"hit_big")


func countered() -> void:
	_play($TickAnim, &"counter")


func boss_dead() -> void:
	if not _ko and _boss_bar.visible:
		_ko = true
		_play($BarAnim, &"ko")


func _ko_drain() -> void:
	_bar_px = 0.0
	_trail_from = _trail_px
	_trail_age = TRAIL_HANG


func set_boss_hp(hp: float, max_hp: float) -> void:
	_bar_max = max_hp
	_boss_bar.max_value = max_hp
	_trail_bar.max_value = max_hp
	var px := roundf(clampf(hp / max_hp, 0.0, 1.0) * BAR_PX)
	if px < _bar_px and _fill_px < 0.0 and not _ko:
		_play($BarAnim, &"hit")
	if px < _bar_px:
		_trail_from = _trail_px
		_trail_age = 0.0
	_bar_px = px


func _bar_process(dt: float) -> void:
	var shown := _bar_px
	if _fill_px >= 0.0:
		if _filling:
			var before := _fill_px
			_fill_px = minf(_fill_px + _fill_rate * dt, _bar_px)
			for i in _ticks.size():
				if _ticks[i].visible and before < _ticks[i].position.x and _fill_px >= _ticks[i].position.x:
					_tick_flash[i] = 0.1
		shown = floorf(maxf(_fill_px, 0.0))
		_trail_px = shown
		if _filling and _fill_px >= _bar_px:
			_fill_px = -1.0
			_filling = false
			shown = _bar_px
			_trail_px = _bar_px
	else:
		_trail_age += dt
		if _trail_age < TRAIL_HANG:
			_trail_px = _trail_from
		elif _trail_age < TRAIL_HANG + TRAIL_DRAIN:
			var u := (_trail_age - TRAIL_HANG) / TRAIL_DRAIN
			_trail_px = roundf(lerpf(_trail_from, _bar_px, u * u))
		else:
			_trail_px = _bar_px
		_trail_style.bg_color = Color.WHITE if _trail_age < 0.1 else (YELLOW if _trail_age < 0.25 else ORANGE)
	_boss_bar.value = shown * _bar_max / BAR_PX
	_trail_bar.value = maxf(_trail_px, shown) * _bar_max / BAR_PX
	for i in _ticks.size():
		if _tick_flash[i] > 0.0:
			_tick_flash[i] -= dt
			_ticks[i].color = Color.WHITE if _tick_flash[i] > 0.0 else YELLOW


func banner(text: String, avoid: Array = []) -> void:
	if $BannerAnim.is_playing() or not _banners.is_empty():
		_banners.append([text, avoid])
	else:
		_show_banner(text, avoid)


func _show_banner(text: String, avoid: Array) -> void:
	if avoid.is_empty():
		avoid = _banner_avoid()
	var best := BANNER_Y.x
	var far := -INF
	for y in range(int(BANNER_Y.x), int(BANNER_Y.y) + 1, int(BANNER_STEP)):
		var near := INF
		for a: Variant in avoid:
			var p := Vector3(a.x, a.y, BANNER_GUS) if a is Vector2 else a as Vector3
			near = minf(near, maxf(p.y - p.z - (y + 20.0), y - (p.y + p.z)))
		if near > far:
			far = near
			best = y
	$BannerSlot.position.y = best
	$BannerSlot/Band/Banner.text = text
	_play($BannerAnim, &"banner")
	$BannerHold.start()


func _banner_avoid() -> Array:
	var out := []
	var gus := get_tree().get_first_node_in_group(&"player") as Node2D
	if gus:
		var g := _to_hud(gus.global_position)
		out.append(Vector3(g.x, g.y, BANNER_GUS))
	var hurt := get_tree().get_first_node_in_group(&"boss_hurtbox") as Node2D
	if hurt:
		var half := 20.0
		var shape := hurt.get_node_or_null(^"Shape") as CollisionShape2D
		if shape and shape.shape:
			half = shape.shape.get_rect().size.y * 0.5
		var c := _to_hud(shape.global_position if shape else hurt.global_position)
		out.append(Vector3(c.x, c.y, half + BANNER_BOSS_PAD))
	return out


func _on_banner_hold_timeout() -> void:
	if not _banners.is_empty() and $BannerAnim.current_animation_position < BANNER_EXIT:
		$BannerAnim.seek(BANNER_EXIT, true)


func _on_banner_anim_animation_finished(_clip: StringName) -> void:
	if not _banners.is_empty():
		var b: Array = _banners.pop_front()
		_show_banner(b[0], b[1])


func confetti() -> void:
	$Confetti.restart()


func set_hp(hp: int, _max_hp: int) -> void:
	for i in _hearts.size():
		var a: AnimationPlayer = _hearts[i].get_node(^"Anim")
		if not a.is_playing():
			_hearts[i].frame = 0 if i < hp else 5
	if _last_hp >= 0 and hp < _last_hp:
		_play($VignetteAnim, &"pulse")
		for i in range(maxi(hp, 0), mini(_last_hp, _hearts.size())):
			_play(_hearts[i].get_node(^"Anim"), &"break")
	_last_hp = hp


func set_gut(gut: int, _max_gut: int) -> void:
	for i in _guts.size():
		var a: AnimationPlayer = _guts[i].get_node(^"Anim")
		a.stop()
		_guts[i].offset = Vector2.ZERO
		_guts[i].frame = 0 if i < gut else 1
		if _last_gut >= 0 and i >= _last_gut and i < gut:
			_play(a, &"gain")
		elif _last_gut >= 0 and i >= gut and i < _last_gut:
			_play(a, &"spend")
	_last_gut = gut
	_charge_shown = -1
	_show_graze()


func set_charge_preview(charge: float) -> void:
	var n := 0 if charge <= 0.0 else (1 if charge < 0.5 else 2)
	if n == _charge_shown or _last_gut < 0:
		return
	_charge_shown = n
	for i in _guts.size():
		var a: AnimationPlayer = _guts[i].get_node(^"Anim")
		var spend := i < _last_gut and i >= _last_gut - n
		if spend:
			if a.current_animation != &"preview":
				_play(a, &"preview")
		elif a.current_animation == &"preview":
			a.stop()
			_guts[i].frame = 0 if i < _last_gut else 1


func set_graze(count: int, per: int) -> void:
	_graze = count
	_graze_per = maxi(per, 1)
	if _show_graze() and count > 0:
		_play(_guts[_last_gut].get_node(^"Anim"), &"graze")


func _show_graze() -> bool:
	if _last_gut < 0 or _last_gut >= _guts.size():
		return false
	var pip: Sprite2D = _guts[_last_gut]
	var a: AnimationPlayer = pip.get_node(^"Anim")
	if a.is_playing() and a.current_animation != &"graze":
		return false
	pip.frame = 5 + clampi(int(_graze * 8.0 / _graze_per), 0, 7) if _graze > 0 else 1
	return true


func shake_gut() -> void:
	_play($GutAnim, &"empty")


func set_chain(chain: int) -> void:
	_chain = chain
	$TopLeft/Chain.visible = chain > 0
	$TopLeft/ChainPips.visible = chain > 0
	if chain <= 0:
		return
	var text := "PERFECT %d/%d" % [chain, STREAK] if chain < STREAK else "CRANKED X%d" % chain
	for l: Label in $TopLeft/Chain.get_children():
		l.text = text
	($TopLeft/Chain/Label as Label).add_theme_color_override(&"font_color",
		GOLD if chain >= STREAK else Color.WHITE.lerp(ORANGE, chain / float(STREAK)))
	for i in _pips.size():
		var lit := i < chain
		_pips[i].texture = pip_gold if chain >= STREAK else (pip_lit if lit else pip_empty)
	_pips[mini(chain, _pips.size()) - 1].texture = pip_white
	_fresh = 2
	_play($ChainAnim, &"punch")


func flash(color: Color, duration: float) -> void:
	_flash_rect.color = color
	var t := create_tween().set_ignore_time_scale(true)
	t.tween_interval(duration * 0.5)
	t.tween_property(_flash_rect, ^"color:a", color.a * 0.5, 0.0)
	t.tween_interval(duration * 0.5)
	t.tween_property(_flash_rect, ^"color:a", 0.0, 0.0)


func impact(duration: float, invert: bool) -> void:
	($Invert if invert else $ImpactFrame).show()
	$ImpactTimer.start(maxf(duration, 0.001))


func _on_impact_timer_timeout() -> void:
	$Invert.hide()
	$ImpactFrame.hide()


func show_game_over(left := 1.0, phase_hp := PackedFloat32Array()) -> void:
	_over_left = clampf(left, 0.0, 1.0)
	$GameOver/Slide/Left.text = "%d%% LEFT" % roundi(_over_left * 100.0)
	var ticks := [$GameOver/Slide/Tick1, $GameOver/Slide/Tick2]
	for i in ticks.size():
		ticks[i].visible = i < phase_hp.size()
		if ticks[i].visible:
			ticks[i].position.x = 100.0 + roundf((1.0 - phase_hp[i]) * STRIP_PX)
	_over_t = -1.0
	_place_marker()
	_play($GameOverAnim, &"show")
	$GameOverAnim.queue(&"blink")
	Juice.sfx(&"Lose")


func _over_slam() -> void:
	_over_t = 0.0


func _place_marker() -> void:
	var goal := (1.0 - _over_left) * STRIP_PX
	var px := 0.0 if _over_t < 0.0 else minf(floorf(goal * minf(_over_t / MARKER_TIME, 1.0) / MARKER_STEP) * MARKER_STEP, goal)
	if _over_t >= MARKER_TIME:
		px = roundf(goal)
	$GameOver/Slide/Marker.position.x = 97.0 + px
	$GameOver/Slide/Fill.size.x = px


func pause() -> void:
	$Pause.open()


func show_error(detail: String) -> void:
	$ErrorCard/Detail.text = detail
	$ErrorCard.show()


func show_victory(boss_name: String, time: float, best_streak: int, next_boss: String, counters := 0,
		word := "DEFLATED!", cleared := false) -> void:
	$Victory/Slide/Name.text = "ALL %d DEFLATED!" % Game.ROSTER.size() if cleared else boss_name
	$Victory/Slide/Name.add_theme_color_override(&"font_color", YELLOW if cleared else Color.WHITE)
	$Victory/Slide/Title.text = word
	$Victory/Slide/Time.text = "TIME %d:%02d" % [int(time / 60.0), int(time) % 60]
	_stats = {
		"streak": [$Victory/Slide/Streak, best_streak, "BEST STREAK %d"],
		"counters": [$Victory/Slide/Counters, counters, "COUNTERS %d"],
	}
	$Victory/Slide/Streak.text = "BEST STREAK 0"
	$Victory/Slide/Counters.text = "COUNTERS 0"
	$Victory/Slide/Sub/T0.text = "NEXT: %s" % next_boss
	boss_dead()
	$Victory.show()
	_play($VictoryAnim, &"show")


func _victory_slam() -> void:
	confetti()
	Juice.sfx(&"Fanfare")


func _count(stat: String) -> void:
	_counts[stat] = 0.0


func _to_hud(p: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform() * p
