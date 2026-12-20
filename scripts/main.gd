extends Node3D
## Bedtime Bounce — level builder, game flow and HUD.
const ResCache := preload("res://scripts/res_cache.gd")

const Player := preload("res://scripts/player.gd")
const Collectible := preload("res://scripts/collectible.gd")
const Bouncer := preload("res://scripts/bouncer.gd")
const Mover := preload("res://scripts/mover.gd")
const AlarmClock := preload("res://scripts/alarm_clock.gd")
const CoffeeCup := preload("res://scripts/coffee_cup.gd")
const Portal := preload("res://scripts/portal.gd")
const Bedroom := preload("res://scripts/bedroom.gd")
const DreamIsland := preload("res://scripts/dream_island.gd")
const DreamSpires := preload("res://scripts/dream_spires.gd")
const ShadowPuff := preload("res://scripts/shadow_puff.gd")
const Checkpoint := preload("res://scripts/checkpoint.gd")
const SKY_SHADER := preload("res://shaders/night_sky.gdshader")

const LEVEL_NAMES := {1: "Bedroom", 2: "Dream Island", 3: "Starlight Spires"}
## Which level to build. Static so it survives reload_current_scene() — the end-of-level
## "next level" button sets it and reloads.
static var current_level := 1

const SHEEP_NEEDED := 3
const BOOKS := ["book_red", "book_blue", "book_green", "book_yellow", "book_purple"]

enum State { TITLE, PLAYING, PAUSED, WON, LOST }

var state := State.TITLE
var player
var portal
var stars_total := 0
var stars := 0
var sheep := 0
var _book_i := 0
var _model_cache: Dictionary = {}

# UI
const GameUI := preload("res://scripts/ui/game_ui.gd")
const Kit := preload("res://scripts/ui/ui_kit.gd")
const TITLE_FOCUS := Vector3(-3.0, 7.0, -8.0)

## Survives scene reloads: "Restart" skips the title, "Main Menu" shows it again.
static var skip_title := false

var ui: GameUI
var title_cam: Camera3D
var _title_t := 0.0
var _cam_blend: Tween
var _boing_cd := 0.0
var title_focus := TITLE_FOCUS
var title_radius := 33.0
var title_height := 11.5
var _switching := false
var _splashing := false


func _ready() -> void:
	randomize()
	_setup_input()
	_build_environment()
	_build_level()
	_build_ui()
	for c in get_children():
		if c != ui:
			c.process_mode = Node.PROCESS_MODE_PAUSABLE
	if skip_title:
		skip_title = false
		ui.skip_title()
		_activate_play_camera()
		_activate_play_camera.call_deferred()
		_set_state(State.PLAYING)
		ui.hud.intro()
	else:
		_set_state(State.TITLE)
		title_cam.current = true
		_update_title_cam(0.0)
		ui.show_title()


## Make Pip's follow camera the active one (fallback: the title camera) so the viewport
## never ends up with no current Camera3D, which renders as a flat grey screen.
func _activate_play_camera() -> void:
	if is_instance_valid(player) and player.camera and player.camera.is_inside_tree():
		player.camera.make_current()
	elif is_instance_valid(title_cam) and title_cam.is_inside_tree():
		title_cam.make_current()
		_update_title_cam(0.0)


# ------------------------------------------------------------------ input
func _add_action(action: String, keys: Array, pad_buttons: Array = [], axes: Array = []) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)
	for b in pad_buttons:
		var j := InputEventJoypadButton.new()
		j.button_index = b
		InputMap.action_add_event(action, j)
	for a in axes:
		var m := InputEventJoypadMotion.new()
		m.axis = a[0]
		m.axis_value = a[1]
		InputMap.action_add_event(action, m)


