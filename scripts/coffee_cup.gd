extends Area3D
## Jittery to-go coffee cup: hops back and forth on its patrol, and gets extra twitchy
## (faster, bouncier hops) when the player is close. Stomp it from above to flatten it!
const ResCache := preload("res://scripts/res_cache.gd")

signal stomped(pos: Vector3)

var point_a := Vector3.ZERO
var point_b := Vector3.ZERO
var speed := 1.8
var _t := 0.0
var _dir := 1.0
var _model: Node3D
var _anim: AnimationPlayer
var _dead := false
var _player: Node3D
var _hop_cd := 0.0

const MODEL_SCALE := 1.15


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	position = point_a
	var ps := ResCache.scene("res://assets/models/coffee_cup.glb")
	if ps:
		_model = ps.instantiate() as Node3D
	if _model == null:
		_model = Node3D.new()
	_model.scale = Vector3.ONE * MODEL_SCALE
	add_child(_model)
	_anim = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim:
		for n in ["Hop", "Idle"]:
			if _anim.has_animation(n):
				_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		if _anim.has_animation("Hop"):
			_anim.play("Hop")
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.5
	sh.height = 1.15
	cs.shape = sh
	cs.position.y = 0.6
	add_child(cs)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.8, 0.55)
	light.light_energy = 0.6
	light.omni_range = 2.5
	light.position.y = 0.9
	add_child(light)
	body_entered.connect(_on_body)


func _physics_process(delta: float) -> void:
	if _dead:
		return
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
	var near := _player != null and _player.global_position.distance_to(global_position) < 4.5
	var spd := speed * (1.6 if near else 1.0)
	if _anim and _anim.current_animation == "Hop":
		_anim.speed_scale = 1.5 if near else 1.0
	var length := point_a.distance_to(point_b)
	if length > 0.01:
		_t += _dir * spd * delta / length
		if _t >= 1.0 or _t <= 0.0:
			_t = clampf(_t, 0.0, 1.0)
			_dir = -_dir
		position = point_a.lerp(point_b, _t)
		var face := (point_b - point_a) * _dir
		_model.rotation.y = lerp_angle(_model.rotation.y, atan2(face.x, face.z), 1.0 - exp(-8.0 * delta))
	# little hop "slosh" sound now and then when close
	_hop_cd -= delta
	if near and _hop_cd <= 0.0:
		Sfx.play("land", 0.25, -16.0)
		_hop_cd = 0.6
	for b in get_overlapping_bodies():
		_on_body(b)


func _on_body(body) -> void:
	if _dead or not body.is_in_group("player"):
		return
	var above: bool = body.global_position.y > global_position.y + 0.75 and body.velocity.y < 1.0
	if above:
		_dead = true
		set_deferred("monitoring", false)
		body.bounce(11.0)
		Sfx.play("stomp")
		stomped.emit(global_position + Vector3(0, 1.2, 0))
		if _anim:
			_anim.pause()
		var tw := create_tween()
		tw.tween_property(_model, "scale", Vector3(1.8, 0.2, 1.8) * MODEL_SCALE, 0.12)
		tw.tween_interval(0.4)
		tw.tween_property(_model, "scale", Vector3.ZERO, 0.25)
		tw.tween_callback(queue_free)
	elif not body.is_invulnerable():
		body.hurt(global_position)
