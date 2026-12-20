extends RefCounted
## Level 2 — Dream Island. A floating caldera of violet cliffs with frosted pink tops,
## a sky-blue dream lake in the middle, an arched rope bridge, stepped crags and a tall
## summit crowned by the spiral Dream Door (after the concept art).
##
## Layout (top view, -Z is "back", Pip starts front-left):
##
##           G pillar(11) ~ M3 cloud ~ P3 rock(12)   D summit(15) + Door
##   F pale plateau(6)            LAKE               E ledge(10.5) / M2 lift
##        S1 crag(4.5)        islet(0) <- M1         C plateau(5.5)
##   Q <- M4  A start(3)  ==== bridge ====  B(3)  S2 crag(4.3)
##
## Sheep: islet (lake crossing), G pillar (bouncy cloud on F), P3 (sky clouds).

const CLIFF := preload("res://shaders/cliff.gdshader")
const WATER := preload("res://shaders/dream_water.gdshader")
const MOON := preload("res://shaders/crescent_moon.gdshader")
const Mover := preload("res://scripts/mover.gd")
const DreamDoor := preload("res://scripts/dream_door.gd")

const WATER_Y := -1.0
const BOTTOM := -8.0
const KILL_Y := -14.0
const SPAWN := Vector3(-10.0, 3.1, 17.0)
const SPAWN_YAW := -0.6

# [x, z, radius] lobes; each plateau is a cluster of wobbly columns sharing one top height.
const A_LOBES := [[-12.0, 13.0, 6.5], [-7.0, 15.0, 4.5], [-6.5, 10.5, 3.5], [-15.0, 7.5, 4.5], [-11.0, 6.5, 3.5]]
const B_LOBES := [[12.0, 13.0, 6.5], [7.0, 15.0, 4.5], [6.5, 10.5, 3.5], [15.0, 7.5, 4.5], [11.0, 6.5, 3.5]]
const C_LOBES := [[15.0, -2.0, 5.5], [11.0, -5.0, 3.5], [17.0, 3.0, 3.5]]
const D_LOBES := [[16.0, -18.0, 5.0], [19.0, -14.0, 3.0], [12.5, -20.5, 3.0]]
const F_LOBES := [[-15.0, -6.0, 6.5], [-10.5, -12.0, 5.0], [-16.0, 1.5, 4.5], [-9.0, -4.0, 3.5]]
const G_LOBES := [[-3.0, -13.5, 2.6]]
const ISLET_LOBES := [[4.0, -3.0, 2.2], [6.3, -4.6, 1.6]]
const TERRACE_LOBES := [[0.0, 15.0, 4.5]]
const LAKE_LOBES := [[0.0, -3.0, 9.0], [-3.0, -10.0, 5.0], [5.0, -11.0, 5.0], [0.0, 8.0, 5.0]]

var main
var root: Node3D
var door
var _seed := 3

var m_magenta: ShaderMaterial
var m_pale: ShaderMaterial
var m_summit: ShaderMaterial
var m_terrace: ShaderMaterial
var m_grey: ShaderMaterial
var m_water: ShaderMaterial
var m_bouncy: StandardMaterial3D
var m_wood: StandardMaterial3D
var m_wood_dark: StandardMaterial3D
var m_gold: StandardMaterial3D
var m_rope: StandardMaterial3D
var m_orb: StandardMaterial3D


func build(m) -> void:
	main = m
	root = Node3D.new()
	root.name = "DreamIsland"
	main.add_child(root)
	_make_materials()
	_build_terrain()
	_build_bridge(Vector3(-4.6, 3.0, 13.0), Vector3(4.6, 3.0, 13.0), 2.6, 1.0)
	_build_lake()
	_build_decor()
	_build_sky()
	_build_gameplay()


# ------------------------------------------------------------------ materials
func _cliff_mat(grass: Color, grass_hi: Color, rock: Color, rock_dark: Color, drip := 0.45) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = CLIFF
	sm.set_shader_parameter("grass_color", grass)
	sm.set_shader_parameter("grass_light", grass_hi)
	sm.set_shader_parameter("rock_color", rock)
	sm.set_shader_parameter("rock_dark", rock_dark)
	sm.set_shader_parameter("drip", drip)
	return sm