func _setup_input() -> void:
	_add_action("move_forward", [KEY_W, KEY_UP], [JOY_BUTTON_DPAD_UP], [[JOY_AXIS_LEFT_Y, -1.0]])
	_add_action("move_back", [KEY_S, KEY_DOWN], [JOY_BUTTON_DPAD_DOWN], [[JOY_AXIS_LEFT_Y, 1.0]])
	_add_action("move_left", [KEY_A, KEY_LEFT], [JOY_BUTTON_DPAD_LEFT], [[JOY_AXIS_LEFT_X, -1.0]])
	_add_action("move_right", [KEY_D, KEY_RIGHT], [JOY_BUTTON_DPAD_RIGHT], [[JOY_AXIS_LEFT_X, 1.0]])
	_add_action("jump", [KEY_SPACE], [JOY_BUTTON_A])
	_add_action("dash", [KEY_SHIFT, KEY_K], [JOY_BUTTON_X, JOY_BUTTON_RIGHT_SHOULDER], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]])
	_add_action("cam_left", [KEY_Q], [JOY_BUTTON_LEFT_SHOULDER])
	_add_action("cam_right", [KEY_E], [])
	_add_action("pause", [KEY_ESCAPE, KEY_P], [JOY_BUTTON_START])
	_add_action("restart", [KEY_R], [JOY_BUTTON_BACK])


# ------------------------------------------------------------------ environment
func _build_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = SKY_SHADER
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.42, 0.75)
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 0.9
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_light_color = Color(0.32, 0.28, 0.6)
	env.fog_density = 0.0045
	env.fog_sky_affect = 0.15
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.1
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	if current_level == 3:
		# Deep night over the Starlight Spires: indigo zenith, mint-teal horizon glow.
		sm.set_shader_parameter("top_color", Color(0.03, 0.04, 0.17))
		sm.set_shader_parameter("mid_color", Color(0.12, 0.15, 0.42))
		sm.set_shader_parameter("horizon_color", Color(0.5, 0.86, 0.9))
		sm.set_shader_parameter("bottom_color", Color(0.32, 0.45, 0.72))
		env.ambient_light_color = Color(0.48, 0.55, 0.88)
		env.ambient_light_energy = 0.7
		env.fog_light_color = Color(0.42, 0.55, 0.85)
		env.fog_density = 0.003
		env.glow_intensity = 0.6
		env.glow_hdr_threshold = 1.2
		env.tonemap_exposure = 0.95
		env.adjustment_saturation = 1.2
		var key3 := DirectionalLight3D.new()
		key3.light_color = Color(0.92, 0.95, 1.0)
		key3.light_energy = 1.0
		key3.shadow_enabled = true
		key3.shadow_blur = 1.2
		key3.directional_shadow_max_distance = 150.0
		key3.rotation = Vector3(deg_to_rad(-52), deg_to_rad(-30), 0)
		add_child(key3)
		var fill3 := DirectionalLight3D.new()
		fill3.light_color = Color(0.5, 0.85, 0.95)
		fill3.light_energy = 0.35
		fill3.rotation = Vector3(deg_to_rad(-20), deg_to_rad(130), 0)
		add_child(fill3)
		return

	if current_level == 2:
		# Twilight over Dream Island: rosy horizon, violet zenith, soft lavender fill.
		sm.set_shader_parameter("top_color", Color(0.09, 0.06, 0.26))
		sm.set_shader_parameter("mid_color", Color(0.3, 0.2, 0.52))
		sm.set_shader_parameter("horizon_color", Color(0.95, 0.66, 0.84))
		sm.set_shader_parameter("bottom_color", Color(0.62, 0.5, 0.8))
		env.ambient_light_color = Color(0.55, 0.48, 0.85)
		env.ambient_light_energy = 0.7
		env.fog_light_color = Color(0.62, 0.5, 0.86)
		env.fog_density = 0.003
		env.glow_intensity = 0.55
		env.glow_hdr_threshold = 1.25
		env.tonemap_exposure = 0.95
		env.adjustment_saturation = 1.25
		var key := DirectionalLight3D.new()
		key.light_color = Color(1.0, 0.93, 0.96)
		key.light_energy = 1.0
		key.shadow_enabled = true
		key.shadow_blur = 1.2
		key.directional_shadow_max_distance = 140.0
		key.rotation = Vector3(deg_to_rad(-50), deg_to_rad(-35), 0)
		add_child(key)
		var fill := DirectionalLight3D.new()
		fill.light_color = Color(0.6, 0.5, 1.0)
		fill.light_energy = 0.35
		fill.rotation = Vector3(deg_to_rad(-20), deg_to_rad(125), 0)
		add_child(fill)
		return

	# Raking moonlight from the open front-right corner: both walls catch it at
	# a grazing angle so moldings, panels and pilasters throw long shadows.
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.7, 0.75, 1.0)
	moon.light_energy = 0.8
	moon.shadow_enabled = true
	moon.shadow_blur = 1.5
	moon.directional_shadow_max_distance = 120.0
	moon.rotation = Vector3(deg_to_rad(-48), deg_to_rad(38), 0)
	add_child(moon)


