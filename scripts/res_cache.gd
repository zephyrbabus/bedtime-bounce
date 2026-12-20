extends RefCounted
## Process-wide resource cache. Godot's ResourceLoader cache only keeps a resource alive while
## something references it, so every star / enemy that did `load(...).instantiate()` and
## dropped the PackedScene forced a fresh disk load + decode (~0.2 s each, far slower on
## the web). That stalled level builds for 20+ seconds, which showed up as a frozen grey
## screen when switching to Dream Island. Holding the references here (static, so it also
## survives reload_current_scene) makes each model load exactly once.

static var _res: Dictionary = {}


static func res(path: String) -> Resource:
	var r: Resource = _res.get(path)
	if r == null:
		r = load(path)
		_res[path] = r
	return r


static func scene(path: String) -> PackedScene:
	return res(path) as PackedScene


static func instance(path: String) -> Node:
	return scene(path).instantiate()