func _std(c: Color, rough := 0.9, emit := 0.0, metal := 0.0) -> StandardMaterial3D:
	var mt := StandardMaterial3D.new()
	mt.albedo_color = c
	mt.roughness = rough
	mt.metallic = metal
	if emit > 0.0:
		mt.emission_enabled = true
		mt.emission = c
		mt.emission_energy_multiplier = emit
	return mt


func _make_materials() -> void:
	m_magenta = _cliff_mat(Color(0.72, 0.38, 0.84), Color(0.84, 0.52, 0.93), Color(0.36, 0.27, 0.42), Color(0.16, 0.11, 0.21))
	m_pale = _cliff_mat(Color(0.95, 0.8, 0.97), Color(1.0, 0.9, 1.0), Color(0.6, 0.5, 0.66), Color(0.3, 0.23, 0.35), 0.35)
	m_summit = _cliff_mat(Color(0.56, 0.2, 0.68), Color(0.68, 0.3, 0.8), Color(0.36, 0.19, 0.46), Color(0.15, 0.07, 0.2), 0.5)
	m_terrace = _cliff_mat(Color(0.92, 0.66, 0.96), Color(0.98, 0.78, 1.0), Color(0.55, 0.43, 0.6), Color(0.27, 0.2, 0.32), 0.3)
	m_grey = _cliff_mat(Color(0.62, 0.52, 0.7), Color(0.72, 0.62, 0.8), Color(0.5, 0.42, 0.58), Color(0.25, 0.2, 0.3), 0.25)
	m_water = ShaderMaterial.new()
	m_water.shader = WATER
	m_bouncy = _std(Color(1.0, 0.86, 0.96), 1.0, 0.35)
	m_bouncy.emission = Color(1.0, 0.6, 0.85)
	m_wood = _std(Color(0.66, 0.4, 0.2), 0.85)
	m_wood_dark = _std(Color(0.48, 0.28, 0.14), 0.9)
	m_gold = _std(Color(1.0, 0.8, 0.38), 0.3, 0.25, 0.6)
	m_rope = _std(Color(0.86, 0.72, 0.5), 1.0)
	m_orb = _std(Color(0.55, 0.9, 1.0), 0.4, 2.5)