# ------------------------------------------------------------------ helpers
func _scene(name: String) -> PackedScene:
	if not _model_cache.has(name):
		_model_cache[name] = ResCache.scene("res://assets/models/%s.glb" % name)
	return _model_cache[name]


func place(name: String, pos: Vector3, rot_y := 0.0, s := 1.0, collide := true) -> Node3D:
	var n: Node3D = _scene(name).instantiate()
	n.position = pos
	n.rotation.y = rot_y
	n.scale = Vector3.ONE * s
	add_child(n)
	if collide:
		_add_collision(n)
	return n


func _add_collision(n: Node) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).create_trimesh_collision()
	for c in n.get_children():
		if not (c is StaticBody3D):
			_add_collision(c)


func book_stack(pos: Vector3, count: int, rot := 0.0) -> float:
	for i in count:
		var jitter := Vector3(randf_range(-0.08, 0.08), 0, randf_range(-0.08, 0.08))
		place(BOOKS[_book_i % BOOKS.size()], pos + Vector3(0, i * 0.4, 0) + jitter, rot + randf_range(-0.12, 0.12))
		_book_i += 1
	return pos.y + count * 0.4


func block_stack(pos: Vector3, count: int) -> void:
	var names := ["block_a", "block_b", "block_c"]
	for i in count:
		place(names[(i + int(pos.x)) % 3], pos + Vector3(0, i * 1.2, 0), randf_range(-0.2, 0.2))


func star(pos: Vector3) -> void:
	var c = Collectible.new()
	c.kind = "star"
	c.position = pos
	add_child(c)
	c.collected.connect(_on_collected.bind(c))
	stars_total += 1


func star_line(a: Vector3, b: Vector3, n: int) -> void:
	for i in n:
		star(a.lerp(b, float(i) / maxf(n - 1, 1)))


func star_arc(a: Vector3, b: Vector3, h: float, n: int) -> void:
	for i in n:
		var t := float(i) / maxf(n - 1, 1)
		star(a.lerp(b, t) + Vector3.UP * sin(t * PI) * h)


func sheep_at(pos: Vector3) -> void:
	var c = Collectible.new()
	c.kind = "sheep"
	c.position = pos
	add_child(c)
	c.collected.connect(_on_collected.bind(c))


func bouncer(pos: Vector3, size: Vector3, power: float, visual: Node3D = null) -> Node:
	var b = Bouncer.new()
	b.position = pos
	b.power = power
	b.visual = visual
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	add_child(b)
	b.bounced.connect(_on_bounced)
	return b


func bounce_pillow(pos: Vector3, power := 17.0) -> void:
	var v := place("bounce_pillow", pos, randf_range(0, TAU), 1.0, false)
	bouncer(pos + Vector3(0, 0.45, 0), Vector3(2.3, 0.7, 2.3), power, v)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.8)
	l.light_energy = 0.9
	l.omni_range = 3.5
	l.position = pos + Vector3(0, 1.2, 0)
	add_child(l)


func cloud(pos: Vector3, s := 1.3, offset := Vector3.ZERO, period := 4.0) -> void:
	var body = Mover.new()
	body.position = pos
	body.offset = offset
	body.period = period
	body.phase = randf() * period
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = 1.55 * s
	cy.height = 0.9 * s
	cs.shape = cy
	body.add_child(cs)
	var m: Node3D = _scene("cloud").instantiate()
	m.scale = Vector3.ONE * s
	body.add_child(m)
	add_child(body)


func alarm(a: Vector3, b: Vector3, spd := 1.8) -> void:
	var e = AlarmClock.new()
	e.point_a = a
	e.point_b = b
	e.speed = spd
	add_child(e)
	e.stomped.connect(_on_stomped)


