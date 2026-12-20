extends "res://scripts/dream_island.gd"
## Level 3 — Starlight Spires. A loose chain of floating islands that climbs from a low
## starting meadow, over a rope bridge, through drifting clouds and up a sky ladder to a
## golden summit where the Dream Door waits. Same pieces as Dream Island, but with
## wider gaps, more moving platforms and busier patrols.
##
## Layout (top view, -Z is "back", Pip starts at the front):
##
##              E summit(18) + Door      F3 rock(13, Sheep 3) ~ clouds ~
##          L ledge(15) <- lift M2           D plateau(10)   <- M3 ~ F2 rock(8.5, Sheep 2)
##   P1 pillar(12, Sheep 1)    B plateau(6) ===== bridge ===== C plateau(6) -> crag(8) -> D
##                          M1 raft / R2 / R1 stepping rocks
##   bonus rock <- M0      A start meadow(3)

const S_SPAWN := Vector3(0.0, 3.1, 25.0)
const S_SPAWN_YAW := 0.0
const S_KILL_Y := -12.0

const SA_LOBES := [[0.0, 22.0, 5.5], [-5.0, 24.0, 4.0], [5.0, 24.0, 4.0], [0.0, 27.0, 3.5]]
const SB_LOBES := [[-2.0, -3.0, 5.0], [3.0, -5.0, 4.0], [-6.0, -6.0, 3.5], [0.0, -8.0, 3.5]]
const SC_LOBES := [[20.0, -5.0, 4.5], [22.0, -10.0, 3.5], [19.0, -1.0, 3.0]]
const SD_LOBES := [[14.0, -20.0, 4.5], [18.0, -23.0, 3.0]]
const SE_LOBES := [[-4.0, -28.0, 5.0], [-8.0, -24.0, 3.0], [0.0, -31.5, 3.0]]
const SP1_LOBES := [[-11.0, -2.0, 2.3]]


func build(m) -> void:
	main = m
	root = Node3D.new()
	root.name = "StarlightSpires"
	main.add_child(root)
	_seed = 40
	_make_materials()
	_build_terrain()
	_build_bridge(Vector3(6.0, 6.0, -5.0), Vector3(16.3, 6.0, -5.0), 2.6, 1.0)
	_build_decor()
	_build_sky()
	_build_gameplay()


# ------------------------------------------------------------------ materials
func _make_materials() -> void:
	super._make_materials()
	# periwinkle islands with frosted tops, mint-frost pillars and a golden summit
	m_magenta = _cliff_mat(Color(0.4, 0.4, 0.88), Color(0.52, 0.52, 0.97), Color(0.25, 0.25, 0.46), Color(0.1, 0.09, 0.21))
	m_pale = _cliff_mat(Color(0.5, 0.85, 0.85), Color(0.62, 0.94, 0.92), Color(0.42, 0.48, 0.66), Color(0.2, 0.22, 0.34), 0.35)
	m_summit = _cliff_mat(Color(0.98, 0.78, 0.5), Color(1.0, 0.88, 0.62), Color(0.4, 0.26, 0.46), Color(0.16, 0.09, 0.22), 0.5)
	m_grey = _cliff_mat(Color(0.66, 0.62, 0.9), Color(0.76, 0.72, 0.98), Color(0.42, 0.38, 0.6), Color(0.2, 0.17, 0.3), 0.3)
	m_orb = _std(Color(1.0, 0.85, 0.5), 0.4, 2.5)


# ------------------------------------------------------------------ terrain
func _build_terrain() -> void:
	_plateau(SA_LOBES, 3.0, m_magenta, -5.0)
	_plateau(SB_LOBES, 6.0, m_magenta, -3.0)
	_plateau(SC_LOBES, 6.0, m_magenta, -3.0)
	_plateau(SD_LOBES, 10.0, m_grey, 1.0)
	_plateau(SE_LOBES, 18.0, m_summit, 7.0)
	_plateau(SP1_LOBES, 12.0, m_pale, 0.0)
	# stepping rocks from the meadow toward B
	_float_rock(Vector3(0.0, 3.6, 13.0), 1.6, 1.3, m_pale)
	_float_rock(Vector3(3.5, 4.4, 8.8), 1.4, 1.2, m_pale)
	# crag from C up to D
	_column(Vector3(19.0, 8.0, -14.5), 1.4, 4.0, m_pale, true, 0.7, 0.65, 1.0)
	# sheep rocks, sky-ladder ledge and the bonus rock
	_float_rock(Vector3(29.0, 8.5, -18.0), 1.9, 1.5, m_terrace)
	_float_rock(Vector3(11.0, 13.0, -33.5), 1.9, 1.5, m_terrace)
	_column(Vector3(3.5, 15.0, -24.5), 1.5, 2.2, m_summit, true, 0.7, 0.6, 1.2)
	_float_rock(Vector3(-18.0, 3.0, 22.0), 2.2, 1.8, m_magenta)


