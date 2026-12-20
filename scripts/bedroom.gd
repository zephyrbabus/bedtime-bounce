extends Node3D
## The bedroom shell, built procedurally with real architectural depth:
## thick walls, raised-panel wainscoting, baseboards, chair rail, fluted
## pilasters with sconces, a stepped dentil crown molding, a deep window nook
## with a cushioned seat, a recessed bookshelf alcove and chunky end columns.
##
## Each wall is built in its own local space:  u = along the wall,
## v = up, w = out from the inner face into the room (negative = into the wall).

const HALF := 30.0          # floor spans -HALF..HALF on X and Z
const WALL_H := 28.0
const WALL_T := 1.6
const COL := 0.8            # half-width of the chunky columns at the open wall ends
const L := HALF * 2.0

# Back wall window (u = x + HALF)
const WIN_U := Vector2(26.0, 38.0)
const WIN_V := Vector2(8.5, 22.0)
const NOOK_D := 3.2
# Left wall bookshelf alcove (u = HALF - z)
const ALC_U := Vector2(32.0, 40.0)
const ALC_V := Vector2(6.0, 17.5)
const ALC_D := 2.6
## [top height, u0, u1] — staggered so Pip can zig-zag up.
const SHELVES := [[8.7, 32.0, 36.4], [11.3, 35.6, 40.0], [13.9, 32.0, 36.4]]

const BACK_PILASTERS := [7.0, 16.0, 47.0, 55.0]
const LEFT_PILASTERS := [7.0, 16.0, 25.0, 48.0, 56.0]

const WALLPAPER := preload("res://shaders/wallpaper.gdshader")

var m_paper: ShaderMaterial
var m_wains: StandardMaterial3D
var m_frame: StandardMaterial3D
var m_trim: StandardMaterial3D
var m_pilaster: StandardMaterial3D
var m_niche: StandardMaterial3D
var m_bead: StandardMaterial3D
var m_glass: StandardMaterial3D
var m_cushion: StandardMaterial3D
var m_curtain: StandardMaterial3D
var m_slab: StandardMaterial3D
var m_gold: StandardMaterial3D
var m_glow: StandardMaterial3D
var m_star: StandardMaterial3D
var m_cloud: StandardMaterial3D
var m_floor: StandardMaterial3D

## Per-wall context used by the helpers while building.
var _corner_start := true


func _ready() -> void:
	_make_materials()
	_build_floor()
	var back := _wall_node(Vector3(-HALF, 0, -HALF), 0.0)
	var left := _wall_node(Vector3(-HALF, 0, HALF), PI / 2)
	_corner_start = true
	_build_wall(back, [Rect2(WIN_U.x, WIN_V.x, WIN_U.y - WIN_U.x, WIN_V.y - WIN_V.x)], BACK_PILASTERS)
	_build_window(back)
	_corner_start = false
	_build_wall(left, [Rect2(ALC_U.x, ALC_V.x, ALC_U.y - ALC_U.x, ALC_V.y - ALC_V.x)], LEFT_PILASTERS)
	_build_alcove(left)


