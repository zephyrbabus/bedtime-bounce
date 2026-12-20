extends RefCounted
## Shared dreamy palette, textures, styleboxes and small widget factories for every UI screen.

const MIDNIGHT := Color(0.09, 0.07, 0.24)
const INDIGO := Color(0.17, 0.14, 0.40)
const INDIGO_LIGHT := Color(0.32, 0.26, 0.62)
const LAVENDER := Color(0.72, 0.65, 1.0)
const LAVENDER_SOFT := Color(0.86, 0.82, 1.0)
const GOLD := Color(1.0, 0.82, 0.42)
const GOLD_LIGHT := Color(1.0, 0.93, 0.68)
const PINK := Color(1.0, 0.64, 0.78)
const CREAM := Color(1.0, 0.97, 0.9)
const OUTLINE := Color(0.1, 0.07, 0.26)

const FONT_PATH := "res://assets/fonts/DejaVuSans-Bold.ttf"
const BLUR_SHADER := preload("res://shaders/ui_blur.gdshader")

static var _font: Font
static var _tex: Dictionary = {}
static var _theme: Theme


static func font() -> Font:
	if _font == null:
		var base: Font = load(FONT_PATH)
		var fv := FontVariation.new()
		fv.base_font = base
		fv.spacing_glyph = -1
		_font = fv
	return _font


static func tex(tex_name: String) -> Texture2D:
	if not _tex.has(tex_name):
		_tex[tex_name] = load("res://assets/ui/%s.png" % tex_name)
	return _tex[tex_name]


static func style(bg: Color, radius := 24, border := Color(0, 0, 0, 0), border_w := 0,
		shadow := 0, shadow_col := Color(0, 0, 0, 0.35)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 12
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.shadow_size = shadow
	sb.shadow_color = shadow_col
	sb.shadow_offset = Vector2(0, shadow * 0.35)
	sb.anti_aliasing = true
	return sb


static func pill(bg: Color, border: Color, margins := Vector4(20, 8, 20, 8)) -> StyleBoxFlat:
	var sb := style(bg, 40, border, 3, 10)
	sb.border_width_bottom = 5
	sb.content_margin_left = margins.x
	sb.content_margin_top = margins.y
	sb.content_margin_right = margins.z
	sb.content_margin_bottom = margins.w
	return sb


static func label(text: String, size: int, col := CREAM, outline := -1) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", OUTLINE)
	l.add_theme_constant_override("outline_size", maxi(4, size / 4) if outline < 0 else outline)
	l.add_theme_color_override("font_shadow_color", Color(0.05, 0.02, 0.15, 0.45))
	l.add_theme_constant_override("shadow_offset_y", maxi(2, size / 14))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func icon(tex_name: String, px: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex(tex_name)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(px, px)
	t.size = Vector2(px, px)
	t.pivot_offset = Vector2(px, px) * 0.5
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## A fixed-size holder so the inner icon can squash/spin freely inside containers.
static func icon_holder(tex_name: String, px: float) -> Control:
	var h := Control.new()
	h.custom_minimum_size = Vector2(px, px)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(icon(tex_name, px))
	return h


## Keyboard key-cap chip (cream plush key with a darker "depth" edge).
static func keycap(text: String, size := 18) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := style(CREAM, 10, Color(0.62, 0.56, 0.86), 2, 0)
	sb.border_width_bottom = 5
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 2
	sb.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", sb)
	var l := label(text, size, MIDNIGHT, 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	p.add_child(l)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## Gamepad face/shoulder button glyph (round coloured badge).
static func padglyph(text: String, col: Color, size := 16) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := style(col, 20, col.darkened(0.45), 2, 0)
	sb.border_width_bottom = 4
	sb.content_margin_left = 9 if text.length() == 1 else 10
	sb.content_margin_right = 9 if text.length() == 1 else 10
	sb.content_margin_top = 1
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(label(text, size, CREAM, 5))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## Full-screen blurred, tinted backdrop used behind modal cards.
static func blur_backdrop(strength := 2.6, tint := Color(0.08, 0.05, 0.22, 0.55)) -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = BLUR_SHADER
	m.set_shader_parameter("blur", strength)
	m.set_shader_parameter("tint", tint)
	r.material = m
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	return r


static func make_theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 22
	# Sliders: plush track with a little dream-star grabber.
	var track := style(Color(0.08, 0.06, 0.2, 0.9), 8, LAVENDER * Color(1, 1, 1, 0.5), 2)
	track.content_margin_top = 5
	track.content_margin_bottom = 5
	var fill := style(GOLD, 8)
	fill.content_margin_top = 5
	fill.content_margin_bottom = 5
	var fill_hi := style(GOLD_LIGHT, 8)
	fill_hi.content_margin_top = 5
	fill_hi.content_margin_bottom = 5
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill_hi)
	t.set_icon("grabber", "HSlider", tex("grabber_star"))
	t.set_icon("grabber_highlight", "HSlider", tex("grabber_star"))
	var focus := style(Color(0, 0, 0, 0), 12, GOLD_LIGHT, 2)
	focus.set_expand_margin_all(6)
	t.set_stylebox("focus", "HSlider", focus)
	t.set_color("font_color", "Label", CREAM)
	_theme = t
	return t