# ------------------------------------------------------------------ decor
func _build_decor() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	# glowing dream-buds on the island tops
	var bud := SphereMesh.new()
	bud.radius = 0.09
	bud.height = 0.18
	bud.radial_segments = 8
	bud.rings = 4
	var bud_mat := StandardMaterial3D.new()
	bud_mat.vertex_color_use_as_albedo = true
	bud_mat.emission_enabled = true
	bud_mat.emission = Color(0.8, 0.95, 1.0)
	bud_mat.emission_energy_multiplier = 0.6
	var xf: Array = []
	var cols: Array = []
	var palette := [Color(1.0, 0.85, 0.45), Color(0.7, 1.0, 0.92), Color(0.75, 0.85, 1.0), Color(1.0, 1.0, 1.0)]
	for grp in [[SA_LOBES, 3.0, 45], [SB_LOBES, 6.0, 45], [SC_LOBES, 6.0, 30], [SD_LOBES, 10.0, 25], [SE_LOBES, 18.0, 30]]:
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

	# glowing star-crystal clusters near the island rims
	var crystal := CylinderMesh.new()
	crystal.top_radius = 0.0
	crystal.bottom_radius = 0.28
	crystal.height = 1.3
	crystal.radial_segments = 6
	crystal.rings = 1
	var c_mats := [_std(Color(0.55, 0.95, 1.0), 0.3, 1.4), _std(Color(0.85, 0.7, 1.0), 0.3, 1.2)]
	var clusters := [Vector3(-4.0, 3.0, 26.5), Vector3(4.5, 3.0, 19.0), Vector3(-6.5, 6.0, -8.0),
		Vector3(5.0, 6.0, -7.5), Vector3(22.0, 6.0, -12.0), Vector3(17.5, 6.0, 1.0),
		Vector3(17.5, 10.0, -24.5), Vector3(-9.0, 18.0, -25.0), Vector3(-3.0, 18.0, -32.0)]
	for i in clusters.size():
		var base: Vector3 = clusters[i]
		for k in 3:
			var ci := MeshInstance3D.new()
			ci.mesh = crystal
			ci.material_override = c_mats[(i + k) % 2]
			var s := rng.randf_range(0.6, 1.25)
			ci.scale = Vector3(s, s * rng.randf_range(0.9, 1.5), s)
			ci.rotation = Vector3(rng.randf_range(-0.35, 0.35), rng.randf() * TAU, rng.randf_range(-0.35, 0.35))
			ci.position = base + Vector3(rng.randf_range(-0.5, 0.5), 0.45 * s, rng.randf_range(-0.5, 0.5))
			ci.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(ci)
		var l := OmniLight3D.new()
		l.light_color = Color(0.6, 0.9, 1.0)
		l.light_energy = 0.6
		l.omni_range = 3.5
		l.position = base + Vector3(0, 1.0, 0)
		root.add_child(l)

	# little resting clouds on the tops
	for p: Vector3 in [Vector3(-6.5, 3.0, 25.5), Vector3(-6.0, 6.0, -3.5), Vector3(22.5, 6.0, -6.0), Vector3(-9.0, 18.0, -23.5)]:
		main.place("cloud", p + Vector3(0, 0.25, 0), rng.randf() * TAU, rng.randf_range(0.45, 0.7), false)

	# soft cloud skirts under each of the big islands
	for isl in [[Vector3(0, -5.5, 23), 7.0], [Vector3(-1, -3.5, -5), 6.5], [Vector3(20, -3.5, -5), 5.5], [Vector3(15, 0.5, -21), 5.0], [Vector3(-4, 6.5, -28), 5.5]]:
		var ctr: Vector3 = isl[0]
		var rad: float = isl[1]
		for i in 6:
			var a := TAU * i / 6.0 + rng.randf_range(-0.3, 0.3)
			var p := ctr + Vector3(cos(a) * rad, rng.randf_range(-1.0, 1.0), sin(a) * rad)
			var c: Node3D = main.place("cloud", p, rng.randf() * TAU, rng.randf_range(2.0, 3.5), false)
			c.scale.y *= 0.7


