class_name Bola
extends Node2D

enum { AIR, GROUND, WHIP }
const SPARK := preload("res://scenes/bosses/chompers/chomp_spark.tscn")
const FLOOR := Rect2(20, 30, 280, 138)
const LIFT := 6.0
const BOB := 4.0
const REST_H := 2.0
const SPIN := 6.0
const BRAKE := 10.0
const SWING := 14.0
const CHOP := 4.0
const GROW_TIME := 0.2

var mode: int = AIR
var teeth: Array = []
var centre := Vector2.ZERO
var dir := Vector2.RIGHT
var speed := 78.0
var strand := 30.0
var tumble := 0.0
var tumble_rate := PI / 0.6
var tumble_dir := 1.0
var spin_dir := 1.0
var park_at := Vector2.INF
var max_life := 3.0
var grow := 1.0
var attack_id := -1

var _yaw := 0.0
var _life := 0.0
var _lead: Variant
var _swing := 0.0
var _over := false

@onready var _strand: Line2D = $Strand
@onready var _shadow: Line2D = $Shadow
@onready var _hit: CollisionShape2D = $Hit/Shape
@onready var _seg: SegmentShape2D = _hit.shape


func _ready() -> void:
	_yaw = dir.angle() + PI / 2.0
	for t in teeth:
		t.ground = mode == GROUND
		(t.get_node(^"Sprite") as AnimatedSprite2D).pause()
	if mode == GROUND:
		$Hit.add_to_group(&"ground_hazard")
	_physics_process(0.0)


func _physics_process(delta: float) -> void:
	if _over:
		return
	if mode == WHIP:
		_whip(delta)
		return
	for t in teeth:
		if not _alive(t):
			drop()
			return
	for t in teeth:
		if t.reflected:
			_start_whip(t)
			_whip(delta)
			return
	if mode == AIR:
		_air(delta)
	else:
		_ground(delta)
	_life += delta
	if not FLOOR.has_point(centre) or _life > max_life:
		drop()


func _air(delta: float) -> void:
	centre += dir * speed * delta
	tumble += tumble_rate * tumble_dir * delta
	var half := dir.orthogonal() * strand * 0.5 * absf(cos(tumble)) * _unfurl(delta)
	var bob := BOB * sin(tumble)
	_lay(centre + half, centre - half, LIFT + bob, LIFT - bob)
	var f := int(fposmod(tumble, PI) / (PI / 4.0)) % 4
	for t in teeth:
		(t.get_node(^"Sprite") as AnimatedSprite2D).frame = f


func _ground(delta: float) -> void:
	if park_at != Vector2.INF:
		var d := centre.distance_to(park_at)
		centre = centre.move_toward(park_at, minf(speed * delta * clampf(d / BRAKE, 0.25, 1.0), d))
	else:
		centre += dir * speed * delta
	_yaw += SPIN * spin_dir * delta
	var half := Vector2.from_angle(_yaw) * strand * 0.5 * _unfurl(delta)
	_lay(centre + half, centre - half, REST_H, REST_H)


func _unfurl(delta: float) -> float:
	grow = minf(grow + delta / GROW_TIME, 1.0)
	return 1.0 - (1.0 - grow) * (1.0 - grow)


func _lay(a: Vector2, b: Vector2, ha: float, hb: float) -> void:
	_place(teeth[0], a, ha)
	_place(teeth[1], b, hb)
	_strand.points = PackedVector2Array([a - Vector2(0, ha), b - Vector2(0, hb)])
	_shadow.points = PackedVector2Array([a, b])
	_seg.a = a
	_seg.b = b


func _place(t: Bullet, at: Vector2, h: float) -> void:
	t.global_position = at
	(t.get_node(^"Sprite") as Node2D).position.y = -roundf(h)


func _start_whip(lead: Bullet) -> void:
	mode = WHIP
	_lead = lead
	var partner: Variant = _other(lead)
	if _alive(partner):
		if not partner.reflected:
			partner.reflect(lead.velocity.normalized(), lead._perfect, lead._charge)
		partner.homing = 0.0
		_swing = lead.global_position.direction_to(partner.global_position).angle()
	_hit.set_deferred(&"disabled", true)
	_shadow.hide()
	for t in teeth:
		if _alive(t):
			(t.get_node(^"Sprite") as AnimatedSprite2D).play()
			(t.get_node(^"Sprite") as Node2D).position.y = 0.0
	Juice.sfx(&"Whoosh")


func _whip(delta: float) -> void:
	var partner: Variant = _other(_lead)
	var lead_ok := _alive(_lead)
	var partner_ok := _alive(partner)
	if not lead_ok and not partner_ok:
		_over = true
		queue_free()
		return
	if lead_ok and partner_ok and partner.homing == 0.0:
		_swing += SWING * delta
		partner.global_position = _lead.global_position + Vector2.from_angle(_swing) * strand
		partner.velocity = _lead.velocity
	elif partner_ok and partner.homing == 0.0:
		partner.homing = 900.0
	if lead_ok and partner_ok:
		_strand.points = PackedVector2Array([_lead.global_position, partner.global_position])
		chop(get_tree(), _lead.global_position, partner.global_position, teeth)
	else:
		_strand.hide()
		var t: Node2D = _lead if lead_ok else partner
		chop(get_tree(), t.global_position, t.global_position, teeth)


static func chop(tree: SceneTree, a: Vector2, b: Vector2, keep: Array) -> int:
	var layer := tree.get_first_node_in_group(&"bullets_layer")
	var fx := tree.get_first_node_in_group(&"fx_layer")
	var n := 0
	for c in layer.get_children():
		if not c is Bullet or c.reflected or c.is_queued_for_deletion() or keep.has(c):
			continue
		var at: Vector2 = c.global_position
		if Geometry2D.get_closest_point_to_segment(at, a, b).distance_to(at) > CHOP + 3.0 * c.scale.x:
			continue
		var s: Node2D = SPARK.instantiate()
		s.position = at
		fx.add_child(s)
		c.pop()
		n += 1
	if n > 0:
		var player := tree.get_first_node_in_group(&"player")
		if player and player.has_method(&"refund_gut"):
			player.refund_gut(n)
	return n


func drop() -> void:
	if _over:
		return
	_over = true
	remove_from_group(&"chompers_hazard")
	$Slack.position = centre
	for t in teeth:
		if _alive(t) and not t.reflected:
			t.pop()
	Juice.sfx(&"Thud")
	$Anim.play(&"drop")


func topple() -> void:
	drop()


func fizzle() -> void:
	if mode != WHIP:
		drop()


func is_whipping() -> bool:
	return mode == WHIP


func _other(t: Variant) -> Variant:
	return teeth[1] if t == teeth[0] else teeth[0]


static func _alive(t: Variant) -> bool:
	return is_instance_valid(t) and not t.is_queued_for_deletion()