func coffee(a: Vector3, b: Vector3, spd := 1.8) -> void:
	var e = CoffeeCup.new()
	e.point_a = a
	e.point_b = b
	e.speed = spd
	add_child(e)
	e.stomped.connect(_on_stomped)


func shadow_puff(a: Vector3, b: Vector3, spd := 1.5) -> void:
	var e = ShadowPuff.new()
	e.point_a = a
	e.point_b = b
	e.speed = spd
	add_child(e)
	e.stomped.connect(_on_stomped)


func checkpoint(pos: Vector3) -> void:
	var c = Checkpoint.new()
	c.position = pos
	add_child(c)


func lamp_light(pos: Vector3, energy := 2.5, rng := 10.0) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.78, 0.5)
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.2
	l.shadow_enabled = true
	l.position = pos
	add_child(l)


# ------------------------------------------------------------------ level
func _build_level() -> void:
	if current_level == 2:
		_build_dream_island()
	elif current_level == 3:
		_build_dream_spires()
	else:
		_build_bedroom()


func _build_dream_island() -> void:
	var island = DreamIsland.new()
	island.build(self)
	portal = island.door
	portal.entered_portal.connect(_on_win)
	portal.locked_touch.connect(_on_locked)
	title_focus = Vector3(2.0, 5.0, -2.0)
	title_radius = 52.0
	title_height = 20.0
	_spawn_player(DreamIsland.SPAWN, DreamIsland.SPAWN_YAW)
	player.kill_y = DreamIsland.KILL_Y
	player.collision_mask |= 8  # bridge railings (camera ignores them)


func _build_dream_spires() -> void:
	var spires = DreamSpires.new()
	spires.build(self)
	portal = spires.door
	portal.entered_portal.connect(_on_win)
	portal.locked_touch.connect(_on_locked)
	title_focus = Vector3(8.0, 10.0, -6.0)
	title_radius = 62.0
	title_height = 22.0
	_spawn_player(DreamSpires.S_SPAWN, DreamSpires.S_SPAWN_YAW)
	player.kill_y = DreamSpires.S_KILL_Y
	player.collision_mask |= 8  # bridge railings (camera ignores them)


func _spawn_player(pos: Vector3, yaw := 0.0) -> void:
	player = Player.new()
	player.position = pos
	player.cam_yaw = yaw
	add_child(player)
	player.hp_changed.connect(_on_hp_changed)
	player.died.connect(_on_died)
	player.respawned.connect(_on_respawned)


