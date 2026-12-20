extends Area3D
## Dream star / sleepy sheep pickup.
const ResCache := preload("res://scripts/res_cache.gd")

signal collected(kind: String)

var kind := "star"
var _model: Node3D
var _t := 0.0
var _taken := false
var _halo: Sprite3D

## Star glow tuning (halved from the original 0.6 light / 3.0 emission look).
@export var star_light_energy := 0.3
@export var halo_color := Color(1.0, 0.78, 0.35)
@export var halo_alpha := 0.32
@export var halo_size := 1.5

static var _halo_tex: Texture2D


func _make_halo() -> Sprite3D:
	if _halo_tex == null:
		var g := Gradient.new()
		# dim centre so the 3D star's facets stay readable; soft ring around it
		g.offsets = PackedFloat32Array([0.0, 0.3, 0.5, 0.75, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0.12), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0.6), Color(1, 1, 1, 0.18), Color(1, 1, 1, 0)])
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 128
		gt.height = 128
		_halo_tex = gt
	var s := Sprite3D.new()
	s.texture = _halo_tex
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.shaded = false
	s.double_sided = true
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	s.modulate = Color(halo_color.r, halo_color.g, halo_color.b, halo_alpha)
	s.pixel_size = halo_size / 128.0
	s.render_priority = -1
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# sit slightly behind the star so the 3D mesh stays crisp on top
	s.sorting_offset = -0.5
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = _halo_tex
	mat.vertex_color_use_as_albedo = true
	mat.no_depth_test = false
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	s.material_override = mat
	return s


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	_t = randf() * TAU
	var path := "res://assets/models/star.glb" if kind == "star" else "res://assets/models/sheep.glb"
	_model = ResCache.instance(path)
	add_child(_model)
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.6 if kind == "star" else 0.9
	cs.shape = sh
	cs.position.y = 0.5
	add_child(cs)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.85, 0.4) if kind == "star" else Color(0.75, 0.8, 1.0)
	light.light_energy = star_light_energy if kind == "star" else 1.4
	light.omni_range = 2.2 if kind == "star" else 4.0
	light.position.y = 0.5
	add_child(light)
	if kind == "star":
		_model.position.y = 0.5
		_model.scale = Vector3.ONE * 1.1
		_halo = _make_halo()
		_model.add_child(_halo)
	else:
		_model.scale = Vector3.ONE * 1.5
	body_entered.connect(_on_body)


func _process(delta: float) -> void:
	_t += delta
	if _taken:
		return
	if kind == "star":
		_model.rotation.y += delta * 2.5
		_model.position.y = 0.5 + sin(_t * 2.5) * 0.15
	else:
		_model.rotation.y = sin(_t * 0.7) * 0.6
		_model.position.y = absf(sin(_t * 2.0)) * 0.25


func _on_body(body) -> void:
	if _taken or not body.is_in_group("player"):
		return
	_taken = true
	set_deferred("monitoring", false)
	Sfx.play(kind, 0.08 if kind == "star" else 0.0)
	collected.emit(kind)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_model, "position:y", _model.position.y + 1.6, 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(_model, "scale", Vector3.ONE * 0.01, 0.4).set_delay(0.15).set_ease(Tween.EASE_IN)
	tw.tween_property(_model, "rotation:y", _model.rotation.y + TAU * 2.0, 0.55)
	tw.chain().tween_callback(queue_free)
