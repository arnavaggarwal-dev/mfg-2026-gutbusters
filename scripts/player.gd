class_name Player
extends CharacterBody2D

signal hp_changed(hp: int, max_hp: int)
signal gut_changed(gut: int, max_gut: int)
signal gut_empty
signal gusted(reflected: int, perfect: bool)
signal tooted(dir: Vector2, charge: float, reflected: int, perfect: bool)
signal charge_changed(charge: float)
signal hopped(dir: Vector2, airtime: float)
signal landed
signal hop_landed(at: Vector2, from: Vector2, charge: float)
signal toot_released(from: Vector2, dir: Vector2, charge: float)
signal hurt
signal died
signal grazed(count: int, per: int)

static var WALK := Rect2(15, 21, 290, 142)
const GUST := preload("res://scenes/gust.tscn")
const GHOST := preload("res://scenes/ghost.tscn")
const SPARK := preload("res://scenes/spark.tscn")
const RING := preload("res://scenes/fx/ring.tscn")
const DUST_RING := preload("res://scenes/fx/dust_ring.tscn")
const SAD_PUFF := preload("res://scenes/fx/sad_puff.tscn")
const IMPACT := preload("res://scenes/fx/impact.tscn")
const CRANK_RING := preload("res://scenes/fx/crank_ring.tscn")
const LOCK_ON := preload("res://scenes/fx/lock_on.tscn")
const GAS_COLOR := Color("63c74d")
const HURT_COLOR := Color("e43b44")
const MAX_LOCK_FX := 12
const PERFECT_COLOR := Color("feae34")
const PARRY_COLOR := Color("63c74d")
const IFRAME_COLOR := Color("2ce8f5")
const WORD_BACK := 24.0
const WORD_LIFE := 0.45
const PERFECT_LIFE := 0.6
const BIG_LANDING := 0.6
const REACH := Vector2(30, 52)
const HALF_ANGLE := Vector2(40, 60)
const HOP_DIST := Vector2(8, 70)
const HOP_TIME := Vector2(0.10, 0.40)
const HOP_PEAK := Vector2(2, 14)
const CHARGE_TIME := 0.55
const POINT_BLANK := 8.0
const CATCH_FRAMES := 4
const IFRAME_CHARGE := 0.35
const LIMB_SLACK := 6.0
const STRAND_LAYER := 9
const AIR_CONTROL := 0.3
const ARROW_ORBIT := Vector2(14, 17)
const ARROW_CENTER := Vector2(0, -2)
const MOUSE_AIM_MS := 2000
const STICK_PUSH := 0.5
const RELEASE_BUFFER := 6
const ONE_SHOTS: Array[StringName] = [&"toot", &"land", &"land_big", &"hurt", &"crank", &"start", &"skid",
	&"takeoff", &"empty"]

@export var max_hp := 5
@export var max_gut := 6
@export var speed := 105.0
@export var charge_slow := 0.4
@export var accel_time := 0.06
@export var stop_time := 0.05
@export var perfect_radius := 14.0
@export var catch_cooldown := 0.15
@export var whiff_cooldown := 0.45
@export var mercy_radius := 48.0
@export var grazes_per_gut := 8

var hp := 5
var gut := 6
var facing := Vector2.UP
var aim := Vector2.UP
var charge := 0.0
var dead := false
var won := false
var _celebrating := false
var _grazes := 0
var _charging := false
var _held := 0.0
var _pressed := false
var _mouse_ms := -100000
var _stick_ms := -100000
var _buffer := 0
var _buffer_power := 0.0
var _last_want := Vector2.ZERO
var _catching := 0
var _toot_dir := Vector2.UP
var _toot_charge := 0.0
var _toot_from := Vector2.ZERO
var _toot_fx: Node2D
var _air := 0.0
var _air_t := 0.0
var _peak := 0.0
var _hop_vel := Vector2.ZERO
var _hop_blocked := false
var _iframes := false
var _hop_from := Vector2.ZERO
var _hop_charge := 0.0
var _toot_targets: Array[Node] = []
var _glow_t := 0.0
var _glow_pop := 0.0
var _rim := false
var _glowing := false
var _hit_from := Vector2.INF
var _away := Vector2.ZERO
var streak := 0
var pushed_frame := -1

