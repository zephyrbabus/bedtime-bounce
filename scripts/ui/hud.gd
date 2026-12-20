extends Control
## In-game HUD: plush star counter, sleepy-sheep counter and Pip's lives counter.
## Stars fly from the world into the counter when collected.

const Kit := preload("res://scripts/ui/ui_kit.gd")

var camera: Camera3D
var sheep_needed := 3

var _shown_stars := 0
var _star_icon: TextureRect
var _star_label: Label
var _star_badge: Control
var _sheep_icon: TextureRect
var _sheep_label: Label
var _goal_panel: PanelContainer
var _moon_open := false
var _life_icon: TextureRect
var _life_label: Label
var _pill_panel: PanelContainer
var _hp := 3
var _left_col: VBoxContainer
var _right_col: VBoxContainer
var _fx_layer: Control
var _vignette: TextureRect
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Kit.make_theme()
	_build_vignette()
	_build_left()
	_build_right()
	_fx_layer = Control.new()
	_fx_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fx_layer)


# ------------------------------------------------------------------ build
func _badge_style(accent: Color) -> StyleBoxFlat:
	var sb := Kit.style(Color(0.12, 0.09, 0.3, 0.86), 34, accent, 3, 14, Color(0.02, 0.0, 0.1, 0.4))
	sb.border_width_bottom = 5
	sb.content_margin_left = 12
	sb.content_margin_right = 22
	sb.content_margin_top = 4
	sb.content_margin_bottom = 6
	return sb


func _badge(accent: Color, parent: Control, shrink: int) -> HBoxContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _badge_style(accent))
	pc.size_flags_horizontal = shrink
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(pc)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	pc.add_child(hb)
	return hb


func _build_left() -> void:
	_left_col = VBoxContainer.new()
	_left_col.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_left_col.position = Vector2(24, 20)
	_left_col.add_theme_constant_override("separation", 10)
	_left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_left_col)

	# --- dream star counter: one star + a plain running count
	var sh := _badge(Kit.GOLD, _left_col, Control.SIZE_SHRINK_BEGIN)
	_star_badge = sh.get_parent()
	var holder := Kit.icon_holder("icon_star", 60)
	_star_icon = holder.get_child(0)
	sh.add_child(holder)
	_star_label = Kit.label("0", 38, Kit.GOLD_LIGHT, 9)
	_star_label.custom_minimum_size.x = 44
	sh.add_child(_star_label)

	# --- sleepy sheep counter: one sheep + a plain running count
	var shh := _badge(Color(0.8, 0.82, 1.0), _left_col, Control.SIZE_SHRINK_BEGIN)
	_goal_panel = shh.get_parent()
	var sph := Kit.icon_holder("icon_sheep_sleep", 54)
	_sheep_icon = sph.get_child(0)
	shh.add_child(sph)
	_sheep_label = Kit.label("0", 36, Kit.CREAM, 8)
	_sheep_label.custom_minimum_size.x = 44
	shh.add_child(_sheep_label)


func _build_right() -> void:
	_right_col = VBoxContainer.new()
	_right_col.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_right_col.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_right_col.offset_right = -24
	_right_col.offset_top = 20
	_right_col.add_theme_constant_override("separation", 10)
	_right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_right_col)

	# --- lives: Pip icon + "x3"
	var ph := _badge(Kit.PINK, _right_col, Control.SIZE_SHRINK_END)
	_pill_panel = ph.get_parent()
	var lh := Kit.icon_holder("icon_pip", 54)
	_life_icon = lh.get_child(0)
	ph.add_child(lh)
	_life_label = Kit.label("x%d" % _hp, 34, Kit.CREAM, 8)
	_life_label.custom_minimum_size.x = 50
	ph.add_child(_life_label)


func _build_vignette() -> void:
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.45, 0.65, 0.0))
	g.set_color(1, Color(1.0, 0.45, 0.65, 0.85))
	g.set_offset(0, 0.55)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.05, 0.5)
	gt.width = 256
	gt.height = 256
	_vignette = TextureRect.new()
	_vignette.texture = gt
	_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.modulate.a = 0.0
	add_child(_vignette)


# ------------------------------------------------------------------ public API
func setup(cam: Camera3D, needed: int) -> void:
	camera = cam
	sheep_needed = needed
	_star_label.text = "0"
	_sheep_label.text = "0"


## Slide the HUD clusters in from the screen edges.
func intro() -> void:
	visible = true
	_left_col.modulate.a = 0.0
	_right_col.modulate.a = 0.0
	var lx := _left_col.position.x
	_left_col.position.x = lx - 160
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_left_col, "position:x", lx, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_left_col, "modulate:a", 1.0, 0.35)
	tw.tween_property(_right_col, "modulate:a", 1.0, 0.5).set_delay(0.15)
	_right_col.scale = Vector2(0.7, 0.7)
	_right_col.pivot_offset = Vector2(_right_col.size.x, 0)
	tw.tween_property(_right_col, "scale", Vector2.ONE, 0.6).set_delay(0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A star was collected at world_pos: a little star flies into the counter, then the number bumps.
func add_star(world_pos: Vector3) -> void:
	var from := _project(world_pos + Vector3(0, 0.5, 0))
	if from == Vector2.INF:
		_bump_star()
		return
	var f := Kit.icon("icon_star_small", 44)
	f.position = from - f.size * 0.5
	_fx_layer.add_child(f)
	var to := _star_icon.get_global_rect().get_center() - _fx_layer.get_global_rect().position
	var ctrl := from.lerp(to, 0.35) + Vector2(randf_range(-80, 80), -160)
	var tw := f.create_tween().set_parallel(true)
	tw.tween_method(func(t: float):
		var a := from.lerp(ctrl, t)
		var b := ctrl.lerp(to, t)
		f.position = a.lerp(b, t) - f.size * 0.5
		f.rotation = t * TAU
		f.scale = Vector2.ONE * lerpf(1.35, 0.65, t), 0.0, 1.0, 0.62).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func():
		f.queue_free()
		_bump_star())