func _build_bedroom() -> void:
	# The bedroom floats in a starry dream sky. Its 60x60 shell (thick walls,
	# wainscoting, window nook, bookshelf alcove...) is built by bedroom.gd.
	add_child(Bedroom.new())

	# Zone 1 — rug start (front centre)
	star_arc(Vector3(-2.5, 0.2, 19.0), Vector3(2.5, 0.2, 19.0), 0.8, 5)
	lamp_light(Vector3(0, 7, 21), 1.6, 18.0)
	alarm(Vector3(-5, 0, 13), Vector3(5, 0, 13), 1.6)
	coffee(Vector3(-3.5, 0, 4.0), Vector3(5.5, 0, 4.0), 1.6)
	star_line(Vector3(0, 0.6, 9.5), Vector3(0, 0.6, 6.0), 3)

	# Zone 2 — right side: book staircase -> nightstand -> dresser (Sheep #1)
	book_stack(Vector3(12, 0, 15), 2)
	book_stack(Vector3(14.5, 0, 13), 5, 0.4)
	book_stack(Vector3(17, 0, 10.5), 8, -0.2)
	star(Vector3(12, 1.0, 15))
	star(Vector3(14.5, 2.2, 13))
	star(Vector3(17, 3.4, 10.5))
	place("nightstand", Vector3(19.5, 0, 7.5), -0.1)
	place("lamp", Vector3(20.1, 2.4, 7.0), 0.0, 1.2)
	lamp_light(Vector3(20.1, 4.2, 7.0), 3.0, 13.0)
	star_arc(Vector3(19.3, 2.8, 6.5), Vector3(20.5, 4.4, 3.6), 1.2, 3)
	place("dresser", Vector3(21.5, 0, 1.5), 0.0)
	alarm(Vector3(19.6, 4.0, 1.5), Vector3(22.0, 4.0, 1.5), 1.4)
	sheep_at(Vector3(23.3, 4.0, 1.5))
	block_stack(Vector3(24.5, 0, 9.0), 1)
	bounce_pillow(Vector3(16.0, 0, 4.0), 15.0)
	star_line(Vector3(16.0, 3.0, 4.0), Vector3(16.0, 6.0, 4.0), 3)

	# Zone 2b — front-right toy corner: block castle + bounce pillow star ring
	block_stack(Vector3(21.0, 0, 21.0), 1)
	block_stack(Vector3(23.0, 0, 23.0), 2)
	block_stack(Vector3(25.0, 0, 25.0), 3)
	block_stack(Vector3(26.4, 0, 22.6), 2)
	star(Vector3(21.0, 1.7, 21.0))
	star(Vector3(23.0, 2.9, 23.0))
	star(Vector3(25.0, 4.1, 25.0))
	bounce_pillow(Vector3(18.0, 0, 25.0), 15.0)
	for i in 6:
		var a := TAU * i / 6.0
		star(Vector3(18.0 + cos(a) * 1.8, 5.2, 25.0 + sin(a) * 1.8))
	coffee(Vector3(9.0, 0, 20.0), Vector3(16.0, 0, 20.0), 1.7)
	place("lamp", Vector3(27.0, 0, 16.0), 0.0, 2.2)
	lamp_light(Vector3(27.0, 3.2, 16.0), 2.5, 12.0)

	# Zone 3 — left side: toy blocks -> book tower (Sheep #2)
	block_stack(Vector3(-15.5, 0, 14.0), 1)
	block_stack(Vector3(-17.5, 0, 12.0), 2)
	block_stack(Vector3(-19.5, 0, 10.0), 3)
	star(Vector3(-15.5, 1.7, 14.0))
	star(Vector3(-17.5, 2.9, 12.0))
	star(Vector3(-19.5, 4.1, 10.0))
	var top := book_stack(Vector3(-22.5, 0, 8.0), 12, 0.3)
	sheep_at(Vector3(-22.5, top, 8.0))
	coffee(Vector3(-13.0, 0, 7.0), Vector3(-13.0, 0, 17.0), 1.8)
	bounce_pillow(Vector3(-24.5, 0, 16.0), 16.0)
	star_line(Vector3(-24.5, 3.0, 16.0), Vector3(-24.5, 7.0, 16.0), 3)
	place("nightstand", Vector3(-27.0, 0, 24.0), PI / 2)
	place("lamp", Vector3(-27.0, 2.4, 24.0), 0.0, 1.2)
	lamp_light(Vector3(-26.6, 4.2, 24.0), 2.8, 13.0)
	star(Vector3(-27.0, 3.6, 22.4))

	# Zone 3b — the recessed bookshelf alcove in the left wall: bounce up and
	# zig-zag the staggered shelves for a stash of stars.
	bounce_pillow(Vector3(-26.3, 0, -6.0), 15.0)
	star_line(Vector3(-26.3, 2.5, -6.0), Vector3(-27.6, 5.5, -6.0), 3)
	star_line(Vector3(-30.6, 6.9, -3.5), Vector3(-30.6, 6.9, -8.5), 3)
	star(Vector3(-30.4, 9.6, -3.4))
	star(Vector3(-30.4, 9.6, -5.0))
	star(Vector3(-30.4, 12.2, -7.2))
	star(Vector3(-30.4, 12.2, -8.8))
	star_arc(Vector3(-30.4, 14.8, -2.8), Vector3(-30.4, 14.8, -5.6), 0.8, 3)
	place("book_purple", Vector3(-31.2, 6.1, -9.2), PI / 2 + 0.1, 0.8)
	place("book_yellow", Vector3(-31.2, 6.42, -9.2), PI / 2 - 0.15, 0.8)
	alarm(Vector3(-22.0, 0, -2.0), Vector3(-22.0, 0, -11.0), 1.5)
	block_stack(Vector3(-20.0, 0, -6.5), 2)
	star(Vector3(-20.0, 2.9, -6.5))

	# Zone 4 — the big bed trampoline -> cloud path (Sheep #3)
	place("bed", Vector3(-16, 0, -24.5))
	bouncer(Vector3(-16, 2.35, -23.6), Vector3(4.6, 0.5, 6.0), 18.5)
	bounce_pillow(Vector3(-16, 0, -17.6), 14.0)
	star_line(Vector3(-16, 4.0, -21.0), Vector3(-16, 8.0, -21.0), 3)
	place("nightstand", Vector3(-21.5, 0, -28.0), 0.2)
	place("lamp", Vector3(-21.5, 2.4, -28.0), 0.0, 1.2)
	lamp_light(Vector3(-21.5, 4.2, -27.5), 3.0, 13.0)
	place("lamp", Vector3(-9.5, 0, -28.0), 0.0, 2.2)
	lamp_light(Vector3(-9.5, 3.2, -27.6), 2.5, 11.0)

	cloud(Vector3(-11.5, 8.0, -21.0), 1.4)
	star(Vector3(-11.5, 9.2, -21.0))
	cloud(Vector3(-7.5, 9.0, -23.5), 1.3, Vector3(0, 0, 2.0), 5.0)
	star(Vector3(-7.5, 10.2, -23.5))
	cloud(Vector3(-4.0, 10.5, -20.0), 1.4)
	sheep_at(Vector3(-4.0, 11.0, -20.0))
	cloud(Vector3(-4.0, 9.0, -25.5), 1.3, Vector3(2.0, 0, 0), 4.5)
	star_arc(Vector3(-7.5, 10.4, -23.5), Vector3(-4.0, 11.6, -20.0), 1.0, 3)

	# Centre — moonlit play rug under the window
	alarm(Vector3(-4.0, 0, -6.0), Vector3(6.0, 0, -6.0), 1.7)
	bounce_pillow(Vector3(1.0, 0, -12.0), 15.0)
	star_line(Vector3(1.0, 3.0, -12.0), Vector3(1.0, 6.0, -12.0), 3)
	book_stack(Vector3(8.0, 0, -10.0), 3, 0.6)
	book_stack(Vector3(10.0, 0, -14.0), 6, -0.3)
	star(Vector3(8.0, 1.6, -10.0))
	star(Vector3(10.0, 2.8, -14.0))

	# Right-side cloud path from the dresser toward the moon
	cloud(Vector3(18.0, 5.5, -3.0), 1.3, Vector3(0, 1.0, 0), 4.0)
	cloud(Vector3(15.0, 7.0, -6.5), 1.3, Vector3(1.5, 0, 0), 5.0)
	star_line(Vector3(18.0, 7.0, -3.0), Vector3(15.0, 8.5, -6.5), 3)
	cloud(Vector3(12.5, 8.5, -9.5), 1.4)
	cloud(Vector3(10.5, 9.0, -13.8), 1.3)
	star(Vector3(10.5, 10.2, -13.8))
	cloud(Vector3(8.2, 9.4, -17.8), 1.3, Vector3(0, 0, 1.2), 4.5)
	star(Vector3(8.2, 10.6, -17.8))
	cloud(Vector3(5.8, 9.6, -21.6), 1.4)
	star_arc(Vector3(5.8, 10.8, -21.6), Vector3(2.5, 11.0, -25.0), 0.8, 3)

	# Goal — the Sleepy Moon floating in the deep window nook
	portal = Portal.new()
	portal.position = Vector3(2.0, 11.5, -27.0)
	add_child(portal)
	portal.entered_portal.connect(_on_win)
	portal.locked_touch.connect(_on_locked)
	cloud(Vector3(2.0, 9.2, -26.3), 1.8)

	# Dreamy decorations outside: a sea of clouds below and floating ones around
	for i in 30:
		var a := randf() * TAU
		var r := randf_range(48.0, 100.0)
		var d := place("cloud", Vector3(cos(a) * r, randf_range(-34.0, -14.0), sin(a) * r), randf() * TAU, randf_range(5.0, 10.0), false)
		d.rotation.x = randf_range(-0.1, 0.1)
	for i in 12:
		var a := randf_range(-0.3, PI * 0.8)
		place("cloud", Vector3(cos(a) * 50.0, randf_range(8.0, 32.0), sin(a) * 50.0 + 8.0), randf() * TAU, randf_range(2.5, 5.0), false)

	# Player
	_spawn_player(Vector3(0, 0.3, 24.0))


