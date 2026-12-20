extends Button
## Plush pill button: springy hover/focus scale, squishy press, soft UI chimes.

const Kit := preload("res://scripts/ui/ui_kit.gd")

enum Variant { PRIMARY, SECONDARY, GHOST }

var variant := Variant.SECONDARY
var _tw: Tween
var quiet := false  ## suppress the hover tick (e.g. when focus is grabbed programmatically)


static func make(txt: String, v := Variant.SECONDARY, icon_name := "", min_w := 300.0) -> Button:
	var b: Button = load("res://scripts/ui/dream_button.gd").new()
	b.text = txt
	b.variant = v
	if icon_name != "":
		b.icon = Kit.tex(icon_name)
	b.custom_minimum_size = Vector2(min_w, 58 if v == Variant.PRIMARY else 50)
	return b


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_theme_font_override("font", Kit.font())
	add_theme_font_size_override("font_size", 26 if variant == Variant.PRIMARY else 21)
	add_theme_constant_override("icon_max_width", 34 if variant == Variant.PRIMARY else 28)
	add_theme_constant_override("h_separation", 12)
	add_theme_constant_override("outline_size", 6 if variant != Variant.PRIMARY else 0)
	add_theme_color_override("font_outline_color", Kit.OUTLINE)
	var bg: Color
	var bg_hi: Color
	var border: Color
	var border_hi: Color
	var fc: Color
	var fc_hi: Color
	match variant:
		Variant.PRIMARY:
			bg = Kit.GOLD
			bg_hi = Kit.GOLD_LIGHT
			border = Color(0.86, 0.55, 0.32)
			border_hi = Kit.PINK
			fc = Kit.MIDNIGHT
			fc_hi = Kit.MIDNIGHT
		Variant.SECONDARY:
			bg = Color(0.27, 0.22, 0.56, 0.92)
			bg_hi = Color(0.48, 0.39, 0.86, 0.98)
			border = Color(0.62, 0.55, 0.95, 0.9)
			border_hi = Kit.GOLD_LIGHT
			fc = Kit.CREAM
			fc_hi = Color.WHITE
		_:
			bg = Color(0.15, 0.12, 0.35, 0.55)
			bg_hi = Color(0.32, 0.26, 0.65, 0.85)
			border = Color(0.62, 0.55, 0.95, 0.5)
			border_hi = Kit.GOLD_LIGHT
			fc = Kit.LAVENDER_SOFT
			fc_hi = Color.WHITE
	var n := Kit.pill(bg, border)
	var h := Kit.pill(bg_hi, border_hi)
	h.shadow_color = Color(1.0, 0.8, 0.45, 0.35) if variant != Variant.PRIMARY else Color(1.0, 0.75, 0.6, 0.55)
	h.shadow_size = 18
	h.shadow_offset = Vector2.ZERO
	var p := Kit.pill(bg.darkened(0.12), border_hi)
	p.border_width_bottom = 2
	p.content_margin_top += 3
	add_theme_stylebox_override("normal", n)
	add_theme_stylebox_override("hover", h)
	add_theme_stylebox_override("focus", h)
	add_theme_stylebox_override("pressed", p)
	add_theme_stylebox_override("hover_pressed", p)
	add_theme_stylebox_override("disabled", Kit.pill(bg.darkened(0.4), border.darkened(0.4)))
	add_theme_color_override("font_color", fc)
	add_theme_color_override("font_hover_color", fc_hi)
	add_theme_color_override("font_focus_color", fc_hi)
	add_theme_color_override("font_pressed_color", fc_hi)
	add_theme_color_override("font_hover_pressed_color", fc_hi)
	resized.connect(func(): pivot_offset = size * 0.5)
	mouse_entered.connect(func():
		if not disabled and not has_focus():
			grab_focus())
	focus_entered.connect(_on_focus_in)
	focus_exited.connect(_on_focus_out)
	button_down.connect(_on_down)
	pressed.connect(func(): Sfx.play("confirm", 0.03, -8.0))


func _on_focus_in() -> void:
	if not quiet:
		Sfx.play("hover", 0.06, -14.0)
	quiet = false
	_scale_to(Vector2(1.06, 1.06), 0.28, Tween.TRANS_BACK)


func _on_focus_out() -> void:
	_scale_to(Vector2.ONE, 0.22, Tween.TRANS_CUBIC)


func _on_down() -> void:
	if _tw:
		_tw.kill()
	_tw = create_tween()
	_tw.tween_property(self, "scale", Vector2(1.1, 0.9), 0.06)
	_tw.tween_property(self, "scale", Vector2(1.06, 1.06) if has_focus() else Vector2.ONE, 0.35) \
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _scale_to(s: Vector2, t: float, trans: int) -> void:
	if _tw:
		_tw.kill()
	_tw = create_tween()
	_tw.tween_property(self, "scale", s, t).set_trans(trans).set_ease(Tween.EASE_OUT)


func focus_quietly() -> void:
	quiet = true
	grab_focus()