# ------------------------------------------------------------------ meshes
## Wobbly cliff column: top cap at y=0, walls down to -h, then a jagged spike underneath.
## UV.x = arc length, UV.y = depth below the top (read by cliff.gdshader).
func _column_mesh(r: float, h: float, wobble := 1.0, taper := 0.78, spike := 0.55) -> ArrayMesh:
	_seed += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed * 7919
	var s1 := rng.randf() * TAU
	var s2 := rng.randf() * TAU
	var s3 := rng.randf() * TAU
	var segs := clampi(int(r * 7.0), 18, 72)
	var rings: Array
	if h < 2.5:
		rings = [[0.0, 1.0], [h * 0.55, 0.96], [h, taper]]
	else:
		rings = [[0.0, 1.0], [0.5, 1.0], [h * 0.4, 0.97], [h * 0.75, 0.9], [h, taper]]
	var last := rings.size() - 1
	# ring vertex positions [ring][seg]
	var pts: Array = []
	for k in rings.size():
		var row: Array = []
		for i in segs + 1:
			var a := TAU * i / segs
			var br := r * (1.0 + wobble * (0.06 * sin(3.0 * a + s1) + 0.04 * sin(7.0 * a + s2) + 0.025 * sin(13.0 * a + s3)))
			var rr: float = br * float(rings[k][1])
			if k >= 2:
				rr *= 1.0 + 0.05 * sin(a * 5.0 + k * 1.9 + s2)
			var d: float = rings[k][0]
			if k == last:
				d += 0.35 * sin(a * 6.0 + s3) * minf(h * 0.1, 1.0)
			row.append(Vector3(cos(a) * rr, -d, sin(a) * rr))
		pts.append(row)
	var tip := Vector3(rng.randf_range(-0.15, 0.15) * r, -(h + r * spike), rng.randf_range(-0.15, 0.15) * r)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# top cap (clockwise seen from above = front face up)
	for i in segs:
		for v in [Vector3.ZERO, pts[0][i], pts[0][i + 1]]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(0.0, -1.0))
			st.add_vertex(v)
	# walls
	for k in last:
		for i in segs:
			var u0: Vector3 = pts[k][i]
			var u1: Vector3 = pts[k][i + 1]
			var l0: Vector3 = pts[k + 1][i]
			var l1: Vector3 = pts[k + 1][i + 1]
			var a0 := TAU * i / segs
			var a1 := TAU * (i + 1) / segs
			var quad := [[u0, a0], [l0, a0], [u1, a1], [u1, a1], [l0, a0], [l1, a1]]
			for q in quad:
				var p: Vector3 = q[0]
				var a: float = q[1]
				var up: Vector3 = pts[k][i] if a == a0 else pts[k][i + 1]
				var lo: Vector3 = pts[k + 1][i] if a == a0 else pts[k + 1][i + 1]
				var dr := Vector2(up.x, up.z).length() - Vector2(lo.x, lo.z).length()
				var dd := up.y - lo.y
				st.set_normal(Vector3(cos(a) * dd, -dr, sin(a) * dd).normalized())
				st.set_uv(Vector2(a * r, -p.y))
				st.add_vertex(p)
	# underside spike
	for i in segs:
		var a0 := TAU * i / segs
		var a1 := TAU * (i + 1) / segs
		for q in [[pts[last][i], a0], [tip, (a0 + a1) * 0.5], [pts[last][i + 1], a1]]:
			var p: Vector3 = q[0]
			var a: float = q[1]
			var ring_p: Vector3 = pts[last][i]
			var rr: float = Vector2(ring_p.x, ring_p.z).length()
			var dd: float = ring_p.y - tip.y
			st.set_normal(Vector3(cos(a) * dd, -rr, sin(a) * dd).normalized())
			st.set_uv(Vector2(a * r, -p.y))
			st.add_vertex(p)
	return st.commit()


func _column(pos: Vector3, r: float, h: float, mat: Material, collide := true, wobble := 1.0, taper := 0.78, spike := 0.55) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _column_mesh(r, h, wobble, taper, spike)
	mi.material_override = mat
	mi.position = pos
	root.add_child(mi)
	if collide:
		mi.create_trimesh_collision()
	return mi


func _plateau(lobes: Array, top: float, mat: Material, bottom := BOTTOM) -> void:
	for l in lobes:
		_column(Vector3(l[0], top, l[1]), l[2], top - bottom, mat)


## Floating rock island (shallow column with a long spike underneath).
func _float_rock(pos: Vector3, r: float, h: float, mat: Material) -> void:
	_column(pos, r, h, mat, true, 0.8, 0.7, 1.1)
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.22
	sm.height = 0.44
	orb.mesh = sm
	orb.material_override = m_orb
	orb.position = pos + Vector3(0, -(h + r * 1.1) - 0.35, 0)
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(orb)


func _segment(p0: Vector3, p1: Vector3, radius: float, mat: Material) -> void:
	var d := p1 - p0
	var ln := d.length()
	if ln < 0.001:
		return
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = ln
	cm.radial_segments = 6
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.basis = Basis(Quaternion(Vector3.UP, d / ln))
	mi.position = (p0 + p1) * 0.5
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


func _tint(n: Node, mat: Material) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).material_override = mat
	for c in n.get_children():
		_tint(c, mat)


func _in_lobes(lobes: Array, x: float, z: float, margin: float) -> bool:
	for l in lobes:
		if Vector2(x - l[0], z - l[1]).length() < l[2] - margin:
			return true
	return false


