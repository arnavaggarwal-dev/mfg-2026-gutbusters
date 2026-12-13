extends Line2D

@export var arm: NodePath
@export var elbow: NodePath
@export var hand: NodePath
@export var sag := 7.0

var dirty := true

@onready var _arm: Node2D = get_node(arm)
@onready var _elbow: Node2D = get_node(elbow)
@onready var _hand: Node2D = get_node(hand)
@onready var _rig: Node = get_parent()
@onready var _gum: Line2D = $Gum
@onready var _lit: Line2D = $Lit


func _ready() -> void:
	process_priority = 102


func _process(_delta: float) -> void:
	if dirty or not _rig.has_method(&"will_tick") or _rig.will_tick():
		dirty = false
		redraw()


func redraw() -> void:
	var p := get_parent() as Node2D
	var s := p.to_local(_arm.global_position)
	var e := p.to_local(_elbow.global_position)
	var h := p.to_local(_hand.global_position)
	var d := s.distance_to(h)
	var k := clampf((d - 26.0) / 40.0, 0.0, 1.0)
	var c := e.lerp((s + h) * 0.5 + Vector2(0, sag * k + 2.0), k)
	var n := clampi(int(d / 4.0), 3, 18)
	var pts := PackedVector2Array()
	for i in n + 1:
		var t := float(i) / n
		var q := s.lerp(c, t).lerp(c.lerp(h, t), t).round()
		if pts.is_empty() or pts[pts.size() - 1] != q:
			pts.append(q)
	points = pts
	_gum.points = pts
	_lit.points = pts
	var thin := clampf((d - 50.0) / 40.0, 0.0, 1.0)
	width = 5.0 if thin < 0.5 else 4.0
	_gum.width = 3.0 if thin < 0.5 else 2.0
	_lit.visible = thin < 0.5
