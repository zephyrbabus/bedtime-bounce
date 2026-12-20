extends CharacterBody3D
## Pip the Pillow — third-person platformer controller.
const ResCache := preload("res://scripts/res_cache.gd")

signal hp_changed(hp: int)
signal died
signal respawned

## Falling below this height returns Pip to the last checkpoint.
var kill_y := -20.0
var respawn_puff: CPUParticles3D

const SPEED := 7.5
const ACCEL := 45.0
const AIR_ACCEL := 24.0
const FRICTION := 40.0
const JUMP_V := 10.0
const DOUBLE_V := 9.0
const GRAVITY := 25.0
const FALL_MULT := 1.3
const MAX_FALL := 32.0
const FLUTTER_G := 4.0
const FLUTTER_FALL := 2.0
const FLUTTER_TIME := 1.6
const DASH_SPEED := 17.0
const DASH_TIME := 0.2
const DASH_COOLDOWN := 0.45
const MAX_HP := 3

var hp := MAX_HP
var cam_yaw := 0.0
var cam_pitch := -0.32
var cam_dist := 8.0
var controls_enabled := true

var _coyote := 0.0
var _buffer := 0.0
var _jumps_used := 0
var _can_cut := false
var _flutter_left := FLUTTER_TIME
var _fluttering := false
var _dash_t := 0.0
var _dash_cd := 0.0
var _air_dash := true
var _dash_dir := Vector3.FORWARD
var _invuln := 0.0
var _was_on_floor := true
var _fall_speed := 0.0
var _time := 0.0
var _facing := 0.0
var _spawn := Vector3.ZERO

var model: Node3D
var model_root: Node3D
var anim: AnimationPlayer
var _anim_name := ""
var _jump_anim_t := 0.0
var pivot: Node3D
var spring: SpringArm3D
var camera: Camera3D
var land_puff: CPUParticles3D
var trail: CPUParticles3D
var flutter_fx: CPUParticles3D


