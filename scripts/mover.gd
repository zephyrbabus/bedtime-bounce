extends AnimatableBody3D
## Moving platform (clouds, floating rocks, lifts) that glides along an eased sine path.
## sync_to_physics lets CharacterBody3D riders inherit its motion.

var offset := Vector3(2, 0, 0)
var period := 4.0
var phase := 0.0
var _origin := Vector3.ZERO
var _t := 0.0


func _ready() -> void:
	_origin = position
	sync_to_physics = true
	_t = phase


func _physics_process(delta: float) -> void:
	_t += delta
	position = _origin + offset * sin(_t * TAU / period)