@export var shove := 0.0:
	set(value):
		shove = value
		if is_node_ready():
			_sprite.offset = _sprite_offset + (_away * shove).round()

@onready var _visual: Node2D = $Visual
@onready var _sprite: Sprite2D = $Visual/Sprite
@onready var _sprite_offset: Vector2 = $Visual/Sprite.offset
@onready var _flash_mat: ShaderMaterial = $Visual/Sprite.material
@onready var _shadow: Sprite2D = $Shadow
@onready var _charge_gas: CPUParticles2D = $ChargeGas
@onready var _recoil_dust: CPUParticles2D = $RecoilDust
@onready var _feet: Vector2 = $Visual.position
@onready var _arrow: Sprite2D = $AimArrow
@onready var _anim: AnimationPlayer = $Anim
@onready var _fx: AnimationPlayer = $FxAnim
@onready var _dot: Sprite2D = $HitboxDot
@onready var _puff: CPUParticles2D = $Puff
@onready var _step_dust: CPUParticles2D = $StepDust
@onready var _charge_hot: CPUParticles2D = $ChargeGasHot
@onready var _knock: AnimationPlayer = $KnockAnim
@onready var _streak_anim: AnimationPlayer = $StreakAnim
@onready var _ghost_timer: Timer = $GhostTimer
@onready var _hurtbox: Area2D = $Hurtbox
@onready var _fart_cd: Timer = $FartCooldown
@onready var _grace: Timer = $ParryGrace
@onready var _invuln: Timer = $InvulnTimer


var wait_release := false


func _ready() -> void:
	hp = max_hp
	gut = max_gut


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"fart") and not event is InputEventJoypadMotion:
		_pressed = true
	if event is InputEventMouseMotion \
			or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		_mouse_ms = Time.get_ticks_msec()


func _physics_process(delta: float) -> void:
	if dead:
		return
	var input := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	if input != Vector2.ZERO:
		facing = input.normalized()
	_read_aim(input)
	if _catching > 0:
		_catching -= 1
		if _sweep() == 0 and _catching == 0:
			_settle(0, false)
	_charge_input(delta)
	if is_airborne():
		_fly(delta, input)
	else:
		_walk(delta, input)
	move_and_slide()
	if is_airborne():
		_block_hop()
	_animate()
	_update_arrow()
	_glow(delta)


func _read_aim(input: Vector2) -> void:
	var now := Time.get_ticks_msec()
	var stick := Input.get_vector(&"aim_left", &"aim_right", &"aim_up", &"aim_down", STICK_PUSH)
	if stick != Vector2.ZERO:
		aim = stick.normalized()
		_stick_ms = now
		return
	if now - _stick_ms < MOUSE_AIM_MS and _stick_ms >= _mouse_ms:
		return
	if now - _mouse_ms < MOUSE_AIM_MS:
		var to_mouse := get_global_mouse_position() - _hurtbox.global_position
		if to_mouse.length() > 4.0:
			aim = to_mouse.normalized()
			return
	aim = input.normalized() if input != Vector2.ZERO else facing


func _charge_input(delta: float) -> void:
	if _buffer > 0:
		_buffer -= 1
		if _ready_to_toot():
			_buffer = 0
			toot(aim, _buffer_power)
	var down := Input.is_action_pressed(&"fart")
	if wait_release:
		wait_release = down
		down = false
		_pressed = false
	if not _charging and (down or _pressed):
		if gut > 0:
			_charging = true
			_held = 0.0
			_charge_gas.emitting = true
			_charge_hot.emitting = false
			Juice.sfx(&"Charge")
		elif _pressed:
			_fart_empty()
	_pressed = false
	if not _charging:
		return
	if down:
		_held += delta
		_set_charge(minf(_held / CHARGE_TIME, 1.0))
		return
	_charging = false
	_charge_gas.emitting = false
	_charge_hot.emitting = false
	var power := charge
	_set_charge(0.0)
	Juice.bank(&"Charge").stop()
	if _ready_to_toot():
		toot(aim, power)
	else:
		_buffer = RELEASE_BUFFER
		_buffer_power = power


func _ready_to_toot() -> bool:
	return _fart_cd.is_stopped() and _catching == 0