# ------------------------------------------------------------------ terrain
func _build_terrain() -> void:
	_plateau(A_LOBES, 3.0, m_magenta)
	_plateau(B_LOBES, 3.0, m_magenta)
	_plateau(C_LOBES, 5.5, m_magenta)
	_plateau(D_LOBES, 15.0, m_summit)
	_plateau(F_LOBES, 6.0, m_pale)
	_plateau(G_LOBES, 11.0, m_pale)
	_plateau(ISLET_LOBES, 0.0, m_grey)
	_plateau(TERRACE_LOBES, -1.5, m_terrace)
	_plateau(LAKE_LOBES, -1.5, m_terrace)
	# stepped crags linking the tiers
	_column(Vector3(-11.2, 4.5, 3.8), 1.5, 4.5 - BOTTOM, m_pale)      # A -> F
	_column(Vector3(13.3, 4.3, 4.0), 1.4, 4.3 - BOTTOM, m_magenta)    # B -> C
	# ledge jutting out of the summit cliff (top of the lift)
	_column(Vector3(13.0, 10.5, -13.5), 1.5, 2.2, m_summit, true, 0.7, 0.6, 1.2)
	# sheep #3's floating rock and the bonus island off the left edge
	_float_rock(Vector3(7.0, 12.0, -15.5), 1.9, 1.4, m_pale)
	_float_rock(Vector3(-28.0, 3.0, 12.0), 2.2, 1.8, m_magenta)


func _build_bridge(a: Vector3, b: Vector3, width: float, arch: float) -> void:
	var n := 18
	var deck := func(t: float) -> Vector3: return a.lerp(b, t) + Vector3.UP * arch * sin(PI * t)
	var hw := width * 0.5
	for i in n:
		var p0: Vector3 = deck.call(float(i) / n)
		var p1: Vector3 = deck.call(float(i + 1) / n)
		var mid := (p0 + p1) * 0.5
		var slope := atan2(p1.y - p0.y, p1.x - p0.x)
		var ln := (p1 - p0).length()
		var basis := Basis(Vector3.BACK, slope)
		var plank := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(ln - 0.05, 0.16, width - (0.0 if i % 2 == 0 else 0.15))
		plank.mesh = bm
		plank.material_override = m_wood if i % 3 != 1 else m_wood_dark
		plank.transform = Transform3D(basis, mid - basis.y * 0.08)
		root.add_child(plank)
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(ln + 0.04, 0.16, width)
		cs.shape = bs
		sb.add_child(cs)
		sb.transform = Transform3D(basis, mid - basis.y * 0.08)
		root.add_child(sb)
		# stringers under the planks
		for sz in [-hw + 0.12, hw - 0.12]:
			_segment(p0 + Vector3(0, -0.25, sz), p1 + Vector3(0, -0.25, sz), 0.09, m_wood_dark)
		# invisible railing (layer 4: blocks Pip but not the camera spring arm)
		for sz in [-hw - 0.05, hw + 0.05]:
			var rb := StaticBody3D.new()
			rb.collision_layer = 8
			rb.collision_mask = 0
			var rcs := CollisionShape3D.new()
			var rbs := BoxShape3D.new()
			rbs.size = Vector3(ln + 0.1, 1.4, 0.1)
			rcs.shape = rbs
			rb.add_child(rcs)
			rb.transform = Transform3D(basis, mid + Vector3(0, 0.7, sz))
			root.add_child(rb)
	# golden posts at the ends and middle, with rope railings that sag between them
	var posts := [0.0, 0.5, 1.0]
	for t: float in posts:
		for sz in [-hw, hw]:
			var base: Vector3 = deck.call(t) + Vector3(0, 0, sz)
			var post := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.09
			cm.bottom_radius = 0.12
			cm.height = 1.25
			post.mesh = cm
			post.material_override = m_gold
			post.position = base + Vector3(0, 0.55, 0)
			root.add_child(post)
			var knob := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.17
			sm.height = 0.34
			knob.mesh = sm
			knob.material_override = m_gold
			knob.position = base + Vector3(0, 1.22, 0)
			root.add_child(knob)
	var samples := 28
	for sz in [-hw, hw]:
		for rope_h in [1.05, 0.6]:
			var prev := Vector3.ZERO
			for i in samples + 1:
				var t := float(i) / samples
				var sag := 0.22 * sin(fmod(t, 0.5) / 0.5 * PI)
				var p: Vector3 = deck.call(t) + Vector3(0, rope_h - sag, sz)
				if i > 0:
					_segment(prev, p, 0.035, m_rope)
				prev = p