func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.3
	floor_max_angle = deg_to_rad(50)
	_spawn = global_position
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.05
	shape.shape = cap
	shape.position.y = 0.525
	add_child(shape)

	model_root = Node3D.new()
	add_child(model_root)
	model = ResCache.instance("res://assets/models/pip.glb")
	model_root.add_child(model)
	_set_layers(model, 2)
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim:
		for loop_name in ["Idle", "Run", "Fall", "Flutter"]:
			if anim.has_animation(loop_name):
				anim.get_animation(loop_name).loop_mode = Animation.LOOP_LINEAR
		_play_anim("Idle")

	# soft blob shadow for depth perception while jumping
	var decal := Decal.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0.05, 0.03, 0.12, 0.75))
	grad.set_color(1, Color(0.05, 0.03, 0.12, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	decal.texture_albedo = gt
	decal.size = Vector3(1.1, 24.0, 1.1)
	decal.position.y = -11.6
	decal.cull_mask = 1
	decal.upper_fade = 0.05
	decal.lower_fade = 0.4
	add_child(decal)

	land_puff = _make_particles(Color(1, 1, 1, 0.9), 14, 0.5, false)
	land_puff.direction = Vector3.UP
	land_puff.spread = 80.0
	land_puff.initial_velocity_min = 2.0
	land_puff.initial_velocity_max = 3.5
	land_puff.gravity = Vector3(0, -2, 0)
	land_puff.position.y = 0.1
	trail = _make_particles(Color(1.0, 0.85, 0.45), 30, 0.45, true)
	trail.position.y = 0.6
	trail.initial_velocity_max = 0.5
	trail.gravity = Vector3.ZERO
	trail.emitting = false
	flutter_fx = _make_particles(Color(0.85, 0.85, 1.0), 16, 0.6, true)
	flutter_fx.position.y = 0.1
	flutter_fx.direction = Vector3.DOWN
	flutter_fx.initial_velocity_min = 1.0
	flutter_fx.initial_velocity_max = 2.0
	flutter_fx.gravity = Vector3.ZERO
	flutter_fx.emitting = false
	respawn_puff = _make_particles(Color(1, 0.96, 1, 0.95), 28, 0.8, false)
	respawn_puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	respawn_puff.emission_sphere_radius = 0.6
	respawn_puff.spread = 180.0
	respawn_puff.initial_velocity_min = 2.5
	respawn_puff.initial_velocity_max = 5.0
	respawn_puff.gravity = Vector3(0, 1.0, 0)
	respawn_puff.scale_amount_min = 2.0
	respawn_puff.scale_amount_max = 3.5
	respawn_puff.position.y = 0.6

	# camera rig (top-level so it can lag behind smoothly)
	pivot = Node3D.new()
	pivot.top_level = true
	add_child(pivot)
	pivot.global_position = global_position + Vector3(0, 1.2, 0)
	spring = SpringArm3D.new()
	spring.spring_length = cam_dist
	spring.collision_mask = 1
	spring.margin = 0.3
	var sph := SphereShape3D.new()
	sph.radius = 0.25
	spring.shape = sph
	spring.add_excluded_object(get_rid())
	pivot.add_child(spring)
	camera = Camera3D.new()
	camera.fov = 65.0
	camera.far = 600.0
	spring.add_child(camera)
	camera.current = true


func _make_particles(col: Color, amount: int, life: float, local_off: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var m := SphereMesh.new()
	m.radius = 0.09
	m.height = 0.18
	m.radial_segments = 8
	m.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	m.material = mat
	p.mesh = m
	p.amount = amount
	p.lifetime = life
	p.one_shot = not local_off
	p.explosiveness = 0.0 if local_off else 1.0
	p.emitting = false
	p.local_coords = false
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.6
	add_child(p)
	return p


func _set_layers(n: Node, layer: int) -> void:
	if n is VisualInstance3D:
		(n as VisualInstance3D).layers = layer
	for c in n.get_children():
		_set_layers(c, layer)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := event as InputEventMouseMotion
		var sens: float = Settings.sensitivity
		cam_yaw -= mm.relative.x * 0.0035 * sens
		cam_pitch = clampf(cam_pitch - mm.relative.y * 0.0028 * sens, -1.2, 0.35)
	elif event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam_dist = clampf(cam_dist - 0.6, 4.0, 15.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam_dist = clampf(cam_dist + 0.6, 4.0, 15.0)


func _physics_process(delta: float) -> void:
	_time += delta
	var on_floor := is_on_floor()
	var input := Vector2.ZERO
	if controls_enabled:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := Vector3(input.x, 0, input.y).rotated(Vector3.UP, cam_yaw)

	# --- timers
	_invuln = maxf(_invuln - delta, 0.0)
	_dash_cd = maxf(_dash_cd - delta, 0.0)
	_buffer = maxf(_buffer - delta, 0.0)
	if on_floor:
		_coyote = 0.12
		_jumps_used = 0
		_air_dash = true
		_flutter_left = FLUTTER_TIME
	else:
		_coyote = maxf(_coyote - delta, 0.0)

	if controls_enabled and Input.is_action_just_pressed("jump"):
		_buffer = 0.14

	# --- dash
	if controls_enabled and Input.is_action_just_pressed("dash") and _dash_cd <= 0.0 and (on_floor or _air_dash):
		_dash_dir = dir.normalized() if dir.length() > 0.1 else Vector3(sin(_facing), 0, cos(_facing))
		_dash_t = DASH_TIME
		_dash_cd = DASH_COOLDOWN
		if not on_floor:
			_air_dash = false
		Sfx.play("dash", 0.05)
		model_root.scale = Vector3(0.75, 0.8, 1.45)
		trail.emitting = true

	if _dash_t > 0.0:
		_dash_t -= delta
		velocity.x = _dash_dir.x * DASH_SPEED
		velocity.z = _dash_dir.z * DASH_SPEED
		velocity.y = maxf(velocity.y, 0.0) if not on_floor else velocity.y
		if not on_floor:
			velocity.y = lerpf(velocity.y, 1.0, 0.5)
		if _dash_t <= 0.0:
			trail.emitting = false
			velocity.x *= 0.55
			velocity.z *= 0.55
	else:
		# --- horizontal movement
		var target := dir * SPEED
		var hv := Vector2(velocity.x, velocity.z)
		var tv := Vector2(target.x, target.z)
		var rate := ACCEL if on_floor else AIR_ACCEL
		if tv.length() < 0.01 and on_floor:
			rate = FRICTION
		hv = hv.move_toward(tv, rate * delta) if hv.length() <= SPEED + 0.5 or on_floor else hv.move_toward(tv, rate * 0.35 * delta)
		velocity.x = hv.x
		velocity.z = hv.y

	# --- jumping
	if _buffer > 0.0:
		if _coyote > 0.0:
			_do_jump(JUMP_V, false)
		elif _jumps_used < 1:
			_jumps_used += 1
			_do_jump(DOUBLE_V, true)
	if _can_cut and velocity.y > 0.0 and not Input.is_action_pressed("jump"):
		velocity.y *= 0.5
		_can_cut = false

	# --- gravity & flutter glide
	_fluttering = false
	if not on_floor and _dash_t <= 0.0:
		var g := GRAVITY
		if velocity.y < 0.0:
			g *= FALL_MULT
			if controls_enabled and Input.is_action_pressed("jump") and _flutter_left > 0.0 and _buffer <= 0.0:
				_fluttering = true
				_flutter_left -= delta
				g = FLUTTER_G
				velocity.y = maxf(velocity.y, -FLUTTER_FALL) if velocity.y > -FLUTTER_FALL * 3.0 else lerpf(velocity.y, -FLUTTER_FALL, 0.2)
		velocity.y = maxf(velocity.y - g * delta, -MAX_FALL)
	flutter_fx.emitting = _fluttering

	_fall_speed = -velocity.y if not on_floor else _fall_speed
	move_and_slide()

	# --- landing
	var now_floor := is_on_floor()
	if now_floor and not _was_on_floor:
		var impact := clampf(_fall_speed / 18.0, 0.15, 1.0)
		model_root.scale = Vector3(1.0 + 0.45 * impact, 1.0 - 0.45 * impact, 1.0 + 0.45 * impact)
		if _fall_speed > 6.0:
			land_puff.restart()
			Sfx.play("land", 0.1, -8.0 + impact * 4.0)
	_was_on_floor = now_floor

	# --- facing
	var hvel := Vector2(velocity.x, velocity.z)
	if hvel.length() > 0.5:
		_facing = lerp_angle(_facing, atan2(velocity.x, velocity.z), 1.0 - exp(-14.0 * delta))

	if global_position.y < kill_y:
		respawn()


func _do_jump(v: float, is_double: bool) -> void:
	velocity.y = v
	_buffer = 0.0
	_coyote = 0.0
	_can_cut = true
	model_root.scale = Vector3(0.7, 1.4, 0.7)
	_jump_anim_t = 0.45
	_play_anim("Jump", true)
	if is_double:
		Sfx.play("double", 0.05)
		land_puff.restart()
		var tw := create_tween()
		model.rotation.x = 0.0
		tw.tween_property(model, "rotation:x", TAU, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func(): model.rotation.x = 0.0)
	else:
		Sfx.play("jump", 0.06)


func bounce(power: float) -> void:
	velocity.y = power
	_jumps_used = 0
	_air_dash = true
	_flutter_left = FLUTTER_TIME
	_can_cut = false
	_coyote = 0.0
	_dash_t = 0.0
	trail.emitting = false
	model_root.scale = Vector3(0.6, 1.6, 0.6)
	land_puff.restart()
	_jump_anim_t = 0.45
	_play_anim("Jump", true)


func hurt(from: Vector3) -> void:
	if _invuln > 0.0 or hp <= 0:
		return
	hp -= 1
	_invuln = 1.6
	Sfx.play("hurt")
	var away := global_position - from
	away.y = 0
	away = away.normalized() if away.length() > 0.01 else Vector3.BACK
	velocity = away * 9.0 + Vector3.UP * 7.0
	_dash_t = 0.0
	model_root.scale = Vector3(1.4, 0.6, 1.4)
	hp_changed.emit(hp)
	if hp <= 0:
		died.emit()


func is_invulnerable() -> bool:
	return _invuln > 0.0


func set_checkpoint(pos: Vector3) -> void:
	_spawn = pos


func respawn() -> void:
	global_position = _spawn
	velocity = Vector3.ZERO
	_dash_t = 0.0
	_fall_speed = 0.0
	_was_on_floor = true
	trail.emitting = false
	pivot.global_position = global_position + Vector3(0, 1.2, 0)
	# pop back in out of a cloud puff
	_invuln = maxf(_invuln, 1.0)
	model_root.scale = Vector3(0.2, 0.2, 0.2)
	respawn_puff.restart()
	land_puff.restart()
	Sfx.play("respawn", 0.05, -6.0)
	respawned.emit()


func _process(delta: float) -> void:
	# camera input from gamepad / keys
	if controls_enabled:
		var rx := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
		var ry := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
		if absf(rx) > 0.15:
			cam_yaw -= rx * 2.6 * delta * Settings.sensitivity
		if absf(ry) > 0.15:
			cam_pitch = clampf(cam_pitch - ry * 1.8 * delta, -1.2, 0.35)
		cam_yaw += (Input.get_action_strength("cam_left") - Input.get_action_strength("cam_right")) * 2.2 * delta

	var target := global_position + Vector3(0, 1.3, 0)
	var p := pivot.global_position
	p.x = lerpf(p.x, target.x, 1.0 - exp(-12.0 * delta))
	p.z = lerpf(p.z, target.z, 1.0 - exp(-12.0 * delta))
	p.y = lerpf(p.y, target.y, 1.0 - exp(-7.0 * delta))
	pivot.global_position = p
	pivot.rotation = Vector3(cam_pitch, cam_yaw, 0)
	spring.spring_length = lerpf(spring.spring_length, cam_dist, 1.0 - exp(-6.0 * delta))

	# --- model animation: squash & stretch spring, lean, breathing, wobble
	var breathe := 1.0 + sin(_time * 2.4) * 0.025
	var target_scale := Vector3(1.0 / sqrt(breathe), breathe, 1.0 / sqrt(breathe))
	if not is_on_floor():
		var vy := clampf(velocity.y / 14.0, -1.0, 1.0)
		target_scale = Vector3(1.0 - 0.12 * absf(vy), 1.0 + 0.16 * absf(vy), 1.0 - 0.12 * absf(vy))
	if _fluttering:
		target_scale = Vector3(1.25 + sin(_time * 30.0) * 0.06, 0.8, 1.15)
	model_root.scale = model_root.scale.lerp(target_scale, 1.0 - exp(-11.0 * delta))
	var hspeed := Vector2(velocity.x, velocity.z).length()
	model_root.rotation.y = _facing
	var lean := clampf(hspeed / SPEED, 0.0, 1.5) * 0.18
	var waddle := sin(_time * 14.0) * 0.12 * clampf(hspeed / SPEED, 0.0, 1.0) if is_on_floor() else 0.0
	model_root.rotation.x = lerpf(model_root.rotation.x, lean, 1.0 - exp(-10.0 * delta))
	model_root.rotation.z = lerpf(model_root.rotation.z, waddle, 1.0 - exp(-15.0 * delta))
	if _fluttering:
		model_root.rotation.z = sin(_time * 18.0) * 0.12
	model.visible = _invuln <= 0.0 or fmod(_time, 0.16) < 0.09
	_update_anim(delta, hspeed)


func _play_anim(n: String, restart := false, blend := 0.12, spd := 1.0) -> void:
	if anim == null or not anim.has_animation(n):
		return
	if n != _anim_name or restart:
		anim.play(n, blend, spd)
		if restart:
			anim.seek(0.0, true)
		_anim_name = n
	else:
		anim.play(n, blend, spd)  # same clip: just keeps playing, updates speed


func _update_anim(delta: float, hspeed: float) -> void:
	_jump_anim_t = maxf(_jump_anim_t - delta, 0.0)
	if is_on_floor():
		if hspeed > 0.6 or _dash_t > 0.0:
			_play_anim("Run", false, 0.1, clampf(hspeed / SPEED, 0.6, 1.6))
		else:
			_play_anim("Idle", false, 0.2)
	elif _fluttering:
		_play_anim("Flutter", false, 0.08)
	elif _jump_anim_t > 0.0 and velocity.y > 0.0:
		pass  # let the Jump clip finish
	elif velocity.y < 0.0:
		_play_anim("Fall", false, 0.25)