func _set_charge(value: float) -> void:
	if value == charge:
		return
	if value >= 1.0:
		_charged()
	elif value >= IFRAME_CHARGE and charge < IFRAME_CHARGE:
		_rim = true
		_charge_hot.emitting = true
		Juice.sfx(&"Click")
	charge = value
	charge_changed.emit(value)


func _charged() -> void:
	Juice.sfx(&"Ding")
	_glow_pop = 1.0
	Juice.shake(0.06)
	var ring := Juice.spawn(RING, _hurtbox.global_position)
	if ring:
		ring.modulate = PERFECT_COLOR


func _glow(delta: float) -> void:
	_glow_pop = maxf(_glow_pop - delta * 6.0, 0.0)
	if _fx.is_playing() and _fx.current_animation_position < 0.15:
		return
	if _rim:
		_rim = false
		_flash_mat.set_shader_parameter(&"flash_color", IFRAME_COLOR)
		_flash_mat.set_shader_parameter(&"flash", 0.6)
		_glowing = true
	elif _charging or _glow_pop > 0.0:
		_glow_t += delta * lerpf(8.0, 26.0, charge)
		var pulse := snappedf(0.15 * (0.5 + 0.5 * sin(_glow_t)), 0.05) if _charging else 0.0
		_flash_mat.set_shader_parameter(&"flash_color",
			PERFECT_COLOR if charge >= 1.0 or _glow_pop > 0.0 else GAS_COLOR)
		_flash_mat.set_shader_parameter(&"flash", maxf(pulse, snappedf(_glow_pop * 0.8, 0.2)))
		_glowing = true
	elif _glowing:
		_glowing = false
		_flash_mat.set_shader_parameter(&"flash", 0.0)


func toot(dir: Vector2, power := 0.0) -> int:
	if gut <= 0:
		_fart_empty()
		return 0
	if _catching > 0:
		_settle(0, false)
	power = clampf(power, 0.0, 1.0)
	_toot_dir = dir.normalized() if dir != Vector2.ZERO else facing
	_toot_charge = power
	_toot_from = _hurtbox.global_position
	_toot_targets.clear()
	_set_gut(gut - (1 if power < 0.5 else 2))
	toot_released.emit(_toot_from, _toot_dir, power)
	_toot_fx = _spawn_gust(_toot_dir, power)
	_anim.stop()
	_anim.play(&"toot")
	Juice.sfx(&"Toot")
	Juice.kick(_toot_dir, 1.0 + 2.0 * power)
	if power > 0.3:
		Juice.shake(0.12 * power)
	if not is_airborne():
		_hop(-_toot_dir, power)
		_recoil_puff(power)
	_catching = CATCH_FRAMES
	return _sweep()


func _recoil_puff(power: float) -> void:
	if power < 0.2:
		return
	_recoil_dust.direction = _toot_dir
	_recoil_dust.initial_velocity_max = 30.0 + 50.0 * power
	_recoil_dust.restart()


func gust() -> void:
	var dir := facing
	var best := INF
	for b in _enemy_bullets():
		var d := _hurtbox.global_position.distance_squared_to(b.global_position)
		if d < best:
			best = d
			dir = _hurtbox.global_position.direction_to(b.global_position)
	toot(dir, 0.0)


func mega_gust() -> void:
	var marked := 0
	for b in _enemy_bullets():
		var boss := Boss.hurtbox_for(get_tree(), b.global_position)
		var to := boss.global_position if boss else b.global_position * 2.0 - _hurtbox.global_position
		var dir := b.global_position.direction_to(to)
		b.reflect(dir, true)
		if marked < MAX_LOCK_FX and _mark_lock(b, dir, boss):
			marked += 1
	var g: Node2D = GUST.instantiate()
	g.position = _hurtbox.global_position
	g.setup(Vector2.UP, 64.0, 180.0, 1.0)
	g.perfect()
	g.mega()
	_fx_layer().add_child(g)
	var rings := Juice.spawn(CRANK_RING, _hurtbox.global_position)
	if rings:
		rings.flash_bullets(_reflected_bullets(), _hurtbox.global_position)
	_anim.stop()
	_anim.play(&"crank")
	get_tree().call_group(&"strand", &"sling_all")
	_set_gut(max_gut)
	_invuln.start()


