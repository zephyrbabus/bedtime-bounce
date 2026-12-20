extends Area3D
## Grumpy alarm clock: patrols back and forth. Stomp it from above to hush it!
const ResCache := preload("res://scripts/res_cache.gd")

signal stomped(pos: Vector3)

var point_a := Vector3.ZERO
var point_b := Vector3.ZERO
var speed := 1.6
var _t := 0.0
var _dir := 1.0
var _model: Node3D
var _dead := false
var _ring_cd := 0.0
var _player: Node3D
var _anim: AnimationPlayer


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	position = point_a
	var ps := ResCache.scene("res://assets/models/alarm_clock.glb")
	_model = ps.instantiate() as Node3D if ps else null
	if _model == null:
		_model = Node3D.new()
	_model.scale = Vector3.ONE * 1.2
	add_child(_model)
	_anim = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim:
		for n in ["Walk", "Ring", "Idle"]:
			if _anim.has_animation(n):
				_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		_play("Walk")
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.55
	sh.height = 1.2
	cs.shape = sh
	cs.position.y = 0.65
	add_child(cs)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.4, 0.35)
	light.light_energy = 0.8
	light.omni_range = 2.5
	light.position.y = 0.8
	add_child(light)
	body_entered.connect(_on_body)


func _physics_process(delta: float) -> void:
	if _dead:
		return
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
	var length := point_a.distance_to(point_b)
	if length > 0.01:
		_t += _dir * speed * delta / length
		if _t >= 1.0 or _t <= 0.0:
			_t = clampf(_t, 0.0, 1.0)
			_dir = -_dir
		position = point_a.lerp(point_b, _t)
		var face := (point_b - point_a) * _dir
		_model.rotation.y = lerp_angle(_model.rotation.y, atan2(face.x, face.z), 1.0 - exp(-8.0 * delta))
	# ring and shake when the player is near
	var near := _player != null and _player.global_position.distance_to(global_position) < 4.0
	_ring_cd -= delta
	if near:
		_play("Ring")
		_model.position.y = absf(sin(Time.get_ticks_msec() * 0.03)) * 0.06
		if _ring_cd <= 0.0:
			Sfx.play("ring", 0.05, -14.0)
			_ring_cd = 0.9
	else:
		_play("Walk" if length > 0.01 else "Idle")
		_model.position.y = lerpf(_model.position.y, 0.0, 0.2)
	for b in get_overlapping_bodies():
		_on_body(b)


func _on_body(body) -> void:
	if _dead or not body.is_in_group("player"):
		return
	var above: bool = body.global_position.y > global_position.y + 0.7 and body.velocity.y < 1.0
	if above:
		_dead = true
		set_deferred("monitoring", false)
		body.bounce(11.0)
		Sfx.play("stomp")
		stomped.emit(global_position + Vector3(0, 1.2, 0))
		if _anim:
			_anim.pause()
		var tw := create_tween()
		tw.tween_property(_model, "scale", Vector3(1.8, 0.2, 1.8) * 1.2, 0.12)
		tw.tween_interval(0.4)
		tw.tween_property(_model, "scale", Vector3.ZERO, 0.25)
		tw.tween_callback(queue_free)
	elif not body.is_invulnerable():
		body.hurt(global_position)


func _play(n: String) -> void:
	if _anim and _anim.has_animation(n) and _anim.current_animation != n:
		_anim.play(n, 0.15)