func _build_sky() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var moon := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(80, 80)
	moon.mesh = qm
	var mm := ShaderMaterial.new()
	mm.shader = MOON
	moon.material_override = mm
	moon.position = Vector3(-120.0, 120.0, -200.0)
	moon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(moon)
	# sea of clouds far below and lazy clouds drifting at eye level
	for i in 36:
		var a := rng.randf() * TAU
		var r := rng.randf_range(35.0, 115.0)
		var d: Node3D = main.place("cloud", Vector3(cos(a) * r + 8.0, rng.randf_range(-34.0, -18.0), sin(a) * r - 6.0), rng.randf() * TAU, rng.randf_range(6.0, 12.0), false)
		d.rotation.x = rng.randf_range(-0.1, 0.1)
	for i in 16:
		var a := rng.randf() * TAU
		var r := rng.randf_range(48.0, 80.0)
		main.place("cloud", Vector3(cos(a) * r + 8.0, rng.randf_range(8.0, 38.0), sin(a) * r - 6.0), rng.randf() * TAU, rng.randf_range(2.5, 5.0), false)
	# drifting dream motes
	var motes := CPUParticles3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.12
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(0.8, 1.0, 0.95) * 1.6
	sm.material = smat
	motes.mesh = sm
	motes.amount = 100
	motes.lifetime = 7.0
	motes.preprocess = 7.0
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(30.0, 12.0, 32.0)
	motes.position = Vector3(6.0, 10.0, -5.0)
	motes.gravity = Vector3(0, 0.15, 0)
	motes.initial_velocity_max = 0.3
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0))
	curve.add_point(Vector2(0.3, 1))
	curve.add_point(Vector2(1, 0))
	motes.scale_amount_curve = curve
	root.add_child(motes)