func push(motion: Vector2) -> void:
	pushed_frame = Engine.get_physics_frames()
	var bump := move_and_collide(motion, true)
	if bump:
		motion = motion.slide(bump.get_normal())
	move_and_collide(motion)


func is_airborne() -> bool:
	return _air > 0.0


func _sweep() -> int:
	var reach := _lerp(REACH, _toot_charge)
	var half := deg_to_rad(_lerp(HALF_ANGLE, _toot_charge))
	var me := _hurtbox.global_position
	var pushed := 0
	for a: Node2D in get_tree().get_nodes_in_group(&"toot_target"):
		var to := a.global_position - _toot_from
		if a in _toot_targets or to.length() > reach + LIMB_SLACK or absf(_toot_dir.angle_to(to)) > half:
			continue
		var t: Node = a if a.has_method(&"tooted") else a.owner
		if t and t.has_method(&"tooted"):
			_toot_targets.append(a)
			pushed += maxi(t.tooted(_toot_dir, _toot_charge), 0)
	var bullets: Array[Bullet] = []
	for b in _enemy_bullets():
		var to := b.global_position - _toot_from
		if b.global_position.distance_to(me) <= POINT_BLANK \
				or (to.length() <= reach and absf(_toot_dir.angle_to(to)) <= half):
			bullets.append(b)
	var limbs: Array[Node2D] = []
	for a: Node2D in get_tree().get_nodes_in_group(&"slappable"):
		var to := a.global_position - _toot_from
		if to.length() <= reach + LIMB_SLACK and absf(_toot_dir.angle_to(to)) <= half \
				and a.owner and a.owner.has_method(&"slap"):
			limbs.append(a)
	if bullets.is_empty() and limbs.is_empty() and pushed == 0:
		return 0
	var perfect := false
	for b in bullets:
		perfect = perfect or b.global_position.distance_to(me) <= perfect_radius * b.scale.x
	for a in limbs:
		perfect = perfect or a.global_position.distance_to(me) <= perfect_radius * 1.5
	var boss := Boss.hurtbox_for(get_tree(), _toot_from, _toot_dir)
	for b in bullets:
		b.reflect(_toot_dir, perfect, _toot_charge)
		_mark_lock(b, _toot_dir, boss)
	var hits := bullets.size() + pushed
	for a in limbs:
		if a.owner.slap(perfect):
			hits += 1
	if hits > 0:
		_settle(hits, perfect)
	return hits


func _settle(hits: int, perfect: bool) -> void:
	_catching = 0
	var word_at := _word_spot(_toot_from, _toot_dir, _toot_charge)
	if hits == 0:
		_fart_cd.start(whiff_cooldown)
		Juice.shake(0.05)
		Juice.spawn(SAD_PUFF, _toot_from + _toot_dir * 9.0)
	else:
		_fart_cd.start(catch_cooldown)
		_grace.start()
		_set_gut(gut + (2 if perfect else 1))
		var more := mini(hits - 1, 4)
		if perfect:
			if is_instance_valid(_toot_fx):
				_toot_fx.perfect()
			Juice.spawn(RING, _hurtbox.global_position)
			Juice.sfx(&"Ding")
			Juice.hitstop(0.08)
			Juice.shake(0.25)
			Juice.kick(_toot_dir, 2.0)
			Juice.popup("PERFECT X%d" % hits if hits >= 2 else "PERFECT!", word_at, PERFECT_COLOR, false, PERFECT_LIFE)
		else:
			Juice.sfx(&"Counter")
			Juice.hitstop(0.04 + 0.008 * more)
			Juice.shake(0.15 + 0.03 * more)
			if hits >= 3:
				var ring := Juice.spawn(RING, _hurtbox.global_position)
				if ring:
					ring.modulate = PARRY_COLOR
			Juice.popup("PARRY X%d" % hits if hits >= 2 else "PARRY!", word_at, PARRY_COLOR, false, WORD_LIFE)
	gusted.emit(hits, perfect)
	tooted.emit(_toot_dir, _toot_charge, hits, perfect)