func _build_lake() -> void:
	var water := Area3D.new()
	water.collision_layer = 0
	water.collision_mask = 2
	for l in LAKE_LOBES:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = l[2] * 0.95
		cm.bottom_radius = l[2] * 0.95
		cm.height = 0.1
		cm.radial_segments = 64
		cm.rings = 1
		mi.mesh = cm
		mi.material_override = m_water
		mi.position = Vector3(l[0], WATER_Y - 0.05, l[1])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = l[2] * 0.95
		cy.height = 1.4
		cs.shape = cy
		cs.position = Vector3(l[0], WATER_Y - 0.8, l[1])
		water.add_child(cs)
	root.add_child(water)
	water.body_entered.connect(main._on_water)
	# glints drifting over the water
	var glint := CPUParticles3D.new()
	var gm := SphereMesh.new()
	gm.radius = 0.05
	gm.height = 0.1
	var gmat := StandardMaterial3D.new()
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.albedo_color = Color(0.85, 0.97, 1.0) * 1.8
	gm.material = gmat
	glint.mesh = gm
	glint.amount = 40
	glint.lifetime = 3.0
	glint.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	glint.emission_box_extents = Vector3(8.0, 0.1, 9.0)
	glint.position = Vector3(0, WATER_Y + 0.15, -3.0)
	glint.gravity = Vector3(0, 0.12, 0)
	glint.initial_velocity_max = 0.1
	root.add_child(glint)