# ------------------------------------------------------------------ materials
func _mat(c: Color, rough := 0.85, emit := 0.0, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	return m


func _make_materials() -> void:
	m_paper = ShaderMaterial.new()
	m_paper.shader = WALLPAPER
	m_wains = _mat(Color(0.42, 0.38, 0.68), 0.75)
	m_frame = _mat(Color(0.64, 0.6, 0.88), 0.6)
	m_trim = _mat(Color(0.93, 0.91, 1.0), 0.55)
	m_pilaster = _mat(Color(0.29, 0.3, 0.6), 0.8)
	m_niche = _mat(Color(0.36, 0.3, 0.6), 0.9)
	m_bead = _mat(Color(0.8, 0.64, 0.86), 0.8)
	m_glass = _mat(Color(0.16, 0.22, 0.55), 1.0, 1.3)
	m_cushion = _mat(Color(0.98, 0.64, 0.78), 1.0)
	m_curtain = _mat(Color(0.95, 0.6, 0.76), 1.0)
	m_slab = _mat(Color(0.3, 0.24, 0.4), 0.9)
	m_gold = _mat(Color(1.0, 0.82, 0.45), 0.3, 0.0, 0.6)
	m_glow = _mat(Color(1.0, 0.86, 0.6), 0.5, 3.0)
	m_star = _mat(Color(1.0, 0.9, 0.6), 0.5, 1.6)
	m_star.cull_mode = BaseMaterial3D.CULL_DISABLED
	m_cloud = _mat(Color(0.93, 0.9, 1.0), 1.0, 0.25)
	m_floor = _mat(Color.WHITE, 0.72)
	m_floor.vertex_color_use_as_albedo = true


# ------------------------------------------------------------------ helpers
func _box(parent: Node3D, center: Vector3, size: Vector3, mat: Material, collide := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = center
	parent.add_child(mi)
	if collide:
		var sb := StaticBody3D.new()
		sb.position = center
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		sb.add_child(cs)
		parent.add_child(sb)
	return mi


## Box in wall-local (u, v, w) ranges.
func _wb(wall: Node3D, u0: float, u1: float, v0: float, v1: float, w0: float, w1: float, mat: Material, collide := true) -> MeshInstance3D:
	return _box(wall, Vector3((u0 + u1) * 0.5, (v0 + v1) * 0.5, (w0 + w1) * 0.5),
		Vector3(u1 - u0, v1 - v0, w1 - w0), mat, collide)


func _multi(parent: Node3D, mesh: Mesh, xforms: Array, mat: Material, colors: Array = []) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors.size() > 0
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		if mm.use_colors:
			mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	parent.add_child(mmi)
	return mmi


func _wall_node(origin: Vector3, rot_y: float) -> Node3D:
	var n := Node3D.new()
	n.position = origin
	n.rotation.y = rot_y
	add_child(n)
	return n


## Trim run start/end for a molding that sticks out `d` from the wall face.
## At the inner corner, the back wall butts against the left wall's trims;
## at the open end, trims stop against the chunky column.
func _ua(d: float) -> float:
	return d if _corner_start else COL


func _ub(_d: float) -> float:
	return L - COL if _corner_start else L


func _trim(wall: Node3D, v0: float, v1: float, d: float, mat: Material, collide := true) -> void:
	_wb(wall, _ua(d), _ub(d), v0, v1, 0.0, d, mat, collide)


func _in_holes(u: float, v0: float, v1: float, holes: Array, margin: float) -> bool:
	for h: Rect2 in holes:
		if u > h.position.x - margin and u < h.end.x + margin and v1 > h.position.y - margin and v0 < h.end.y + margin:
			return true
	return false


# ------------------------------------------------------------------ floor
func _build_floor() -> void:
	var x0 := -HALF - WALL_T - 0.2
	var x1 := HALF + COL + 0.2
	var mid := (x0 + x1) * 0.5
	var span := x1 - x0
	# chunky floating slab (visual) + a single solid collider flush with the boards
	_box(self, Vector3(mid, -1.0, mid), Vector3(span, 1.6, span), m_slab, false)
	var col := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(span, 1.8, span)
	cs.shape = bs
	col.position = Vector3(mid, -0.9, mid)
	col.add_child(cs)
	add_child(col)
	# trim band capping the slab on the open sides
	_box(self, Vector3(mid, -0.12, x1 - 0.2), Vector3(span, 0.24, 0.4), m_trim, false)
	_box(self, Vector3(x1 - 0.2, -0.12, mid), Vector3(0.4, 0.24, span), m_trim, false)

	# planks with staggered butt joints; the small gaps reveal the dark slab below
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var board := BoxMesh.new()
	board.size = Vector3(0.95, 0.2, 1.0)
	var woods := [Color(0.55, 0.42, 0.5), Color(0.6, 0.47, 0.55), Color(0.5, 0.39, 0.48), Color(0.58, 0.44, 0.52)]
	var xf: Array = []
	var cols: Array = []
	for i in int(HALF * 2.0 + 0.8):
		var x := -HALF + 0.5 + i
		var z := -HALF - WALL_T + rng.randf_range(-3.0, 0.0)
		while z < x1:
			var ln := rng.randf_range(6.0, 13.0)
			var z_end := minf(z + ln, x1 - 0.4)
			var zs := maxf(z, -HALF - WALL_T)
			if z_end - zs > 0.3:
				var b := Basis().scaled(Vector3(1, 1, z_end - zs - 0.05))
				xf.append(Transform3D(b, Vector3(x, -0.1, (zs + z_end) * 0.5)))
				var c: Color = woods[rng.randi() % woods.size()]
				cols.append(c.lightened(rng.randf_range(-0.04, 0.04)))
			z += ln
	_multi(self, board, xf, m_floor, cols)

	# cosy rugs
	var rugs := [
		[Vector3(0, 0, 21), 1.0, [[4.6, Color(0.62, 0.52, 0.9)], [3.7, Color(0.98, 0.92, 0.85)], [2.7, Color(1.0, 0.68, 0.78)], [1.5, Color(0.6, 0.78, 1.0)]]],
		[Vector3(1, 0, -6), 0.62, [[9.0, Color(0.45, 0.62, 0.85)], [7.8, Color(0.95, 0.9, 0.98)], [6.4, Color(0.55, 0.45, 0.82)], [3.0, Color(1.0, 0.82, 0.55)]]],
		[Vector3(-17, 0, 11), 1.0, [[4.0, Color(0.55, 0.8, 0.65)], [3.0, Color(0.98, 0.92, 0.85)], [1.6, Color(0.95, 0.6, 0.6)]]],
	]
	for rug in rugs:
		var h := 0.03
		for ring in rug[2]:
			var mi := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = ring[0]
			cm.bottom_radius = ring[0]
			cm.height = h
			cm.radial_segments = 64
			mi.mesh = cm
			mi.material_override = _mat(ring[1], 1.0)
			mi.position = rug[0] + Vector3(0, h * 0.5, 0)
			mi.scale = Vector3(1, 1, rug[1])
			add_child(mi)
			h += 0.012

	# cloud puffs hugging the underside of the floating floor
	var puff := SphereMesh.new()
	puff.radius = 1.0
	puff.height = 2.0
	puff.radial_segments = 20
	puff.rings = 10
	var pxf: Array = []
	var t := x0
	while t < x1:
		for edge in 2:
			var s := rng.randf_range(1.6, 2.6)
			var p := Vector3(t, -1.9 - rng.randf_range(0.0, 0.6), x1 + rng.randf_range(-0.6, 0.2))
			if edge == 1:
				p = Vector3(x1 + rng.randf_range(-0.6, 0.2), p.y, t)
			pxf.append(Transform3D(Basis().scaled(Vector3(s * 1.3, s * 0.6, s * 1.3)), p))
		t += rng.randf_range(2.2, 3.2)
	for i in 30:
		var p := Vector3(rng.randf_range(x0, x1), -2.4 - rng.randf_range(0.0, 1.0), rng.randf_range(x0, x1))
		var s := rng.randf_range(3.0, 5.0)
		pxf.append(Transform3D(Basis().scaled(Vector3(s * 1.4, s * 0.5, s * 1.4)), p))
	var mmi := _multi(self, puff, pxf, m_cloud)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ------------------------------------------------------------------ walls
func _slab(wall: Node3D, u_start: float, u_end: float, holes: Array) -> void:
	var cuts: Array = [u_start, u_end]
	for h: Rect2 in holes:
		cuts.append(h.position.x)
		cuts.append(h.end.x)
	cuts.sort()
	for i in cuts.size() - 1:
		var a: float = cuts[i]
		var b: float = cuts[i + 1]
		if b - a < 0.001:
			continue
		var spans: Array = [Vector2(0.0, WALL_H)]
		for h: Rect2 in holes:
			if h.position.x <= a + 0.001 and h.end.x >= b - 0.001:
				var ns: Array = []
				for s: Vector2 in spans:
					if h.end.y <= s.x or h.position.y >= s.y:
						ns.append(s)
					else:
						if h.position.y > s.x:
							ns.append(Vector2(s.x, h.position.y))
						if h.end.y < s.y:
							ns.append(Vector2(h.end.y, s.y))
				spans = ns
		for s: Vector2 in spans:
			_wb(wall, a, b, s.x, s.y, -WALL_T, 0.0, m_paper)


func _build_wall(wall: Node3D, holes: Array, pilasters: Array) -> void:
	var H := WALL_H
	_slab(wall, -WALL_T if _corner_start else 0.0, L, holes)

	# --- baseboard: tall board + rounded bead
	_trim(wall, 0.0, 0.9, 0.5, m_trim)
	_trim(wall, 0.9, 1.05, 0.42, m_trim, false)
	# --- wainscoting field + raised panels
	_trim(wall, 1.05, 4.7, 0.25, m_wains)
	var a0 := _ua(0.37)
	var a1 := _ub(0.37)
	var n := maxi(1, roundi((a1 - a0) / 3.4))
	var mw := (a1 - a0) / n
	_wb(wall, a0, a1, 1.05, 1.42, 0.25, 0.37, m_frame, false)   # bottom rail
	_wb(wall, a0, a1, 4.33, 4.7, 0.25, 0.37, m_frame, false)    # top rail
	for i in n + 1:
		var u := a0 + i * mw
		_wb(wall, clampf(u - 0.17, a0, a1), clampf(u + 0.17, a0, a1), 1.42, 4.33, 0.25, 0.37, m_frame, false)
		if i < n:
			# recessed field with a raised centre (two layers for a bevelled look)
			_wb(wall, u + 0.37, u + mw - 0.37, 1.6, 4.15, 0.25, 0.3, m_wains, false)
			_wb(wall, u + 0.62, u + mw - 0.62, 1.85, 3.9, 0.3, 0.34, m_frame, false)
	# --- chair rail
	_trim(wall, 4.7, 5.0, 0.5, m_trim)
	_trim(wall, 5.0, 5.2, 0.62, m_trim, false)

	# --- fluted pilasters with brass sconces
	for c: float in pilasters:
		if _in_holes(c, 5.2, H, holes, 1.2):
			continue
		_wb(wall, c - 0.8, c + 0.8, 5.2, 6.1, 0.0, 0.75, m_trim)
		_wb(wall, c - 0.7, c + 0.7, 6.1, 6.3, 0.0, 0.66, m_trim, false)
		_wb(wall, c - 0.6, c + 0.6, 6.3, H - 3.4, 0.0, 0.55, m_pilaster)
		for k: float in [-0.32, 0.0, 0.32]:
			_wb(wall, c + k - 0.07, c + k + 0.07, 6.7, H - 3.8, 0.55, 0.63, m_trim, false)
		_wb(wall, c - 0.75, c + 0.75, H - 3.4, H - 3.2, 0.0, 0.68, m_trim, false)
		_wb(wall, c - 0.9, c + 0.9, H - 3.2, H - 2.4, 0.0, 0.82, m_trim)
		_sconce(wall, c, 13.0)

	# --- stepped crown molding with dentils
	_trim(wall, H - 2.4, H - 2.0, 0.42, m_trim, false)
	_trim(wall, H - 2.0, H - 1.3, 0.25, m_pilaster, false)
	_trim(wall, H - 1.3, H - 0.8, 0.85, m_trim, false)
	_trim(wall, H - 0.8, H - 0.35, 1.2, m_trim, false)
	_trim(wall, H - 0.35, H, 1.5, m_trim, false)
	var dentil := BoxMesh.new()
	dentil.size = Vector3(0.28, 0.45, 0.26)
	var dxf: Array = []
	var u := _ua(0.5) + 0.3
	while u < _ub(0.5) - 0.2:
		dxf.append(Transform3D(Basis(), Vector3(u, H - 1.6, 0.38)))
		u += 0.6
	_multi(wall, dentil, dxf, m_trim)
	# cap board over the wall top (the back wall's cap covers the corner)
	if _corner_start:
		_wb(wall, -WALL_T - 0.2, L + COL + 0.2, H, H + 0.35, -WALL_T - 0.2, 1.65, m_trim, false)
	else:
		_wb(wall, -COL - 0.2, L - 1.65, H, H + 0.35, -WALL_T - 0.2, 1.65, m_trim, false)

	# --- chunky column at the open end of the wall
	var uo := L if _corner_start else 0.0
	_wb(wall, uo - COL, uo + COL, 0.0, H, -WALL_T - 0.3, 1.0, m_pilaster)
	_wb(wall, uo - COL - 0.15, uo + COL + 0.15, 0.0, 1.3, -WALL_T - 0.45, 1.15, m_trim)
	_wb(wall, uo - COL - 0.1, uo + COL + 0.1, 1.3, 1.5, -WALL_T - 0.4, 1.1, m_trim, false)
	_wb(wall, uo - COL - 0.2, uo + COL + 0.2, H - 2.4, H, -WALL_T - 0.5, 1.2, m_trim, false)
	for k: float in [-0.4, 0.0, 0.4]:
		_wb(wall, uo + k - 0.08, uo + k + 0.08, 2.0, H - 3.0, 1.0, 1.08, m_trim, false)
	var fin := MeshInstance3D.new()
	var fs := SphereMesh.new()
	fs.radius = 0.7
	fs.height = 1.4
	fin.mesh = fs
	fin.material_override = m_gold
	fin.position = Vector3(uo, H + 1.05, -WALL_T * 0.5 + 0.2)
	wall.add_child(fin)

	# --- glowing star motifs scattered on the upper wallpaper
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 if _corner_start else 11
	var sxf: Array = []
	var tries := 0
	while sxf.size() < 70 and tries < 800:
		tries += 1
		var su := rng.randf_range(_ua(0.0) + 0.8, _ub(0.0) - 0.8)
		var sv := rng.randf_range(7.0, H - 3.8)
		if _in_holes(su, sv, sv, holes, 1.6):
			continue
		var near := false
		for c: float in pilasters:
			if absf(su - c) < 1.3:
				near = true
		if near:
			continue
		var s := rng.randf_range(0.45, 1.25)
		var b := Basis(Vector3.BACK, rng.randf() * TAU).scaled(Vector3.ONE * s)
		sxf.append(Transform3D(b, Vector3(su, sv, 0.02)))
	var stars := _multi(wall, _star_mesh(0.3, 0.13), sxf, m_star)
	stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _sconce(wall: Node3D, u: float, v: float) -> void:
	_wb(wall, u - 0.3, u + 0.3, v - 0.7, v + 0.1, 0.55, 0.7, m_gold, false)
	_wb(wall, u - 0.08, u + 0.08, v - 0.1, v + 0.06, 0.7, 1.25, m_gold, false)
	var g := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.32
	sm.height = 0.64
	g.mesh = sm
	g.material_override = m_glow
	g.position = Vector3(u, v + 0.3, 1.3)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wall.add_child(g)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.78, 0.52)
	l.light_energy = 1.6
	l.omni_range = 8.5
	l.omni_attenuation = 1.4
	l.position = Vector3(u, v + 0.6, 1.9)
	wall.add_child(l)


func _star_mesh(r_out: float, r_in: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = []
	for i in 10:
		var a := PI * 0.5 + i * TAU / 10.0
		var r := r_out if i % 2 == 0 else r_in
		pts.append(Vector3(cos(a) * r, sin(a) * r, 0.0))
	var c := Vector3(0, 0, 0.06)
	for i in 10:
		st.add_vertex(c)
		st.add_vertex(pts[(i + 1) % 10])
		st.add_vertex(pts[i])
	st.generate_normals()
	return st.commit()


# ------------------------------------------------------------------ window nook
func _build_window(w: Node3D) -> void:
	var u0 := WIN_U.x
	var u1 := WIN_U.y
	var v0 := WIN_V.x
	var v1 := WIN_V.y
	var um := (u0 + u1) * 0.5
	var bk := -NOOK_D
	# deep reveal: bump-out behind the slab + linings through the slab
	_wb(w, u0 - 0.8, u0, v0 - 0.8, v1 + 0.8, bk - 0.3, -WALL_T, m_niche)
	_wb(w, u1, u1 + 0.8, v0 - 0.8, v1 + 0.8, bk - 0.3, -WALL_T, m_niche)
	_wb(w, u0, u1, v1, v1 + 0.8, bk - 0.3, -WALL_T, m_niche)
	_wb(w, u0, u1, v0 - 0.8, v0, bk - 0.3, -WALL_T, m_niche)
	_wb(w, u0, u0 + 0.12, v0, v1, -WALL_T, 0.0, m_niche)
	_wb(w, u1 - 0.12, u1, v0, v1, -WALL_T, 0.0, m_niche)
	_wb(w, u0, u1, v1 - 0.12, v1, -WALL_T, 0.0, m_niche)
	# glowing night-sky glass (doesn't block the moonbeam)
	var glass := _wb(w, u0, u1, v0, v1, bk - 0.12, bk, m_glass, false)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var moon_mat := _mat(Color(1.0, 0.95, 0.72), 0.5, 4.0)
	var moon := MeshInstance3D.new()
	var ms := SphereMesh.new()
	ms.radius = 1.3
	ms.height = 2.6
	moon.mesh = ms
	moon.material_override = moon_mat
	moon.scale = Vector3(1, 1, 0.05)
	moon.position = Vector3(u1 - 3.0, v1 - 3.4, bk + 0.02)
	moon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.add_child(moon)
	var dot := SphereMesh.new()
	dot.radius = 0.07
	dot.height = 0.14
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var dxf: Array = []
	for i in 26:
		dxf.append(Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.6, 1.5)),
			Vector3(rng.randf_range(u0 + 0.6, u1 - 0.6), rng.randf_range(v0 + 0.6, v1 - 0.6), bk + 0.02)))
	var wst := _multi(w, dot, dxf, moon_mat)
	wst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# sash frame + muntins: these cast the moonbeam's window-pane shadow
	var fw := bk + 0.3
	_wb(w, u0 + 0.12, u0 + 0.55, v0, v1, bk, fw, m_trim, false)
	_wb(w, u1 - 0.55, u1 - 0.12, v0, v1, bk, fw, m_trim, false)
	_wb(w, u0, u1, v1 - 0.55, v1 - 0.12, bk, fw, m_trim, false)
	for k: float in [1.0, 2.0]:
		var mu := u0 + (u1 - u0) * k / 3.0
		_wb(w, mu - 0.11, mu + 0.11, v0, v1, bk, fw - 0.05, m_trim, false)
		var mv := v0 + (v1 - v0) * k / 3.0
		_wb(w, u0, u1, mv - 0.11, mv + 0.11, bk, fw - 0.05, m_trim, false)
	# window seat (a real platform) with cushion, pillows and corbels
	_wb(w, u0 - 0.5, u1 + 0.5, v0 - 0.6, v0, bk, 1.3, m_trim)
	_wb(w, u0 + 0.2, u1 - 0.2, v0, v0 + 0.32, bk + 0.3, 1.1, m_cushion)
	_wb(w, u0 - 0.2, u1 + 0.2, v0 - 1.1, v0 - 0.6, 0.0, 0.4, m_frame, false)
	for cu: float in [u0 + 0.8, um, u1 - 0.8]:
		_wb(w, cu - 0.35, cu + 0.35, v0 - 2.4, v0 - 0.6, 0.0, 1.0, m_trim, false)
		_wb(w, cu - 0.25, cu + 0.25, v0 - 2.8, v0 - 2.4, 0.0, 0.6, m_trim, false)
	for pu: float in [u0 + 1.4, u1 - 1.4]:
		var p := MeshInstance3D.new()
		var ps := SphereMesh.new()
		ps.radius = 0.8
		ps.height = 1.6
		p.mesh = ps
		p.material_override = _mat(Color(0.98, 0.95, 0.9), 1.0)
		p.scale = Vector3(1.1, 0.75, 0.45)
		p.position = Vector3(pu, v0 + 0.85, bk + 0.75)
		p.rotation.z = 0.25 if pu < um else -0.25
		w.add_child(p)
	# casing on the room face, crowned with a keystone
	_wb(w, u0 - 0.9, u0, v0 - 0.6, v1 + 1.0, 0.0, 0.4, m_trim)
	_wb(w, u1, u1 + 0.9, v0 - 0.6, v1 + 1.0, 0.0, 0.4, m_trim)
	_wb(w, u0 - 1.2, u1 + 1.2, v1, v1 + 1.0, 0.0, 0.5, m_trim, false)
	_wb(w, u0 - 1.4, u1 + 1.4, v1 + 1.0, v1 + 1.25, 0.0, 0.72, m_trim, false)
	_wb(w, um - 0.6, um + 0.6, v1 - 0.3, v1 + 1.45, 0.0, 0.78, m_frame, false)
	# curtain rod + softly folded curtains
	var rod := MeshInstance3D.new()
	var rc := CylinderMesh.new()
	rc.top_radius = 0.1
	rc.bottom_radius = 0.1
	rc.height = (u1 - u0) + 7.0
	rod.mesh = rc
	rod.material_override = m_gold
	rod.rotation.z = PI / 2
	rod.position = Vector3(um, v1 + 1.9, 1.25)
	w.add_child(rod)
	for eu: float in [u0 - 3.5, u1 + 3.5]:
		var f := MeshInstance3D.new()
		var fs := SphereMesh.new()
		fs.radius = 0.25
		fs.height = 0.5
		f.mesh = fs
		f.material_override = m_gold
		f.position = Vector3(eu, v1 + 1.9, 1.25)
		w.add_child(f)
	var fold := CylinderMesh.new()
	fold.top_radius = 0.34
	fold.bottom_radius = 0.42
	fold.height = (v1 + 1.9) - (v0 - 1.6)
	fold.radial_segments = 16
	for side: float in [-1.0, 1.0]:
		var cu := (u0 - 2.0) if side < 0.0 else (u1 + 2.0)
		for k in 4:
			var f := MeshInstance3D.new()
			f.mesh = fold
			f.material_override = m_curtain
			f.position = Vector3(cu + (k - 1.5) * 0.55, (v1 + 1.9 + v0 - 1.6) * 0.5, 0.95 + (0.18 if k % 2 == 0 else 0.0))
			w.add_child(f)

	# moonbeam pouring through the panes (muntins cast a window-pane pattern)
	var spot := SpotLight3D.new()
	spot.light_color = Color(0.62, 0.72, 1.0)
	spot.light_energy = 4.0
	spot.spot_range = 55.0
	spot.spot_angle = 24.0
	spot.spot_attenuation = 0.6
	spot.shadow_enabled = true
	spot.shadow_blur = 1.5
	add_child(spot)
	var wx := Vector3(um - HALF, v1 - 1.0, -HALF + bk - 2.5)
	spot.look_at_from_position(wx, Vector3(um - HALF, 0.0, -9.0), Vector3.UP)