func _invisible_wall(pos: Vector3, size: Vector3) -> void:
	var sb := StaticBody3D.new()
	sb.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	add_child(sb)


# ------------------------------------------------------------------ flow
func _process(delta: float) -> void:
	if get_viewport().get_camera_3d() == null:
		if state == State.TITLE and is_instance_valid(title_cam) and title_cam.is_inside_tree():
			title_cam.make_current()
		else:
			_activate_play_camera()
	_boing_cd = maxf(_boing_cd - delta, 0.0)
	if state == State.TITLE and (_cam_blend == null or not _cam_blend.is_valid()):
		_title_t += delta
		_update_title_cam(_title_t)


## Slow cinematic drift around the floating bedroom: a lazy orbit with gentle bob and push-in.
func _title_cam_xform(t: float) -> Transform3D:
	var a := 0.45 + sin(t * 0.07) * 0.42
	var r := title_radius + sin(t * 0.11) * 3.0
	var h := title_height + sin(t * 0.13) * 2.0
	var pos := title_focus + Vector3(sin(a) * r, h, cos(a) * r)
	var look := title_focus + Vector3(sin(t * 0.09) * 1.5, sin(t * 0.17) * 0.6, 0)
	var xf := Transform3D(Basis(), pos).looking_at(look, Vector3.UP)
	# a whisper of camera roll for a hand-held, dreamy feel
	return Transform3D(xf.basis * Basis(Vector3.FORWARD, sin(t * 0.21) * 0.02), pos)


