extends Area3D
## The spiral Dream Door on the summit — Dream Island's goal. Same API as portal.gd
## (open(), entered_portal, locked_touch) so main.gd can drive either.

signal entered_portal
signal locked_touch

const DOOR_SHADER := preload("res://shaders/dream_door.gdshader")
const W := 1.9
const H := 3.1

var is_open := false
var _face_mat: ShaderMaterial
var _light: OmniLight3D
var _fx: CPUParticles3D
var _fireworks: Array[CPUParticles3D] = []
var _spin := 0.0
var _open_amt := 0.0
var _t := 0.0
var _locked_cd := 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.42, 0.24, 0.12)
	wood.roughness = 0.85
	# thick slab behind the face: box body + half-cylinder crown
	var hw := W * 0.5
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(W + 0.1, H - hw, 0.32)
	body.mesh = bm
	body.material_override = wood
	body.position = Vector3(0, (H - hw) * 0.5, -0.17)
	add_child(body)
	var crown := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = hw + 0.05
	cm.bottom_radius = hw + 0.05
	cm.height = 0.32
	cm.radial_segments = 32
	crown.mesh = cm
	crown.material_override = wood
	crown.rotation.x = PI / 2
	crown.position = Vector3(0, H - hw, -0.17)
	add_child(crown)
	# solid backing so Pip can't walk through the slab from behind
	var sb := StaticBody3D.new()
	var scs := CollisionShape3D.new()
	var sbs := BoxShape3D.new()
	sbs.size = Vector3(W, H, 0.3)
	scs.shape = sbs
	sb.position = Vector3(0, H * 0.5, -0.2)
	sb.add_child(scs)
	add_child(sb)
	# painted face
	var face := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(W, H)
	face.mesh = qm
	_face_mat = ShaderMaterial.new()
	_face_mat.shader = DOOR_SHADER
	_face_mat.set_shader_parameter("size", Vector2(W, H))
	face.material_override = _face_mat
	face.position = Vector3(0, H * 0.5, 0.005)
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(face)
	# little stone doorstep
	var step := MeshInstance3D.new()
	var stm := CylinderMesh.new()
	stm.top_radius = 1.3
	stm.bottom_radius = 1.4
	stm.height = 0.16
	step.mesh = stm
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.82, 0.74, 0.9)
	step.material_override = stone
	step.scale = Vector3(1.0, 1.0, 0.7)
	step.position = Vector3(0, 0.08, 0.5)
	add_child(step)

	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.7, 0.4)
	_light.light_energy = 1.0
	_light.omni_range = 7.0
	_light.position = Vector3(0, 1.8, 1.2)
	add_child(_light)

	_fx = _particles(Color(1.0, 0.8, 0.95), 40, 2.0)
	_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_fx.emission_box_extents = Vector3(W * 0.5, H * 0.45, 0.2)
	_fx.position = Vector3(0, H * 0.5, 0.3)
	_fx.gravity = Vector3(0, 0.8, 0)
	_fx.initial_velocity_max = 0.6
	_fx.one_shot = false
	_fx.explosiveness = 0.0
	for c in [Color(1.0, 0.85, 0.4), Color(1.0, 0.55, 0.8), Color(0.6, 0.85, 1.0), Color(0.8, 0.65, 1.0)]:
		var fw := _particles(c, 60, 1.4)
		fw.spread = 180.0
		fw.initial_velocity_min = 5.0
		fw.initial_velocity_max = 8.0
		fw.gravity = Vector3(0, -5, 0)
		_fireworks.append(fw)

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(W, H, 1.4)
	cs.shape = bs
	cs.position = Vector3(0, H * 0.5, 0.6)
	add_child(cs)
	body_entered.connect(_on_body)


func _particles(col: Color, amount: int, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var m := SphereMesh.new()
	m.radius = 0.07
	m.height = 0.14
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col * 1.6
	m.material = mat
	p.mesh = m
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 1.0
	p.emitting = false
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	add_child(p)
	return p


func open() -> void:
	is_open = true
	_fx.emitting = true
	Sfx.play("portal")
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "_open_amt", 1.0, 1.2)
	tw.tween_property(_light, "light_energy", 4.5, 1.2)
	_light.light_color = Color(1.0, 0.7, 0.9)


func _process(delta: float) -> void:
	_t += delta
	_locked_cd -= delta
	_spin += delta * (0.05 + 0.6 * _open_amt)
	_face_mat.set_shader_parameter("spin", _spin)
	_face_mat.set_shader_parameter("open_amt", _open_amt * (0.85 + 0.15 * sin(_t * 3.0)))
	if monitoring:
		for b in get_overlapping_bodies():
			_on_body(b)


## Victory fireworks over the door.
func celebrate() -> void:
	for i in _fireworks.size():
		var fw := _fireworks[i]
		fw.position = Vector3(randf_range(-2.5, 2.5), H + 1.5 + randf_range(0.0, 2.5), randf_range(0.5, 2.0))
		var tw := create_tween()
		tw.tween_interval(0.25 * i)
		tw.tween_callback(func():
			fw.restart()
			Sfx.play("pop", 0.2, -4.0))


func _on_body(body) -> void:
	if not body.is_in_group("player"):
		return
	if is_open:
		is_open = false
		set_deferred("monitoring", false)
		celebrate()
		entered_portal.emit()
	elif _locked_cd <= 0.0 and not is_open and _open_amt < 0.5:
		_locked_cd = 2.5
		Sfx.play("locked")
		locked_touch.emit()