# ------------------------------------------------------------------ decor
func _scatter_on(lobes: Array, top: float, count: int, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	var tries := 0
	while out.size() < count and tries < count * 20:
		tries += 1
		var l: Array = lobes[rng.randi() % lobes.size()]
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * (float(l[2]) - 1.0)
		var x: float = l[0] + cos(a) * d
		var z: float = l[1] + sin(a) * d
		out.append(Vector3(x, top, z))
	return out


func _build_decor() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	# glowing dream-buds sprinkled over the plateau tops
	var bud := SphereMesh.new()
	bud.radius = 0.09
	bud.height = 0.18
	bud.radial_segments = 8
	bud.rings = 4
	var bud_mat := StandardMaterial3D.new()
	bud_mat.vertex_color_use_as_albedo = true
	bud_mat.emission_enabled = true
	bud_mat.emission = Color(1.0, 0.8, 0.95)
	bud_mat.emission_energy_multiplier = 0.6
	var xf: Array = []
	var cols: Array = []
	var palette := [Color(1.0, 0.85, 0.45), Color(1.0, 0.7, 0.9), Color(0.75, 0.9, 1.0), Color(1.0, 1.0, 1.0)]
	for grp in [[A_LOBES, 3.0, 50], [B_LOBES, 3.0, 50], [C_LOBES, 5.5, 30], [F_LOBES, 6.0, 55], [D_LOBES, 15.0, 25]]:
		for p: Vector3 in _scatter_on(grp[0], grp[1], grp[2], rng):
			for k in 3:
				var o := Vector3(rng.randf_range(-0.3, 0.3), 0.06, rng.randf_range(-0.3, 0.3))
				xf.append(Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.6, 1.3)), p + o))
				cols.append(palette[rng.randi() % palette.size()])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = bud
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		mm.set_instance_color(i, cols[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = bud_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)

	# little resting clouds and smooth boulders on the tops (as in the drawing)
	var resting := [Vector3(-16.5, 3.0, 11.0), Vector3(-18.0, 6.0, -6.5), Vector3(-12.0, 6.0, 0.0),
		Vector3(15.5, 3.0, 11.5), Vector3(17.5, 5.5, -4.0), Vector3(-7.5, 3.0, 17.5)]
	for p: Vector3 in resting:
		main.place("cloud", p + Vector3(0, 0.25, 0), rng.randf() * TAU, rng.randf_range(0.45, 0.7), false)
	var boulder := SphereMesh.new()
	boulder.radius = 0.7
	boulder.height = 1.4
	for p: Vector3 in [Vector3(2.6, -1.0, 1.5), Vector3(-6.0, 3.0, 8.0), Vector3(9.0, 3.0, 8.0), Vector3(-17.0, 6.0, -10.0), Vector3(18.0, 15.0, -19.0)]:
		var bmi := MeshInstance3D.new()
		bmi.mesh = boulder
		bmi.material_override = _std(Color(0.55, 0.45, 0.65), 0.95)
		bmi.position = p + Vector3(0, 0.15, 0)
		bmi.scale = Vector3(rng.randf_range(0.9, 1.3), rng.randf_range(0.5, 0.7), rng.randf_range(0.9, 1.3))
		root.add_child(bmi)

	# soft cloud skirt hugging the underside of the island
	for i in 30:
		var a := TAU * i / 30.0 + rng.randf_range(-0.1, 0.1)
		var r := rng.randf_range(17.0, 25.0)
		var p := Vector3(cos(a) * r + 1.0, rng.randf_range(-10.5, -7.0), sin(a) * r - 2.0)
		var c: Node3D = main.place("cloud", p, rng.randf() * TAU, rng.randf_range(3.5, 6.0), false)
		c.scale.y *= 0.7
	for i in 10:
		main.place("cloud", Vector3(rng.randf_range(-12, 12), rng.randf_range(-13.0, -10.0), rng.randf_range(-14, 12)), rng.randf() * TAU, rng.randf_range(5.0, 8.0), false)


func _build_sky() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	# the crescent moon from the drawing, watching over the island
	var moon := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(70, 70)
	moon.mesh = qm
	var mm := ShaderMaterial.new()
	mm.shader = MOON
	moon.material_override = mm
	moon.position = Vector3(-150.0, 105.0, -175.0)
	moon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(moon)
	# sea of clouds far below and lazy clouds drifting at eye level
	for i in 34:
		var a := rng.randf() * TAU
		var r := rng.randf_range(40.0, 110.0)
		var d: Node3D = main.place("cloud", Vector3(cos(a) * r, rng.randf_range(-36.0, -18.0), sin(a) * r), rng.randf() * TAU, rng.randf_range(6.0, 12.0), false)
		d.rotation.x = rng.randf_range(-0.1, 0.1)
	for i in 16:
		var a := rng.randf() * TAU
		var r := rng.randf_range(42.0, 75.0)
		main.place("cloud", Vector3(cos(a) * r, rng.randf_range(6.0, 34.0), sin(a) * r), rng.randf() * TAU, rng.randf_range(2.5, 5.0), false)
	# drifting dream motes
	var motes := CPUParticles3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.12
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(1.0, 0.9, 0.7) * 1.6
	sm.material = smat
	motes.mesh = sm
	motes.amount = 90
	motes.lifetime = 7.0
	motes.preprocess = 7.0
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(28.0, 9.0, 26.0)
	motes.position = Vector3(1.0, 8.0, -2.0)
	motes.gravity = Vector3(0, 0.15, 0)
	motes.initial_velocity_max = 0.3
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0))
	curve.add_point(Vector2(0.3, 1))
	curve.add_point(Vector2(1, 0))
	motes.scale_amount_curve = curve
	root.add_child(motes)


