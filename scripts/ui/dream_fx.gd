extends Control
## Lightweight 2D ambience layer: twinkling sparkles, drifting "z" letters and soft bokeh orbs.
## Pure _draw() so it is resolution independent and cheap.

const Kit := preload("res://scripts/ui/ui_kit.gd")

@export var sparkle_count := 46
@export var zzz_count := 9
@export var orb_count := 10
@export var intensity := 1.0

var _sparkles: Array = []
var _zzz: Array = []
var _orbs: Array = []
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in sparkle_count:
		_sparkles.append({
			"p": Vector2(randf(), randf()), "s": randf_range(3.0, 9.0),
			"ph": randf() * TAU, "sp": randf_range(1.2, 3.2),
			"c": [Kit.GOLD_LIGHT, Kit.CREAM, Kit.PINK, Kit.LAVENDER_SOFT].pick_random(),
			"drift": randf_range(-6.0, 6.0)})
	for i in zzz_count:
		_zzz.append(_new_z(true))
	for i in orb_count:
		_orbs.append({"p": Vector2(randf(), randf()), "r": randf_range(40.0, 140.0),
			"ph": randf() * TAU, "c": [Kit.LAVENDER, Kit.PINK, Kit.GOLD].pick_random()})


func _new_z(random_y := false) -> Dictionary:
	return {"x": randf(), "y": randf() if random_y else 1.08, "s": randf_range(18.0, 42.0),
		"sp": randf_range(0.025, 0.06), "ph": randf() * TAU, "rot": randf_range(-0.4, 0.2)}


func _process(delta: float) -> void:
	_t += delta
	for z in _zzz:
		z.y -= z.sp * delta
		if z.y < -0.1:
			z.merge(_new_z(), true)
	queue_redraw()


func _draw() -> void:
	var sz := size
	if sz.x < 2.0:
		return
	# bokeh orbs
	for o in _orbs:
		var p: Vector2 = o.p * sz + Vector2(sin(_t * 0.2 + o.ph) * 30.0, cos(_t * 0.17 + o.ph) * 20.0)
		var col: Color = o.c
		for k in 4:
			col.a = 0.025 * intensity
			draw_circle(p, o.r * (1.0 - k * 0.2), col)
	# sparkles (4-point twinkles)
	for s in _sparkles:
		var tw := 0.5 + 0.5 * sin(_t * s.sp + s.ph)
		var p: Vector2 = s.p * sz + Vector2(sin(_t * 0.3 + s.ph) * s.drift, 0)
		var r: float = s.s * (0.45 + tw * 0.75)
		var col: Color = s.c
		col.a = (0.25 + tw * 0.75) * intensity
		_star4(p, r, col)
		var glow := col
		glow.a *= 0.18
		draw_circle(p, r * 1.1, glow)
	# drifting Zzz
	var f := Kit.font()
	for z in _zzz:
		var p := Vector2(z.x * sz.x + sin(_t * 0.8 + z.ph) * 24.0, z.y * sz.y)
		var a := clampf(minf((1.08 - z.y) * 4.0, z.y * 4.0), 0.0, 1.0) * 0.55 * intensity
		draw_set_transform(p, z.rot + sin(_t + z.ph) * 0.15, Vector2.ONE)
		draw_string_outline(f, Vector2.ZERO, "z", HORIZONTAL_ALIGNMENT_LEFT, -1, int(z.s), 6, Color(Kit.OUTLINE, a * 0.6))
		draw_string(f, Vector2.ZERO, "z", HORIZONTAL_ALIGNMENT_LEFT, -1, int(z.s), Color(Kit.LAVENDER_SOFT, a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _star4(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		var a := i * PI / 4.0
		var rr := r if i % 2 == 0 else r * 0.28
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, col)
