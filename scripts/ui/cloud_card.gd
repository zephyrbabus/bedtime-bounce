extends PanelContainer
## A plush "dream cloud" card: rounded panel with puffy cloud bumps along the top edge,
## a stitched inner seam and little corner stars. Pops in with a springy tween.

const Kit := preload("res://scripts/ui/ui_kit.gd")

var bg := Color(0.13, 0.1, 0.33, 0.97)
var border := Color(0.66, 0.58, 1.0, 0.95)
var bump_r := 26.0
var _t := 0.0


func _init() -> void:
	var sb := Kit.style(bg, 38, border, 4, 34, Color(0.02, 0.0, 0.1, 0.55))
	sb.content_margin_left = 44
	sb.content_margin_right = 44
	sb.content_margin_top = 40
	sb.content_margin_bottom = 36
	add_theme_stylebox_override("panel", sb)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	resized.connect(func(): pivot_offset = size * 0.5)


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_t += delta
		queue_redraw()


func _draw() -> void:
	var w := size.x
	if w < 60.0:
		return
	# puffy cloud bumps along the top edge (border ring first, then fill)
	var n := maxi(3, int((w - 120.0) / (bump_r * 2.1)))
	var pts: Array[Vector2] = []
	for i in n:
		var t := (i + 0.5) / n
		var x := lerpf(70.0, w - 70.0, t)
		var r := bump_r * (0.8 + 0.35 * sin(i * 2.3 + 1.0))
		pts.append(Vector2(x, 6.0 - r * 0.25))
	for i in pts.size():
		var r := bump_r * (0.8 + 0.35 * sin(i * 2.3 + 1.0))
		draw_circle(pts[i], r + 4.0, border)
	for i in pts.size():
		var r := bump_r * (0.8 + 0.35 * sin(i * 2.3 + 1.0))
		draw_circle(pts[i], r, bg)
	draw_rect(Rect2(40, 4, w - 80, bump_r * 0.8), bg)
	# stitched seam just inside the border
	var inset := 12.0
	var rect := Rect2(Vector2(inset, inset), size - Vector2(inset, inset) * 2.0)
	_dashed_round_rect(rect, 28.0, Color(0.78, 0.72, 1.0, 0.28))
	# twinkling corner stars
	var cs := [Vector2(26, size.y - 26), Vector2(w - 26, size.y - 26)]
	for i in cs.size():
		var tw := 0.6 + 0.4 * sin(_t * 2.2 + i * 1.7)
		_star(cs[i], 9.0 * tw + 3.0, Color(Kit.GOLD_LIGHT, 0.55 + 0.45 * tw))


func _dashed_round_rect(r: Rect2, rad: float, col: Color) -> void:
	var dash := 9.0
	var gap := 7.0
	var segs := [
		[r.position + Vector2(rad, 0), r.position + Vector2(r.size.x - rad, 0)],
		[r.position + Vector2(rad, r.size.y), r.position + Vector2(r.size.x - rad, r.size.y)],
		[r.position + Vector2(0, rad), r.position + Vector2(0, r.size.y - rad)],
		[r.position + Vector2(r.size.x, rad), r.position + Vector2(r.size.x, r.size.y - rad)],
	]
	for s in segs:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var L := a.distance_to(b)
		var d := (b - a).normalized()
		var p := 0.0
		while p < L:
			draw_line(a + d * p, a + d * minf(p + dash, L), col, 2.0, true)
			p += dash + gap
	var corners := [
		[r.position + Vector2(rad, rad), PI], [r.position + Vector2(r.size.x - rad, rad), PI * 1.5],
		[r.end - Vector2(rad, rad), 0.0], [r.position + Vector2(rad, r.size.y - rad), PI * 0.5]]
	for c in corners:
		draw_arc(c[0], rad, c[1], c[1] + PI * 0.5, 8, col, 2.0, true)


func _star(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2 + i * PI / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
	draw_colored_polygon(pts, col)


## Springy entrance from slightly below and squashed.
func pop_in(delay := 0.0) -> void:
	pivot_offset = size * 0.5
	scale = Vector2(0.86, 0.86)
	modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "scale", Vector2.ONE, 0.5).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 1.0, 0.22).set_delay(delay)
