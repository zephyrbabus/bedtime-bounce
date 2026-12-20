extends Node3D
## The bouncy, fluffy cloud bridge that Pip "draws" into existence at the EDIT stop.
## grow(a, b) pops puffs in one after another from a to b, then makes the deck solid.
## Puffs squish and wobble under Pip's feet.
const ResCache := preload("res://scripts/res_cache.gd")

signal finished

const WIDTH := 3.2
const DECK_WIDTH := 4.0  # walkable width, a bit wider than the visual puffs for forgiveness
const ARCH := 1.2

var _puffs: Array[Node3D] = []
var _body: StaticBody3D
var _t := 0.0
var _player: Node3D


func grow(a: Vector3, b: Vector3, dur := 1.6) -> void:
	# 1) the solid deck first, so Pip can always cross even if visuals have trouble
	_build_deck(a, b)
	# 2) guaranteed completion signal (node-bound tween)
	_after(dur + 0.4, func(): finished.emit())
	# 3) visuals
	_build_puffs(a, b, dur)


func _build_deck(a: Vector3, b: Vector3) -> void:
	var span: Vector3 = b - a
	var arch: float = ARCH
	_body = StaticBody3D.new()
	_body.name = "Deck"
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	var segs: int = 10
	for i in segs:
		var k0: float = float(i) / segs
		var k1: float = float(i + 1) / segs
		var p0: Vector3 = a.lerp(b, k0) + Vector3.UP * sin(k0 * PI) * arch
		var p1: Vector3 = a.lerp(b, k1) + Vector3.UP * sin(k1 * PI) * arch
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(DECK_WIDTH, 0.4, (p1 - p0).length() + 0.25)
		cs.shape = bs
		cs.basis = Basis.looking_at(p1 - p0, Vector3.UP)
		cs.position = (p0 + p1) * 0.5 - Vector3(0, 0.2, 0)
		_body.add_child(cs)
	# flat landing pads reaching back onto each island so the seam at the cliff edge is solid
	var dir: Vector3 = Vector3(span.x, 0.0, span.z).normalized()
	for end: Array in [[a, -dir], [b, dir]]:
		var e: Vector3 = end[0]
		var out: Vector3 = end[1]
		var pad := CollisionShape3D.new()
		var pbs := BoxShape3D.new()
		pbs.size = Vector3(DECK_WIDTH, 0.4, 2.5)
		pad.shape = pbs
		pad.basis = Basis.looking_at(dir, Vector3.UP)
		pad.position = e + out * 1.0 - Vector3(0, 0.2, 0)
		_body.add_child(pad)


func _make_puff(cloud_scene: PackedScene, mat: Material) -> Node3D:
	if cloud_scene != null:
		var inst: Node = cloud_scene.instantiate()
		if inst is Node3D:
			return inst as Node3D
		if inst:
			inst.free()
	# fallback: a soft squashed sphere so the bridge is still visible
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.8
	sm.height = 1.2
	mi.mesh = sm
	mi.material_override = mat
	return mi


func _build_puffs(a: Vector3, b: Vector3, dur: float) -> void:
	var cloud_scene: PackedScene = ResCache.scene("res://assets/models/cloud.glb")
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.95, 1.0)
	mat.roughness = 1.0
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.75, 0.95)
	mat.emission_energy_multiplier = 0.3
	var span: Vector3 = b - a
	var n: int = maxi(int(span.length() / 1.25), 4)
	var right: Vector3 = span.normalized().cross(Vector3.UP).normalized()
	var arch: float = ARCH
	for i in n + 1:
		var k: float = float(i) / n
		for side: float in [-0.75, 0.75]:
			var c: Node3D = _make_puff(cloud_scene, mat)
			var p: Vector3 = a.lerp(b, k) + Vector3.UP * (sin(k * PI) * arch - 0.35) + right * side * WIDTH * 0.5
			c.position = p + Vector3(randf_range(-0.2, 0.2), randf_range(-0.1, 0.1), randf_range(-0.2, 0.2))
			c.rotation.y = randf() * TAU
			var s: float = randf_range(0.85, 1.1)
			c.set_meta("s", s)
			c.set_meta("ph", randf() * TAU)
			c.set_meta("squish", 0.0)
			c.scale = Vector3.ONE * 0.01
			_tint(c, mat)
			add_child(c)
			_puffs.append(c)
			var tw := c.create_tween()
			tw.tween_interval(dur * k)
			tw.tween_callback(func(): Sfx.play("pop", 0.15, -14.0))
			tw.tween_property(c, "scale", Vector3(s, s * 0.75, s), 0.55).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
			tw.tween_callback(c.set_meta.bind("grown", true))
	# sparkly light along the bridge
	for k: float in [0.25, 0.75]:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.7, 0.95)
		l.light_energy = 0.9
		l.omni_range = 6.0
		l.position = a.lerp(b, k) + Vector3.UP * 2.2
		add_child(l)


func _tint(n: Node, mat: Material) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).material_override = mat
	for c in n.get_children():
		_tint(c, mat)


func _process(delta: float) -> void:
	_t += delta
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	for c in _puffs:
		if not is_instance_valid(c) or not bool(c.get_meta("grown", false)):
			continue
		var s: float = c.get_meta("s")
		var sq: float = c.get_meta("squish")
		var target := 0.0
		if _player:
			var d := Vector2(c.global_position.x - _player.global_position.x, c.global_position.z - _player.global_position.z).length()
			if d < 1.8 and absf(_player.global_position.y - c.global_position.y) < 1.6:
				target = 1.0 - d / 1.8
		sq = lerpf(sq, target, 1.0 - exp(-10.0 * delta))
		c.set_meta("squish", sq)
		var wob := 0.05 * sin(_t * 2.4 + float(c.get_meta("ph")))
		c.scale = Vector3(s * (1.0 + wob + sq * 0.18), s * 0.75 * (1.0 - wob - sq * 0.3), s * (1.0 + wob + sq * 0.18))


## Node-bound delay (dies with this node, so nothing fires after a level switch).
func _after(t: float, f: Callable) -> void:
	var tw := create_tween()
	tw.tween_interval(t)
	tw.tween_callback(f)


func _sleep(t: float) -> Signal:
	var tw := create_tween()
	tw.tween_interval(t)
	return tw.finished
