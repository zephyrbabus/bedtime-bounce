extends Area3D
## The Sleepy Moon — the level goal. Opens once all sheep are gathered.
const ResCache := preload("res://scripts/res_cache.gd")

signal entered_portal
signal locked_touch

var is_open := false
var _model: Node3D
var _ring: MeshInstance3D
var _light: OmniLight3D
var _fx: CPUParticles3D
var _t := 0.0
var _locked_cd := 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	_model = ResCache.instance("res://assets/models/moon.glb")
	add_child(_model)
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 1.8
	cs.shape = sh
	add_child(cs)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.9, 0.6)
	_light.light_energy = 1.0
	_light.omni_range = 9.0
	add_child(_light)

	_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 2.0
	tm.outer_radius = 2.3
	_ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color(0.8, 0.75, 1.0, 0.0)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.emission_enabled = true
	rm.emission = Color(0.7, 0.65, 1.0)
	rm.emission_energy_multiplier = 3.0
	_ring.material_override = rm
	_ring.rotation.x = PI / 2
	add_child(_ring)

	_fx = CPUParticles3D.new()
	var pm := SphereMesh.new()
	pm.radius = 0.07
	pm.height = 0.14
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.albedo_color = Color(1.0, 0.92, 0.6)
	pm.material = pmat
	_fx.mesh = pm
	_fx.amount = 40
	_fx.lifetime = 2.0
	_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_fx.emission_sphere_radius = 2.2
	_fx.gravity = Vector3(0, 0.5, 0)
	_fx.emitting = false
	add_child(_fx)
	body_entered.connect(_on_body)


func open() -> void:
	is_open = true
	_fx.emitting = true
	Sfx.play("portal")
	var mat := _ring.material_override as StandardMaterial3D
	var tw := create_tween().set_parallel(true)
	tw.tween_property(mat, "albedo_color:a", 0.9, 1.0)
	tw.tween_property(_light, "light_energy", 4.0, 1.0)
	tw.tween_property(_model, "scale", Vector3.ONE * 1.2, 1.0).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_t += delta
	_locked_cd -= delta
	_model.position.y = sin(_t * 1.1) * 0.25
	_model.rotation.z = sin(_t * 0.8) * 0.12
	if is_open:
		_ring.rotation.y += delta * 1.5
		_ring.scale = Vector3.ONE * (1.0 + sin(_t * 3.0) * 0.06)
	for b in get_overlapping_bodies():
		_on_body(b)


func _on_body(body) -> void:
	if not body.is_in_group("player"):
		return
	if is_open:
		is_open = false
		set_deferred("monitoring", false)
		entered_portal.emit()
	elif _locked_cd <= 0.0:
		_locked_cd = 2.5
		Sfx.play("locked")
		locked_touch.emit()