func _update_title_cam(t: float) -> void:
	title_cam.global_transform = _title_cam_xform(t)


func switch_level(n: int) -> void:
	if _switching or not LEVEL_NAMES.has(n):
		return
	_switching = true
	current_level = n
	skip_title = true
	player.controls_enabled = false
	Sfx.play("whoosh", 0.0, -6.0)
	ui.fade_out(0.35).tween_callback(_reload)


func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if not (k and k.pressed and not k.echo):
		return
	var shortcuts := {KEY_2: 2, KEY_KP_2: 2, KEY_3: 3, KEY_KP_3: 3}
	for key in shortcuts:
		if k.physical_keycode == key or k.keycode == key:
			get_viewport().set_input_as_handled()
			switch_level(shortcuts[key])
			return


func _unhandled_input(event: InputEvent) -> void:
	match state:
		State.PLAYING:
			if event.is_action_pressed("pause"):
				_set_state(State.PAUSED)
			elif event.is_action_pressed("restart"):
				_restart()
			elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		State.PAUSED:
			if event.is_action_pressed("pause"):
				get_viewport().set_input_as_handled()
				_set_state(State.PLAYING)
			elif event.is_action_pressed("restart"):
				_restart()
		State.WON, State.LOST:
			if event.is_action_pressed("restart"):
				_restart()


func _set_state(s: State) -> void:
	var prev := state
	state = s
	get_tree().paused = s == State.PAUSED
	player.controls_enabled = s == State.PLAYING
	ui.hud.visible = s == State.PLAYING or s == State.PAUSED
	if s == State.PAUSED:
		ui.show_pause({"stars": stars, "sheep": sheep, "sheep_needed": SHEEP_NEEDED})
	elif prev == State.PAUSED:
		ui.hide_pause()
	if s == State.PLAYING:
		get_viewport().gui_release_focus()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Title → gameplay: glide the cinematic camera down into Pip's follow camera.
func _on_play_pressed() -> void:
	var start := title_cam.global_transform
	var start_fov := title_cam.fov
	_cam_blend = create_tween()
	_cam_blend.tween_method(func(t: float):
		var e := ease(t, -2.4)  # in-out
		title_cam.global_transform = start.interpolate_with(player.camera.global_transform, e)
		title_cam.fov = lerpf(start_fov, player.camera.fov, e), 0.0, 1.0, 1.6)
	_cam_blend.tween_callback(func():
		player.camera.current = true
		_set_state(State.PLAYING)
		ui.hud.intro())


