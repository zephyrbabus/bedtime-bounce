extends Area3D
## Dream lantern checkpoint: a little wooden post with a sleepy star lantern.
## Touching it lights it up and makes it Pip's respawn point.

signal activated(pos: Vector3)

var lit := false
var _glow: MeshInstance3D
var _glow_mat: StandardMaterial3D
var _light: OmniLight3D
var _burst: CPUParticles3D
var _t := 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	_t = randf() * TAU
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.55, 0.34, 0.2)
	wood.roughness = 0.9
	var post := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.08
	cm.bottom_radius = 0.11
	cm.height = 1.5
	post.mesh = cm
	post.material_override = wood
	post.position.y = 0.75
	add_child(post)
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.8, 0.4)
	gold.metallic = 0.6
	gold.roughness = 0.3
	var hook := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.16
	tm.outer_radius = 0.22
	hook.mesh = tm
	hook.material_override = gold
	hook.position.y = 1.56
	hook.rotation.x = PI / 2
	add_child(hook)
	_glow = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.24
	sm.height = 0.48
	_glow.mesh = sm
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.albedo_color = Color(0.55, 0.5, 0.85)
	_glow_mat.emission_enabled = true
	_glow_mat.emission = Color(0.55, 0.5, 0.9)
	_glow_mat.emission_energy_multiplier = 0.5
	_glow.material_override = _glow_mat
	_glow.position.y = 1.85
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_glow)
	_light = OmniLight3D.new()
	_light.light_color = Color(0.6, 0.55, 1.0)
	_light.light_energy = 0.4
	_light.omni_range = 3.0
	_light.position.y = 1.9
	add_child(_light)

	_burst = CPUParticles3D.new()
	var pm := SphereMesh.new()
	pm.radius = 0.06
	pm.height = 0.12
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.albedo_color = Color(1.0, 0.9, 0.55)
	pm.material = pmat
	_burst.mesh = pm
	_burst.amount = 26
	_burst.lifetime = 0.9
	_burst.one_shot = true
	_burst.explosiveness = 1.0
	_burst.emitting = false
	_burst.spread = 180.0
	_burst.initial_velocity_min = 2.0
	_burst.initial_velocity_max = 4.0
	_burst.gravity = Vector3(0, -2, 0)
	_burst.position.y = 1.85
	add_child(_burst)

	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = 1.3
	cy.height = 2.4
	cs.shape = cy
	cs.position.y = 1.2
	add_child(cs)
	body_entered.connect(_on_body)


func _process(delta: float) -> void:
	_t += delta
	_glow.position.y = 1.85 + sin(_t * 2.0) * 0.05
	if lit:
		_light.light_energy = 1.6 + sin(_t * 3.0) * 0.25


func _on_body(body) -> void:
	if lit or not body.is_in_group("player"):
		return
	lit = true
	body.set_checkpoint(global_position + Vector3(0, 0.25, 0))
	Sfx.play("checkpoint", 0.02, -4.0)
	_burst.restart()
	_glow_mat.albedo_color = Color(1.0, 0.88, 0.5)
	_glow_mat.emission = Color(1.0, 0.8, 0.4)
	_light.light_color = Color(1.0, 0.82, 0.5)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_glow_mat, "emission_energy_multiplier", 3.0, 0.4)
	_glow.scale = Vector3.ONE * 1.8
	tw.tween_property(_glow, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	activated.emit(global_position + Vector3(0, 2.4, 0))