func _hop(dir: Vector2, power: float) -> void:
	_air = _lerp(HOP_TIME, power)
	_air_t = 0.0
	_peak = _lerp(HOP_PEAK, power)
	_hop_vel = dir * _lerp(HOP_DIST, power) / _air
	_hop_blocked = false
	_iframes = power >= IFRAME_CHARGE
	_hop_from = global_position
	_hop_charge = power
	set_collision_mask_value(STRAND_LAYER, false)
	if _iframes:
		_ghost_timer.start()
		_on_ghost_timer_timeout()
	if _anim.current_animation != &"toot":
		_anim.play(&"takeoff")
	hopped.emit(dir, _air)


func _fly(delta: float, input: Vector2) -> void:
	_air_t += delta
	var u := minf(_air_t / _air, 1.0)
	velocity = _hop_vel * (1.5 - u) + input * speed * (1.0 if _hop_blocked else AIR_CONTROL)
	_visual.position.y = _feet.y - 4.0 * _peak * u * (1.0 - u)
	_shadow.scale = Vector2.ONE * (1.0 - 0.45 * (_feet.y - _visual.position.y) / HOP_PEAK.y)
	if u >= 1.0:
		_land()


func _block_hop() -> void:
	for i in get_slide_collision_count():
		var n := get_slide_collision(i).get_normal()
		var into := _hop_vel.dot(n)
		if into < 0.0:
			_hop_vel -= n * into
			_hop_blocked = true


func _land() -> void:
	var k := _peak / HOP_PEAK.y
	_air = 0.0
	_iframes = false
	_ghost_timer.stop()
	set_collision_mask_value(STRAND_LAYER, true)
	get_tree().call_group(&"strand", &"unstick", self)
	_visual.position = _feet
	_shadow.scale = Vector2.ONE
	if k > 0.3:
		_puff.direction = (global_position - _hop_from).normalized() if global_position != _hop_from else Vector2.UP
		_puff.restart()
		Juice.spawn(DUST_RING, global_position + Vector2(0, 7), &"trails_layer")
		Juice.sfx(&"Thud")
		if k > BIG_LANDING:
			Juice.kick(Vector2.DOWN, 1.0)
			Juice.shake(0.04)
		if _anim.current_animation != &"toot":
			_anim.play(&"land_big" if k > BIG_LANDING else &"land")
	hop_landed.emit(global_position, _hop_from, _hop_charge)
	landed.emit()
	_check_harm()


func _walk(delta: float, input: Vector2) -> void:
	var want := input * speed * (charge_slow if _charging else 1.0)
	var moving := want != Vector2.ZERO
	velocity = velocity.move_toward(want, speed / (accel_time if moving else stop_time) * delta)
	if moving and _last_want == Vector2.ZERO:
		_one_shot(&"start")
		_puff.restart()
	elif not moving and _last_want != Vector2.ZERO:
		_one_shot(&"skid")
	elif want.x * _last_want.x < 0.0:
		_one_shot(&"skid")
		_puff.restart()
	_last_want = want


func _one_shot(clip: StringName) -> void:
	if _charging or (_anim.is_playing() and _anim.current_animation in ONE_SHOTS):
		return
	_anim.play(clip)


func _step() -> void:
	_step_dust.position.x = 4.0 if _sprite.flip_h else -4.0
	_step_dust.restart()


func _animate() -> void:
	var look := facing
	if _charging:
		look = -aim
	elif is_airborne() or _anim.current_animation == &"toot":
		look = -_toot_dir
	if absf(look.x) > 0.1:
		_sprite.flip_h = look.x < 0.0
	if _anim.is_playing() and _anim.current_animation in ONE_SHOTS:
		return
	var want := &"win" if _celebrating else &"idle"
	if is_airborne():
		want = &"rise" if _air_t < _air * 0.5 else &"fall"
	elif _charging:
		want = &"charged" if charge >= 1.0 else &"charge"
	elif velocity.length() > 12.0:
		want = &"run"
	if _anim.current_animation != want:
		_anim.play(want)
		if want == &"charge":
			_anim.seek(minf(_held, CHARGE_TIME), true)