# ------------------------------------------------------------------ gameplay
func _build_gameplay() -> void:
	# --- A: the starting meadow
	main.star_arc(Vector3(-3.0, 3.0, 22.0), Vector3(3.0, 3.0, 22.0), 0.6, 5)
	main.alarm(Vector3(-3.5, 3.0, 19.0), Vector3(3.5, 3.0, 19.0), 1.7)
	_bounce_cloud(Vector3(5.0, 3.0, 26.0), 15.0)
	main.star_line(Vector3(5.0, 6.0, 26.0), Vector3(5.0, 9.0, 26.0), 3)

	# bonus rock off the left edge, ferried by a gliding raft
	_moving_rock(Vector3(-12.5, 3.0, 23.0), Vector3(1.5, 0, 0), 5.0, 1.5)
	main.star_line(Vector3(-11.0, 3.6, 23.0), Vector3(-14.5, 3.6, 22.5), 2)
	for i in 6:
		var a := TAU * i / 6.0
		main.star(Vector3(-18.0 + cos(a) * 1.3, 3.0, 22.0 + sin(a) * 1.3))
	_bounce_cloud(Vector3(-18.0, 3.0, 22.0), 16.0, 0.8)
	main.star_line(Vector3(-18.0, 7.0, 22.0), Vector3(-18.0, 9.5, 22.0), 2)

	# --- stepping rocks and a sliding raft out to B
	main.star(Vector3(0.0, 4.4, 14.8))
	main.star(Vector3(0.0, 3.6, 13.0))
	main.star_arc(Vector3(1.0, 4.4, 11.5), Vector3(3.5, 4.4, 8.8), 0.8, 3)
	_moving_rock(Vector3(0.5, 5.0, 4.2), Vector3(2.5, 0, 0), 4.5, 1.5)
	main.star_arc(Vector3(2.5, 5.2, 6.8), Vector3(0.5, 5.6, 4.2), 0.6, 2)
	main.star_arc(Vector3(0.0, 5.8, 2.6), Vector3(-1.0, 6.0, 0.5), 0.6, 2)

	# --- B: first big island
	main.checkpoint(Vector3(-1.0, 6.0, 0.5))
	main.shadow_puff(Vector3(-5.0, 6.0, -2.0), Vector3(2.0, 6.0, -6.0), 1.6)
	main.coffee(Vector3(-2.0, 6.0, -9.5), Vector3(3.0, 6.0, -7.0), 1.8)
	main.star_line(Vector3(-4.0, 6.0, -4.0), Vector3(0.5, 6.0, -4.0), 3)
	main.star_arc(Vector3(-1.5, 6.0, -10.0), Vector3(2.5, 6.0, -10.0), 0.5, 3)

	# pillar P1 (Sheep #1) via a bouncy cloud on B's west lobe
	_bounce_cloud(Vector3(-6.5, 6.0, -5.5), 17.0, 0.9)
	main.star_line(Vector3(-7.0, 9.0, -5.0), Vector3(-9.0, 12.0, -3.5), 3)
	main.sheep_at(Vector3(-11.0, 12.0, -2.0))

	# --- the rope bridge east to C, guarded by a quick Nightcap Puff
	main.star_arc(Vector3(8.0, 6.3, -5.0), Vector3(14.5, 6.3, -5.0), 1.1, 5)
	main.shadow_puff(Vector3(7.5, 6.55, -5.0), Vector3(14.8, 6.55, -5.0), 1.8)

	# --- C: east island
	main.checkpoint(Vector3(20.0, 6.0, -1.5))
	main.alarm(Vector3(17.5, 6.0, -3.0), Vector3(22.5, 6.0, -8.5), 1.8)
	main.star_line(Vector3(18.0, 6.0, -7.5), Vector3(21.0, 6.0, -11.5), 3)

	# Sheep #2: drifting cloud east to the pink rock, then a raft back over to D
	main.cloud(Vector3(28.5, 7.0, -12.5), 1.2, Vector3(0, 0, 1.5), 4.5)
	main.star(Vector3(28.5, 8.1, -12.5))
	main.star_arc(Vector3(26.0, 6.6, -11.2), Vector3(28.5, 8.1, -12.5), 0.8, 2)
	main.sheep_at(Vector3(29.0, 8.5, -18.0))
	_moving_rock(Vector3(23.5, 9.5, -20.5), Vector3(2.0, 0, 0), 5.0, 1.4)
	main.star_arc(Vector3(26.8, 9.6, -19.0), Vector3(21.0, 10.2, -21.5), 0.8, 4)

	# crag up from C to D
	main.star(Vector3(19.0, 8.0, -14.5))
	main.star_arc(Vector3(18.0, 9.0, -16.5), Vector3(16.5, 10.0, -18.0), 0.5, 2)

	# --- D: the high grey island
	main.checkpoint(Vector3(13.0, 10.0, -16.5))
	main.coffee(Vector3(15.0, 10.0, -17.0), Vector3(19.0, 10.0, -23.0), 1.9)
	main.shadow_puff(Vector3(11.5, 10.0, -19.0), Vector3(14.5, 10.0, -23.0), 1.6)
	main.star_line(Vector3(11.0, 10.0, -21.5), Vector3(16.0, 10.0, -24.5), 3)

	# Sheep #3: cloud hops off D's back corner to the far pink rock
	main.cloud(Vector3(21.5, 11.0, -28.5), 1.3)
	main.star(Vector3(21.5, 12.2, -28.5))
	main.cloud(Vector3(17.0, 12.2, -32.0), 1.3, Vector3(1.5, 0, 0), 5.0)
	main.star(Vector3(17.0, 13.4, -32.0))
	main.star_arc(Vector3(19.5, 12.6, -30.0), Vector3(17.5, 13.4, -32.0), 0.6, 2)
	main.sheep_at(Vector3(11.5, 13.0, -33.0))
	main.checkpoint(Vector3(10.0, 13.0, -34.3))
	_bounce_cloud(Vector3(11.8, 13.0, -34.5), 17.0, 0.8)
	main.star_line(Vector3(11.5, 16.0, -34.0), Vector3(9.0, 18.5, -33.5), 3)
	# floating helper cloud from the pink rock to the summit
	main.cloud(Vector3(5.8, 16.5, -33.0), 1.3)
	main.star(Vector3(5.8, 17.7, -33.0))

	# alternate sky ladder: lift off D's west edge -> golden ledge -> summit
	_moving_rock(Vector3(7.5, 12.5, -21.0), Vector3(0, 2.5, 0), 7.0, 1.5, 7.0 * 0.75)
	main.star_line(Vector3(7.5, 11.5, -21.0), Vector3(7.5, 14.5, -21.0), 3)
	main.star(Vector3(3.5, 15.0, -24.5))
	main.star_arc(Vector3(2.5, 16.0, -25.2), Vector3(0.2, 18.5, -26.0), 1.2, 3)

	# --- E: the golden summit and the Dream Door
	main.shadow_puff(Vector3(-1.5, 18.0, -25.5), Vector3(-1.5, 18.0, -31.0), 1.7)
	main.coffee(Vector3(-8.5, 18.0, -22.5), Vector3(-3.0, 18.0, -27.0), 1.7)
	for i in 8:
		var a := TAU * i / 8.0
		main.star(Vector3(-4.0 + cos(a) * 2.6, 18.0, -28.0 + sin(a) * 2.6))
	door = DreamDoor.new()
	door.position = Vector3(-6.8, 18.0, -30.2)
	door.rotation.y = 0.8
	main.add_child(door)
