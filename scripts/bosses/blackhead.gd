extends Bullet

const ARMOR := 60.0
const WHITE := Color("ead4aa")

var _from := Vector2.ZERO


func _ready() -> void:
	super()
	reflectable = false
	_from = position


func _physics_process(delta: float) -> void:
	super(delta)
	if not reflectable and not reflected and _base.distance_to(_from) >= ARMOR:
		reflectable = true
		fx_tint = WHITE
		_sprite.play(&"whitehead")
