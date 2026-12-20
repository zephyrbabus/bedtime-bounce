extends Area3D
## Nightcap Puff: a grumpy little storm cloud in a sleeping cap. Hovers back and forth
## along its patrol (turning at the ends, like the plateau edges), bobbing and
## squishing. Stomp it from above to burst it into harmless mist!

signal stomped(pos: Vector3)

const HOVER := 0.95

var point_a := Vector3.ZERO
var point_b := Vector3.ZERO
var speed := 1.5
var _t := 0.0
var _dir := 1.0
var _time := 0.0
var _dead := false
var _model: Node3D
var _body: Node3D
var _cap: Node3D
var _poof: CPUParticles3D
var _zzz: CPUParticles3D
var _player: Node3D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	position = point_a
	_time = randf() * TAU
	_build_model()
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.72
	sh.height = 1.0
	cs.shape = sh
	cs.position.y = HOVER
	add_child(cs)
	body_entered.connect(_on_body)


func _mat(c: Color, emit := 0.0, rough := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	return m


func _sphere(parent: Node3D, r: float, pos: Vector3, mat: Material, sc := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 20
	sm.rings = 10
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.scale = sc
	parent.add_child(mi)
	return mi


func _build_model() -> void:
	_model = Node3D.new()
	_model.position.y = HOVER
	add_child(_model)
	_body = Node3D.new()
	_model.add_child(_body)
	var puff := _mat(Color(0.3, 0.2, 0.46), 0.15)
	var puff_hi := _mat(Color(0.42, 0.3, 0.6), 0.15)
	_sphere(_body, 0.55, Vector3.ZERO, puff)
	_sphere(_body, 0.4, Vector3(-0.45, -0.08, 0.05), puff_hi)
	_sphere(_body, 0.42, Vector3(0.45, -0.06, -0.02), puff_hi)
	_sphere(_body, 0.36, Vector3(0.0, -0.18, -0.35), puff)
	_sphere(_body, 0.3, Vector3(0.2, 0.32, -0.2), puff_hi)
	# sleepy-grumpy eyes (white, heavy-lidded) facing +Z
	var white := _mat(Color(1.0, 0.98, 0.92), 0.6)
	var pupil := _mat(Color(0.08, 0.04, 0.12))
	var lid := _mat(Color(0.24, 0.15, 0.38))
	for sx in [-1.0, 1.0]:
		var e := _sphere(_body, 0.15, Vector3(0.2 * sx, 0.08, 0.47), white, Vector3(1.0, 0.8, 0.5))
		_sphere(e, 0.08, Vector3(0.0, -0.03, 0.1), pupil)
		var l := _sphere(e, 0.16, Vector3(0.0, 0.07, 0.02), lid, Vector3(1.05, 0.55, 1.1))
		l.rotation.z = -0.35 * sx
	# droopy nightcap with a pom-pom
	_cap = Node3D.new()
	_cap.position = Vector3(0.05, 0.45, -0.05)
	_cap.rotation = Vector3(-0.2, 0.0, -0.5)
	_body.add_child(_cap)
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = 0.3
	cm.height = 0.75
	cone.mesh = cm
	cone.material_override = _mat(Color(0.36, 0.55, 0.95), 0.1)
	cone.position.y = 0.32
	_cap.add_child(cone)
	var band := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.24
	tm.outer_radius = 0.34
	band.mesh = tm
	band.material_override = _mat(Color(0.96, 0.94, 1.0))
	_cap.add_child(band)
	_sphere(_cap, 0.1, Vector3(0.0, 0.72, 0.0), _mat(Color(1.0, 0.9, 0.55), 1.2))
	var light := OmniLight3D.new()
	light.light_color = Color(0.7, 0.5, 1.0)
	light.light_energy = 0.7
	light.omni_range = 2.6
	_model.add_child(light)

	_zzz = CPUParticles3D.new()
	var zm := SphereMesh.new()
	zm.radius = 0.05
	zm.height = 0.1
	var zmat := StandardMaterial3D.new()
	zmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	zmat.albedo_color = Color(0.85, 0.8, 1.0)
	zm.material = zmat
	_zzz.mesh = zm
	_zzz.amount = 6
	_zzz.lifetime = 1.6
	_zzz.direction = Vector3.UP
	_zzz.spread = 25.0
	_zzz.initial_velocity_min = 0.4
	_zzz.initial_velocity_max = 0.7
	_zzz.gravity = Vector3.ZERO
	_zzz.position = Vector3(0.0, 0.6, 0.0)
	_model.add_child(_zzz)

	_poof = CPUParticles3D.new()
	var pm := SphereMesh.new()
	pm.radius = 0.16
	pm.height = 0.32
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.albedo_color = Color(0.6, 0.48, 0.85)
	pm.material = pmat
	_poof.mesh = pm
	_poof.amount = 22
	_poof.lifetime = 0.7
	_poof.one_shot = true
	_poof.explosiveness = 1.0
	_poof.emitting = false
	_poof.direction = Vector3.UP
	_poof.spread = 180.0
	_poof.initial_velocity_min = 2.5
	_poof.initial_velocity_max = 5.0
	_poof.gravity = Vector3(0, -3, 0)
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	_poof.scale_amount_curve = curve
	_poof.position.y = HOVER
	add_child(_poof)


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_time += delta
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
	var length := point_a.distance_to(point_b)
	if length > 0.01:
		_t += _dir * speed * delta / length
		if _t >= 1.0 or _t <= 0.0:
			_t = clampf(_t, 0.0, 1.0)
			_dir = -_dir
		# ease in/out at the patrol ends so it "turns around" rather than snapping
		var e := (1.0 - cos(_t * PI)) * 0.5
		position = point_a.lerp(point_b, lerpf(_t, e, 0.5))
		var face := (point_b - point_a) * _dir
		_model.rotation.y = lerp_angle(_model.rotation.y, atan2(face.x, face.z), 1.0 - exp(-6.0 * delta))
	var near := _player != null and _player.global_position.distance_to(global_position) < 4.0
	_model.position.y = HOVER + sin(_time * 2.2) * 0.14
	var sq := 1.0 + sin(_time * 4.4) * 0.06
	_body.scale = Vector3(sq, 1.0 / sq, sq) * (1.12 if near else 1.0)
	_cap.rotation.z = -0.5 + sin(_time * 2.2 + 0.6) * 0.15
	_zzz.emitting = not near
	for b in get_overlapping_bodies():
		_on_body(b)


func _on_body(body) -> void:
	if _dead or not body.is_in_group("player"):
		return
	var above: bool = body.global_position.y > global_position.y + HOVER * 0.75 and body.velocity.y < 1.0
	if above:
		_dead = true
		set_deferred("monitoring", false)
		body.bounce(12.0)
		Sfx.play("stomp")
		Sfx.play("pop", 0.1, -8.0)
		stomped.emit(global_position + Vector3(0, 1.8, 0))
		_zzz.emitting = false
		_poof.restart()
		var tw := create_tween()
		tw.tween_property(_model, "scale", Vector3(1.7, 0.3, 1.7), 0.1)
		tw.tween_property(_model, "scale", Vector3.ZERO, 0.18)
		tw.tween_interval(0.6)
		tw.tween_callback(queue_free)
	elif not body.is_invulnerable():
		body.hurt(global_position)