func _bump_star() -> void:
	_shown_stars += 1
	_star_label.text = str(_shown_stars)
	_squash(_star_label, Vector2(1.5, 0.7))
	_star_icon.rotation = 0.0
	var tw := _star_icon.create_tween().set_parallel(true)
	_star_icon.scale = Vector2(1.35, 1.35)
	tw.tween_property(_star_icon, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_star_icon, "rotation", TAU / 5.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(func(): _star_icon.rotation = 0.0)
	_sparkle_burst(_star_icon.get_global_rect().get_center() - _fx_layer.get_global_rect().position, Kit.GOLD_LIGHT, 7)


func sheep_collected(count: int) -> void:
	_sheep_label.text = str(count)
	_squash(_sheep_label, Vector2(1.5, 0.7))
	var ic := _sheep_icon
	ic.texture = Kit.tex("icon_sheep_awake")
	ic.modulate = Color.WHITE
	ic.rotation = 0.0
	ic.scale = Vector2(0.4, 0.4)
	var tw := ic.create_tween()
	tw.tween_property(ic, "scale", Vector2(1.45, 1.45), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(ic, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	var hop := ic.create_tween()
	for k in 3:
		hop.tween_property(ic, "position:y", -12.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		hop.tween_property(ic, "position:y", 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_sparkle_burst(ic.get_global_rect().get_center() - _fx_layer.get_global_rect().position, Kit.CREAM, 10)
	Sfx.play("pop", 0.05, -8.0)


## The goal is still locked: wiggle the sheep counter so the player sees what's missing.
func nudge_goal() -> void:
	var x0 := 0.0
	var tw := _goal_panel.create_tween()
	for k in 3:
		tw.tween_property(_goal_panel, "position:x", x0 + 10.0, 0.05)
		tw.tween_property(_goal_panel, "position:x", x0 - 10.0, 0.05)
	tw.tween_property(_goal_panel, "position:x", x0, 0.05)
	_glow(_goal_panel, Kit.LAVENDER)


func moon_opened() -> void:
	_moon_open = true
	_glow(_goal_panel, Kit.GOLD_LIGHT)
	_sparkle_burst(_sheep_icon.get_global_rect().get_center() - _fx_layer.get_global_rect().position, Kit.GOLD_LIGHT, 14)


func set_hp(hp: int) -> void:
	var lost := hp < _hp
	_hp = maxi(hp, 0)
	_life_label.text = "x%d" % _hp
	if lost:
		_squash(_life_label, Vector2(1.6, 0.6))
		var p := _life_icon
		var tw := p.create_tween()
		tw.tween_property(p, "position:y", -18.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(p, "rotation", 0.4, 0.16)
		tw.tween_property(p, "position:y", 0.0, 0.22).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(p, "rotation", 0.0, 0.22)
		if _hp == 0:
			p.modulate = Color(0.36, 0.33, 0.58, 0.6)
		_vignette.modulate.a = 1.0
		create_tween().tween_property(_vignette, "modulate:a", 0.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


# ------------------------------------------------------------------ fx helpers
func _project(world_pos: Vector3) -> Vector2:
	if camera == null or not is_instance_valid(camera) or camera.is_position_behind(world_pos):
		return Vector2.INF
	var p := camera.unproject_position(world_pos)
	var r := get_viewport().get_visible_rect()
	if not r.grow(60).has_point(p):
		return Vector2.INF
	return p - _fx_layer.get_global_rect().position


func _squash(c: Control, s: Vector2) -> void:
	c.pivot_offset = c.size * 0.5
	c.scale = s
	c.create_tween().tween_property(c, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _glow(c: Control, col: Color) -> void:
	var tw := c.create_tween()
	tw.tween_property(c, "modulate", Color(col.r * 1.4, col.g * 1.4, col.b * 1.4), 0.2)
	tw.tween_property(c, "modulate", Color.WHITE, 0.8)


func _sparkle_burst(center: Vector2, col: Color, n: int) -> void:
	for i in n:
		var s := Kit.label("✦", randi_range(14, 24), col, 4)
		_fx_layer.add_child(s)
		s.size = s.get_combined_minimum_size()
		s.pivot_offset = s.size * 0.5
		s.position = center - s.size * 0.5
		var a := TAU * float(i) / n + randf_range(-0.3, 0.3)
		var d := randf_range(30.0, 60.0)
		var tw := s.create_tween().set_parallel(true)
		tw.tween_property(s, "position", s.position + Vector2(cos(a), sin(a)) * d, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(s, "rotation", randf_range(-2.0, 2.0), 0.5)
		tw.tween_property(s, "scale", Vector2(0.2, 0.2), 0.5).set_delay(0.1)
		tw.tween_property(s, "modulate:a", 0.0, 0.3).set_delay(0.25)
		tw.chain().tween_callback(s.queue_free)


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	# idle life: star breathes, the sleeping sheep sways, the open moon rocks, last life trembles
	if _star_icon.rotation == 0.0:
		_star_icon.scale = _star_icon.scale.lerp(Vector2.ONE * (1.0 + sin(_t * 2.6) * 0.05), 0.2)
	if _sheep_icon.texture == Kit.tex("icon_sheep_sleep"):
		_sheep_icon.rotation = sin(_t * 1.4) * 0.1
	if _hp == 1:
		_life_icon.rotation = sin(_t * 22.0) * 0.08
		_life_icon.modulate = Color(1.0, 0.75 + sin(_t * 6.0) * 0.25, 0.85)
