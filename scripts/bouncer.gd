extends Area3D
## Bouncy surface: launches the player upward when they land on it.

signal bounced(pos: Vector3)

var power := 16.0
var visual: Node3D
## Colour of the little puff burst on each bounce.
var puff_color := Color(1.0, 0.85, 0.95)
var _cool := 0.0
var _base_scale := Vector3.ONE
var _puff: CPUParticles3D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	if visual:
		_base_scale = visual.scale
	_puff = CPUParticles3D.new()
	var m := SphereMesh.new()
	m.radius = 0.12
	m.height = 0.24
	m.radial_segments = 8
	m.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = puff_color
	m.material = mat
	_puff.mesh = m
	_puff.amount = 18
	_puff.lifetime = 0.6
	_puff.one_shot = true
	_puff.explosiveness = 1.0
	_puff.emitting = false
	_puff.local_coords = false
	_puff.direction = Vector3.UP
	_puff.spread = 75.0
	_puff.initial_velocity_min = 3.0
	_puff.initial_velocity_max = 6.0
	_puff.gravity = Vector3(0, -6, 0)
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	_puff.scale_amount_curve = curve
	_puff.scale_amount_min = 0.8
	_puff.scale_amount_max = 1.8
	add_child(_puff)


func _physics_process(delta: float) -> void:
	_cool = maxf(_cool - delta, 0.0)
	if _cool > 0.0:
		return
	for body in get_overlapping_bodies():
		var b = body
		if b.is_in_group("player") and b.velocity.y <= 0.5:
			b.bounce(power)
			_cool = 0.25
			Sfx.play("bounce", 0.07)
			bounced.emit(b.global_position)
			_puff.global_position = b.global_position
			_puff.restart()
			if visual:
				var tw := create_tween()
				visual.scale = _base_scale * Vector3(1.18, 0.55, 1.18)
				tw.tween_property(visual, "scale", _base_scale, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