func _update_arrow() -> void:
	_arrow.position = ARROW_CENTER + aim * ARROW_ORBIT + Vector2(0, _visual.position.y - _feet.y)
	if _anim.current_animation != &"empty" and not won:
		_arrow.visible = true
	var state := (2 if charge >= 1.0 or streak >= 10 else 0) + (1 if _aim_on_boss() else 0)
	_arrow.frame = state * 16 + wrapi(roundi(aim.angle() / TAU * 16.0), 0, 16)
	if not _ready_to_toot() or gut <= 0:
		_arrow.modulate.a = 0.3
	else:
		_arrow.modulate.a = 1.0 if _charging else 0.6


func _aim_on_boss() -> bool:
	var boss := Boss.hurtbox_for(get_tree(), _hurtbox.global_position, aim)
	return boss != null and absf(aim.angle_to(boss.global_position - _hurtbox.global_position)) \
			<= deg_to_rad(Bullet.ASSIST_DEG)


func _spawn_gust(dir: Vector2, power: float) -> Node2D:
	var g: Node2D = GUST.instantiate()
	g.position = _hurtbox.global_position
	g.setup(dir, _lerp(REACH, power), _lerp(HALF_ANGLE, power), power)
	_fx_layer().add_child(g)
	return g


func _mark_lock(b: Bullet, dir: Vector2, boss: Node2D) -> bool:
	if not boss or absf(dir.angle_to(boss.global_position - b.global_position)) > deg_to_rad(Bullet.ASSIST_DEG):
		return false
	var fx := Juice.spawn(LOCK_ON, b.global_position)
	if fx:
		fx.target = b
	return true


func _reflected_bullets() -> Array[Bullet]:
	var out: Array[Bullet] = []
	var layer := get_tree().get_first_node_in_group(&"bullets_layer")
	if layer:
		for b in layer.get_children():
			if b is Bullet and b.reflected and not b.is_queued_for_deletion():
				out.append(b)
	return out


func _enemy_bullets() -> Array[Bullet]:
	var out: Array[Bullet] = []
	var layer := get_tree().get_first_node_in_group(&"bullets_layer")
	if layer:
		for b in layer.get_children():
			if b is Bullet and not b.reflected and b.reflectable and not b.is_queued_for_deletion():
				out.append(b)
	return out


func _fx_layer() -> Node:
	return get_tree().get_first_node_in_group(&"fx_layer")


func _lerp(span: Vector2, power: float) -> float:
	return lerpf(span.x, span.y, power)


func refund_gut(n := 1) -> void:
	_set_gut(gut + n)


func reward_stomp() -> void:
	refund_gut(1)
	if _fart_cd.time_left > catch_cooldown:
		_fart_cd.start(catch_cooldown)


func _set_gut(value: int) -> void:
	gut = clampi(value, 0, max_gut)
	gut_changed.emit(gut, max_gut)


func _fart_empty() -> void:
	gut_empty.emit()
	Juice.sfx(&"Sizzle")
	if not dead and not is_airborne():
		_anim.stop()
		_anim.play(&"empty")


func _dry_puff() -> void:
	$DryPuff.direction = -aim
	$DryPuff.restart()


func _word_spot(from: Vector2, dir: Vector2, power := 0.0, big := false) -> Vector2:
	var land := (from - dir * _lerp(HOP_DIST, power)).clamp(Vector2(8, 8), Vector2(312, 172))
	var half := 8.0 if big else 4.0
	var y := minf(from.y, land.y) - WORD_BACK - half
	if y < Juice.POPUP_TOP + (Juice.POPUP_BIG_REACH if big else Juice.POPUP_REACH):
		y = minf(maxf(from.y, land.y) + WORD_BACK + half + (Juice.POPUP_BIG_REACH if big else Juice.POPUP_REACH), 172.0)
	var x := clampf((from.x + land.x) * 0.5, Juice.POPUP_X.x, Juice.POPUP_X.y)
	return Vector2(x, y).round()


func set_streak(n: int) -> void:
	if n > streak:
		Juice.sfx(&"Click", 1.0 + 0.07 * (n - 1))
	streak = n
	var clip := &"" if n < 3 else (&"streak_low" if n <= 5 else (&"streak_mid" if n <= 8 else &"streak_hot"))
	$Visual/StreakAura.visible = clip != &""
	if clip == &"":
		_streak_anim.stop()
	elif _streak_anim.current_animation != clip:
		_streak_anim.play(clip)