# ------------------------------------------------------------------ bookshelf alcove
func _build_alcove(w: Node3D) -> void:
	var u0 := ALC_U.x
	var u1 := ALC_U.y
	var v0 := ALC_V.x
	var v1 := ALC_V.y
	var um := (u0 + u1) * 0.5
	var bk := -ALC_D
	# recess shell (bump-out behind the slab) and linings
	_wb(w, u0 - 0.6, u1 + 0.6, v0 - 0.6, v1 + 0.6, bk - 0.4, bk, m_bead)
	_wb(w, u0 - 0.6, u0, v0 - 0.6, v1 + 0.6, bk, -WALL_T, m_niche)
	_wb(w, u1, u1 + 0.6, v0 - 0.6, v1 + 0.6, bk, -WALL_T, m_niche)
	_wb(w, u0, u1, v1, v1 + 0.6, bk, -WALL_T, m_niche)
	_wb(w, u0, u0 + 0.1, v0, v1, -WALL_T, 0.0, m_niche)
	_wb(w, u1 - 0.1, u1, v0, v1, -WALL_T, 0.0, m_niche)
	_wb(w, u0, u1, v1 - 0.1, v1, -WALL_T, 0.0, m_niche)
	# beadboard on the back of the recess
	var bu := u0 + 0.5
	while bu < u1 - 0.3:
		_wb(w, bu - 0.05, bu + 0.05, v0, v1, bk, bk + 0.06, m_trim, false)
		bu += 0.8
	# bottom ledge + staggered shelves (all walkable)
	_wb(w, u0 - 0.3, u1 + 0.3, v0 - 0.4, v0 + 0.1, bk, 0.9, m_trim)
	for s in SHELVES:
		var top: float = s[0]
		var a: float = s[1]
		var b: float = s[2]
		_wb(w, a, b, top - 0.25, top, bk, 0.7, m_trim)
		_wb(w, a, b, top - 0.4, top - 0.25, 0.45, 0.7, m_frame, false)
		var free_u := b - 0.3 if a <= u0 + 0.01 else a + 0.3
		_wb(w, free_u - 0.12, free_u + 0.12, top - 1.0, top - 0.25, bk, bk + 0.7, m_gold, false)
	# casing, pediment and keystone
	_wb(w, u0 - 0.9, u0, v0 - 0.4, v1 + 0.9, 0.0, 0.4, m_trim)
	_wb(w, u1, u1 + 0.9, v0 - 0.4, v1 + 0.9, 0.0, 0.4, m_trim)
	_wb(w, u0 - 1.1, u1 + 1.1, v1, v1 + 0.9, 0.0, 0.5, m_trim, false)
	_wb(w, u0 - 1.3, u1 + 1.3, v1 + 0.9, v1 + 1.15, 0.0, 0.72, m_trim, false)
	_wb(w, um - 0.55, um + 0.55, v1 - 0.25, v1 + 1.35, 0.0, 0.78, m_frame, false)
	# warm lamp tucked in the recess so the shelves throw real shadows
	_wb(w, um - 0.4, um + 0.4, v1 - 0.25, v1 - 0.1, bk, bk + 0.9, m_gold, false)
	var g := MeshInstance3D.new()
	var gm := SphereMesh.new()
	gm.radius = 0.28
	gm.height = 0.56
	g.mesh = gm
	g.material_override = m_glow
	g.position = Vector3(um, v1 - 0.55, bk + 0.75)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.add_child(g)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.76, 0.5)
	l.light_energy = 2.2
	l.omni_range = 9.0
	l.shadow_enabled = true
	l.position = Vector3(um, v1 - 1.0, bk + 1.1)
	w.add_child(l)
