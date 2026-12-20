extends Node
## Persistent player settings (volumes, camera sensitivity, fullscreen).

const PATH := "user://settings.cfg"

var music := 0.8
var sfx := 1.0
var sensitivity := 1.0
var fullscreen := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var cf := ConfigFile.new()
	if cf.load(PATH) == OK:
		music = float(cf.get_value("audio", "music", music))
		sfx = float(cf.get_value("audio", "sfx", sfx))
		sensitivity = float(cf.get_value("input", "sensitivity", sensitivity))
		fullscreen = bool(cf.get_value("video", "fullscreen", fullscreen))
	apply.call_deferred()


func apply() -> void:
	var sfx_node := get_node_or_null("/root/Sfx")
	if sfx_node:
		sfx_node.set_volumes(sfx, music)
	if DisplayServer.get_name() != "headless":
		var is_fs := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
		if fullscreen and not is_fs:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		elif not fullscreen and is_fs:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


func save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("audio", "music", music)
	cf.set_value("audio", "sfx", sfx)
	cf.set_value("input", "sensitivity", sensitivity)
	cf.set_value("video", "fullscreen", fullscreen)
	cf.save(PATH)