func _on_ghost_timer_timeout() -> void:
	var g: Sprite2D = GHOST.instantiate()
	g.global_transform = _sprite.global_transform
	g.frame = _sprite.frame
	g.flip_h = _sprite.flip_h
	get_tree().get_first_node_in_group(&"trails_layer").add_child(g)


func _on_graze_area_entered(area: Area2D) -> void:
	if not area is Bullet or _is_safe() or _ignores(area):
		return
	var s := SPARK.instantiate()
	s.position = (area.global_position + _hurtbox.global_position) * 0.5
	_fx_layer().add_child.call_deferred(s)
	_grazes += 1
	grazed.emit(_grazes % grazes_per_gut, grazes_per_gut)
	if _grazes % grazes_per_gut == 0 and gut < max_gut:
		_set_gut(gut + 1)
		Juice.popup("GRAZE +GAS", global_position + Vector2(0, -WORD_BACK - 4.0), Color("2ce8f5"), false, WORD_LIFE)


func _is_safe() -> bool:
	return dead or won or not _invuln.is_stopped() or not _grace.is_stopped()


func _ignores(area: Area2D) -> bool:
	if area.name == &"BodyHit":
		return true
	if (area is Bullet and area.reflected) or area.has_meta(&"harmless"):
		return true
	if not is_airborne():
		return false
	return area.is_in_group(&"ground_hazard") or (area is Bullet and (area.ground or _iframes))


func _on_hurtbox_area_entered(area: Area2D) -> void:
	if _is_safe() or _ignores(area):
		return
	if area.has_method(&"pop"):
		area.pop()
	_hit_from = area.global_position
	hit()


func _check_harm() -> void:
	if _is_safe():
		return
	for a in _hurtbox.get_overlapping_areas():
		if not _ignores(a):
			_hit_from = a.global_position
			hit()
			return


func _on_invuln_timer_timeout() -> void:
	_check_harm()


func hit() -> void:
	_grazes = 0
	grazed.emit(0, grazes_per_gut)
	hp -= 1
	hp_changed.emit(hp, max_hp)
	hurt.emit()
	Juice.hitstop(0.14)
	Juice.shake(0.45)
	Juice.flash(Color(0.894, 0.231, 0.267, 0.35), 0.15)
	Juice.sfx(&"Hurt")
	_knockback()
	for b in get_tree().get_first_node_in_group(&"bullets_layer").get_children():
		if b is Bullet and not b.reflected and b.global_position.distance_to(global_position) < mercy_radius:
			b.pop()
	if hp <= 0:
		_die()
		return
	Juice.slowmo(0.35, 0.4, 0.2)
	_invuln.start()
	_anim.play(&"hurt")
	_fx.play(&"blink")


func _knockback() -> void:
	_away = Vector2.ZERO
	if _hit_from != Vector2.INF:
		_away = _hit_from.direction_to(_hurtbox.global_position)
		var spark := Juice.spawn(IMPACT, ((_hit_from + _hurtbox.global_position) * 0.5).round())
		if spark:
			spark.aim(_away, HURT_COLOR)
	_hit_from = Vector2.INF
	_knock.stop()
	_knock.play(&"shove")
	_knock.seek(0.0, true)


func _die() -> void:
	dead = true
	_charging = false
	_charge_gas.emitting = false
	_charge_hot.emitting = false
	_set_charge(0.0)
	Juice.bank(&"Charge").stop()
	_dot.hide()
	_arrow.hide()
	_ghost_timer.stop()
	_visual.position = _feet
	_shadow.scale = Vector2.ONE
	_fx.stop()
	set_streak(0)
	_anim.play(&"die")
	Juice.sfx(&"Lose")
	Juice.hitstop(0.2)
	for b in get_tree().get_first_node_in_group(&"bullets_layer").get_children():
		if b is Bullet and not b.reflected:
			b.pop()
	Juice.slowmo(1.0, 0.2)
	died.emit()


func _death_gas() -> void:
	$DeathGas.restart()


func _death_dust() -> void:
	Juice.spawn(DUST_RING, global_position + Vector2(0, 7), &"trails_layer")


func win() -> void:
	won = true
	_celebrating = true
	_arrow.hide()
	_dot.hide()
	set_streak(0)


func _on_gut_regen_timeout() -> void:
	if gut < max_gut and not dead:
		_set_gut(gut + 1)