func _restart() -> void:
	skip_title = true
	_reload()


func _to_menu() -> void:
	skip_title = false
	_reload()


func _reload() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().reload_current_scene()


func _on_collected(kind: String, c: Node3D) -> void:
	var pos := c.global_position
	if kind == "star":
		stars += 1
		ui.hud.add_star(pos)
	else:
		sheep += 1
		ui.hud.sheep_collected(sheep)
		if sheep >= SHEEP_NEEDED:
			portal.open()
			ui.hud.moon_opened()


## Pip bumped the goal before rescuing every sheep: point at the sheep counter (no text).
func _on_locked() -> void:
	ui.hud.nudge_goal()


## Onomatopoeia popups were removed; stomps and bounces are conveyed by SFX + animation only.
func _on_stomped(_pos: Vector3) -> void:
	pass


func _on_bounced(_pos: Vector3) -> void:
	_boing_cd = 1.2


func _on_hp_changed(hp: int) -> void:
	ui.hud.set_hp(hp)


func _end_data(won: bool) -> Dictionary:
	var rank := "Sleepyhead"
	var rank_stars := 1
	if stars == stars_total:
		rank = "Dream Master"
		rank_stars = 3
	elif stars >= stars_total * 0.6:
		rank = "Cozy Cloud-Hopper"
		rank_stars = 2
	var next: int = {1: 2, 2: 3, 3: 1}.get(current_level, 1)
	var d := {"won": won, "stars": stars, "sheep": sheep,
		"sheep_needed": SHEEP_NEEDED, "rank": rank, "rank_stars": rank_stars,
		"next_level": next, "next_label": ({1: "Back to Bedroom", 2: "Dream Island", 3: "Starlight Spires"}[next])}
	if current_level == 3:
		d["sub"] = "Pip reached the top of the Starlight Spires. Sweet dreams!" if won else "The Nightcap gang woke Pip up..."
	elif current_level == 2:
		d["sub"] = "Pip stepped through the Dream Door. Sweet dreams!" if won else "The Nightcap gang woke Pip up..."
	return d


func _on_respawned() -> void:
	if not is_instance_valid(player):
		return


## The dream lake: splash, then float Pip back to the last lantern.
func _on_water(body: Node) -> void:
	if _splashing or not body.is_in_group("player") or state != State.PLAYING:
		return
	_splashing = true
	var pos: Vector3 = body.global_position
	Sfx.play("splash", 0.08, -2.0)
	_splash_fx(Vector3(pos.x, DreamIsland.WATER_Y + 0.05, pos.z))
	player.controls_enabled = false
	await get_tree().create_timer(0.5).timeout
	if is_instance_valid(player) and state == State.PLAYING:
		player.controls_enabled = true
		player.respawn()
	_splashing = false


func _splash_fx(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	var m := SphereMesh.new()
	m.radius = 0.12
	m.height = 0.24
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.8, 0.95, 1.0)
	m.material = mat
	p.mesh = m
	p.amount = 30
	p.lifetime = 0.8
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 35.0
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 8.0
	p.gravity = Vector3(0, -18, 0)
	p.position = pos
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)


func _on_died() -> void:
	await get_tree().create_timer(0.6).timeout
	if state != State.PLAYING:
		return
	Sfx.play("locked")
	_set_state(State.LOST)
	ui.show_end(_end_data(false))


func _on_win() -> void:
	Sfx.play("win")
	player.controls_enabled = false
	await get_tree().create_timer(0.8).timeout
	_set_state(State.WON)
	ui.show_end(_end_data(true))


# ------------------------------------------------------------------ UI
func _build_ui() -> void:
	ui = GameUI.new()
	add_child(ui)
	ui.hud.setup(player.camera, SHEEP_NEEDED)
	ui.play_pressed.connect(_on_play_pressed)
	ui.resume_pressed.connect(func(): _set_state(State.PLAYING))
	ui.restart_pressed.connect(_restart)
	ui.menu_pressed.connect(_to_menu)
	ui.level_pressed.connect(switch_level)

	title_cam = Camera3D.new()
	title_cam.fov = 55.0
	title_cam.far = 600.0
	add_child(title_cam)