# ------------------------------------------------------------------ gameplay pieces
func _bounce_cloud(pos: Vector3, power: float, s := 1.0) -> void:
	var v: Node3D = main.place("cloud", pos + Vector3(0, 0.3 * s, 0), randf() * TAU, s * 1.05, false)
	_tint(v, m_bouncy)
	var b = main.bouncer(pos + Vector3(0, 0.55 * s, 0), Vector3(2.5 * s, 0.8, 2.5 * s), power, v)
	b.puff_color = Color(1.0, 0.8, 0.95)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.85)
	l.light_energy = 1.0
	l.omni_range = 3.5
	l.position = pos + Vector3(0, 1.3, 0)
	root.add_child(l)
	# idle breathing bob so they read as "springy"
	var tw := v.create_tween().set_loops()
	var y0 := v.position.y
	tw.tween_property(v, "position:y", y0 + 0.12, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(v, "position:y", y0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Floating rock raft that glides along an eased sine path (carries Pip).
func _moving_rock(origin: Vector3, offset: Vector3, period: float, r: float, phase := -1.0) -> void:
	var body = Mover.new()
	body.position = origin
	body.offset = offset
	body.period = period
	body.phase = phase if phase >= 0.0 else randf() * period
	var mi := MeshInstance3D.new()
	mi.mesh = _column_mesh(r, 0.9, 0.5, 0.7, 0.9)
	mi.material_override = m_magenta
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = r * 0.97
	cy.height = 0.9
	cs.shape = cy
	cs.position.y = -0.45
	body.add_child(cs)
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.25
	sm.height = 0.5
	orb.mesh = sm
	orb.material_override = m_orb
	orb.position.y = -(0.9 + r * 0.9) - 0.35
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(orb)
	var l := OmniLight3D.new()
	l.light_color = Color(0.55, 0.9, 1.0)
	l.light_energy = 0.8
	l.omni_range = 3.0
	l.position.y = orb.position.y
	body.add_child(l)
	root.add_child(body)


func _build_gameplay() -> void:
	# --- A: the start plateau (front-left)
	main.star_arc(Vector3(-14.5, 3.0, 11.5), Vector3(-9.0, 3.0, 11.5), 0.6, 4)
	_bounce_cloud(Vector3(-15.0, 3.0, 14.5), 15.0)
	main.star_line(Vector3(-15.0, 6.0, 14.5), Vector3(-15.0, 9.0, 14.5), 3)
	main.alarm(Vector3(-14.0, 3.0, 9.0), Vector3(-9.0, 3.0, 9.5), 1.5)

	# bonus island off the left edge, ferried by a gliding rock
	_moving_rock(Vector3(-22.3, 3.0, 12.0), Vector3(1.8, 0, 0), 5.0, 1.5)
	main.star_line(Vector3(-20.5, 3.6, 12.0), Vector3(-24.0, 3.6, 12.0), 2)
	for i in 5:
		var a := TAU * i / 5.0
		main.star(Vector3(-28.0 + cos(a) * 1.3, 3.0, 12.0 + sin(a) * 1.3))
	_bounce_cloud(Vector3(-28.0, 3.0, 12.0), 16.0, 0.8)
	main.star_line(Vector3(-28.0, 7.0, 12.0), Vector3(-28.0, 9.5, 12.0), 2)

	# --- the arched rope bridge to B (with a Nightcap Puff on guard)
	main.star_arc(Vector3(-3.0, 3.3, 13.0), Vector3(3.0, 3.3, 13.0), 1.1, 5)
	main.shadow_puff(Vector3(-2.8, 3.55, 13.0), Vector3(2.8, 3.55, 13.0), 1.3)
	# under the bridge: a little terrace with a recovery cloud
	main.star_line(Vector3(-2.0, -1.5, 15.0), Vector3(2.0, -1.5, 15.0), 3)
	main.coffee(Vector3(-2.5, -1.5, 16.5), Vector3(2.5, -1.5, 16.5), 1.4)
	_bounce_cloud(Vector3(0.0, -1.5, 18.2), 19.0, 0.9)

	# --- B: front-right plateau, stepped crag up to C
	main.checkpoint(Vector3(10.0, 3.0, 16.5))
	main.coffee(Vector3(8.5, 3.0, 11.0), Vector3(14.0, 3.0, 15.0), 1.7)
	main.star_line(Vector3(9.0, 3.0, 8.0), Vector3(12.0, 3.0, 6.0), 3)
	main.star(Vector3(13.3, 4.3, 4.0))
	main.star_arc(Vector3(14.5, 5.5, 1.5), Vector3(16.0, 5.5, -1.5), 0.5, 3)

	# --- C: right plateau above the lake
	main.checkpoint(Vector3(17.0, 5.5, 1.0))
	main.shadow_puff(Vector3(12.0, 5.5, -4.5), Vector3(17.5, 5.5, -2.5), 1.5)
	main.star_line(Vector3(12.5, 5.5, -6.0), Vector3(12.0, 5.5, -8.0), 2)

	# lift up the summit cliff to the jutting ledge, then a bouncy cloud to the top
	_moving_rock(Vector3(12.0, 8.0, -10.3), Vector3(0, 2.5, 0), 7.0, 1.5, 7.0 * 0.75)
	main.star_line(Vector3(12.0, 7.0, -10.3), Vector3(12.0, 10.0, -10.3), 3)
	_bounce_cloud(Vector3(13.0, 10.5, -13.5), 18.0, 0.85)
	main.star_line(Vector3(13.3, 13.5, -14.2), Vector3(14.0, 16.0, -15.2), 3)

	# --- D: the summit and the Dream Door
	main.coffee(Vector3(14.0, 15.0, -16.5), Vector3(18.5, 15.0, -14.5), 1.6)
	for i in 6:
		var a := TAU * i / 6.0
		main.star(Vector3(16.0 + cos(a) * 2.4, 15.0, -17.5 + sin(a) * 2.4))
	door = DreamDoor.new()
	door.position = Vector3(17.5, 15.0, -20.8)
	door.rotation.y = -0.57
	main.add_child(door)
	# cloud stuck to the summit's face (an alternate hop up from sheep #3's rock)
	main.cloud(Vector3(10.6, 12.6, -17.6), 1.0)
	main.star(Vector3(10.6, 13.1, -17.6))

	# --- lake crossing: cloud -> gliding rock -> islet (Sheep #1)
	main.cloud(Vector3(-3.5, 1.8, 5.5), 1.3)
	main.star(Vector3(-3.5, 2.45, 5.5))
	_moving_rock(Vector3(0.19, 1.0, 1.33), Vector3(0.78, 0, -0.88), 4.5, 1.4)
	main.star_arc(Vector3(-1.2, 1.4, 3.0), Vector3(1.6, 0.9, 0.0), 0.8, 3)
	main.sheep_at(Vector3(3.6, 0.0, -2.4))
	main.checkpoint(Vector3(3.0, 0.0, -4.0))
	_bounce_cloud(Vector3(6.4, 0.0, -4.7), 18.0, 0.8)
	main.star_line(Vector3(6.6, 4.0, -4.8), Vector3(7.2, 6.5, -5.0), 2)

	# --- F: the pale back-left plateau, via the crag
	main.star(Vector3(-11.2, 4.5, 3.8))
	main.checkpoint(Vector3(-15.0, 6.0, -1.5))
	main.alarm(Vector3(-18.0, 6.0, -9.0), Vector3(-12.0, 6.0, -7.0), 1.5)
	main.shadow_puff(Vector3(-13.0, 6.0, -12.0), Vector3(-9.5, 6.0, -8.5), 1.3)
	main.star_line(Vector3(-17.5, 6.0, -3.0), Vector3(-17.5, 6.0, -7.0), 3)
	main.star_arc(Vector3(-10.0, 6.0, -4.0), Vector3(-10.5, 6.0, -8.0), 0.5, 3)
	_bounce_cloud(Vector3(-8.0, 6.0, -13.5), 17.0, 0.9)
	main.star_line(Vector3(-7.5, 9.0, -13.5), Vector3(-5.5, 11.5, -13.5), 3)

	# --- G: the standing pillar (Sheep #2)
	main.sheep_at(Vector3(-2.6, 11.0, -13.0))
	main.checkpoint(Vector3(-4.0, 11.0, -14.6))

	# --- sky route east: drifting cloud -> floating rock (Sheep #3) -> summit ledge
	main.cloud(Vector3(3.5, 10.4, -14.5), 1.4, Vector3(1.5, 0, 0), 5.0)
	main.star_arc(Vector3(0.5, 11.5, -14.0), Vector3(6.0, 12.5, -15.0), 1.0, 4)
	main.sheep_at(Vector3(7.0, 12.0, -15.5))
	main.star_arc(Vector3(8.8, 12.5, -15.0), Vector3(11.5, 11.0, -14.0), 1.0, 3)
