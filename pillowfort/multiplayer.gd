extends Node
## Real-time online multiplayer rooms (synced into games by Pillowfort).
##
## Registered as the `PillowfortMultiplayer` autoload singleton. Each browser
## tab gets a distinct `uid` for two-tab or cross-device testing.
## Limits: plain JSON payloads <= 8 KB; state writes are throttled to 20 Hz.
##
## Every async method returns a Dictionary:
##   `{ "ok": true, "data": <Variant>, "error": "" }` on success, or
##   `{ "ok": false, "data": null, "error": "<message>" }` on failure.
## Outside the browser (such as headless checks), calls safely return an error
## or empty session without crashing.
##
## JSON boundary: room snapshots and `data` values are JSON round-tripped, so
## they arrive as untyped `Array`/`Dictionary` values, every number is a
## `float`, and Dictionary keys are Strings. Convert with `to_dict_array`,
## `to_string_array`, `to_int`, and `to_vector2` before passing values to typed
## variables, parameters, or signals (an untyped `Array` cannot be passed to an
## `Array[Dictionary]` parameter). Send only plain JSON values: encode `Vector2`
## with `vector2_to_dict` and `Color` as plain numbers or a hex String before
## writing them. `get_roster` lists room participants and `on_event` delivers
## each emitted event once.

signal room_updated(snapshot: Variant, room_code: String)

const _BRIDGE_GLOBAL := "pillowfortGodotBridge"

var _bridge: JavaScriptObject
var _bridge_checked := false
var _next_request_id := 1
var _pending_callbacks: Dictionary = {}
var _room_sub_id := 0
var _room_callback: JavaScriptObject
var _room_listeners: Array[Callable] = []


class _PendingRequest extends RefCounted:
	signal completed(result: Dictionary)
	var done := false
	var result: Dictionary = {}

	func resolve(res: Dictionary) -> void:
		if done:
			return
		done = true
		result = res
		completed.emit(res)


func _ready() -> void:
	_ensure_room_subscription()


func _exit_tree() -> void:
	var bridge := _get_bridge()
	if bridge != null and _room_sub_id != 0:
		bridge.mpUnsubscribe(_room_sub_id)
		_room_sub_id = 0
	_room_callback = null
	_room_listeners.clear()
	_pending_callbacks.clear()


## Creates a room, sets URL `?room=` code, and resolves with session metadata
## (`roomCode`, `inviteUrl`, `uid`, `role`).
## Optional keys in `options`: `roomCode` (String), `initialState` (Dictionary).
func create_room(options: Dictionary = {}) -> Dictionary:
	_ensure_room_subscription()
	return await _call_bridge("createRoom", {"options": options})


## Joins `room_code`, sets URL `?room=` code, and resolves with session metadata
## plus `roomData`. Optional keys in `options`: `claimGuestSlot` (bool),
## `initialPlayerState` (Dictionary).
func join_room(room_code: String, options: Dictionary = {}) -> Dictionary:
	_ensure_room_subscription()
	return await _call_bridge("joinRoom", {"roomCode": room_code, "options": options})


## Leaves the active room and clears the player's slot.
func leave_room() -> Dictionary:
	return await _call_bridge("leaveRoom", {})


## Reads `?room=` code from the page URL (`data` is String or null) for auto-join.
func get_url_room_code() -> Dictionary:
	return await _call_bridge("getUrlRoomCode", {})


## Copies shareable `?room=` URL to clipboard (shows toast) and returns
## `{ "roomCode": String, "inviteUrl": String }` in `data`.
func copy_invite_link(room_code: String = "") -> Dictionary:
	var args: Dictionary = {}
	if not room_code.is_empty():
		args["roomCode"] = room_code
	return await _call_bridge("copyInviteLink", args)


## Updates the 2-player host avatar channel (`snapshot.host`).
func set_host_state(data: Dictionary) -> Dictionary:
	return await _call_bridge("setHostState", {"data": data})


## Updates the 2-player guest avatar channel (`snapshot.guest`).
func set_guest_state(data: Dictionary) -> Dictionary:
	return await _call_bridge("setGuestState", {"data": data})


## Updates shared 2-player world state (`snapshot.state`).
func set_room_state(data: Dictionary) -> Dictionary:
	return await _call_bridge("setRoomState", {"data": data})


## Updates N-player per-participant state (`snapshot.players[uid]`).
func set_player_state(data: Dictionary) -> Dictionary:
	return await _call_bridge("setPlayerState", {"data": data})


## Writes a discrete one-shot event `{ ...data, _ts }` to `snapshot.events[uid]`.
func emit_event(data: Dictionary) -> Dictionary:
	return await _call_bridge("emitEvent", {"data": data})


## Sets `snapshot.meta.status` (e.g. `"waiting"`, `"playing"`, `"finished"`).
func update_status(status: String) -> Dictionary:
	return await _call_bridge("updateStatus", {"status": status})


## Subscribes `callback(snapshot, room_code)` to live room snapshots (`null` if
## closed) and returns a `Callable` that unsubscribes it. Alternatively connect
## to the `room_updated` signal directly.
func on_room_update(callback: Callable) -> Callable:
	if not callback.is_valid():
		return func() -> void: pass
	_ensure_room_subscription()
	_room_listeners.append(callback)
	return func() -> void:
		_room_listeners.erase(callback)


## Returns synchronous cached room metadata:
## `{ "roomCode": Variant, "inviteUrl": Variant, "uid": Variant, "role": Variant }`.
func get_session() -> Dictionary:
	var bridge := _get_bridge()
	if bridge == null:
		return {"roomCode": null, "inviteUrl": null, "uid": null, "role": null}
	var raw_session: Variant = bridge.mpGetSession()
	if raw_session != null:
		var session_json := str(raw_session)
		if not session_json.is_empty() and session_json != "null":
			var parsed: Variant = JSON.parse_string(session_json)
			if parsed is Dictionary:
				return parsed
	return {"roomCode": null, "inviteUrl": null, "uid": null, "role": null}


## Subscribes `callback(uid: String, data: Dictionary)` to discrete events from
## `snapshot.events` and returns a `Callable` that unsubscribes it. Fires once
## per new event per uid (an event is new when its `_ts` changes); `data`
## includes `_ts`. Events already present in the first snapshot after
## subscribing are treated as seen, and a `null` snapshot (room closed) resets
## tracking. Skips the local player's own events unless `include_self` is true.
func on_event(callback: Callable, include_self: bool = false) -> Callable:
	if not callback.is_valid():
		return func() -> void: pass
	# Shared by reference with the listener lambda below.
	var tracker := {"initialized": false, "room_code": "", "seen": {}}
	var listener := func(snapshot: Variant, room_code: String) -> void:
		_dispatch_events(snapshot, room_code, tracker, callback, include_self)
	return on_room_update(listener)


## Returns the unique uids in a room `snapshot`: `meta.hostUid`,
## `meta.guestUid`, then sorted `members` keys, then sorted `players` keys.
## Returns `[]` if `snapshot` is not a Dictionary.
func get_roster(snapshot: Variant) -> Array[String]:
	var roster: Array[String] = []
	if not snapshot is Dictionary:
		return roster
	var meta: Variant = snapshot.get("meta")
	if meta is Dictionary:
		for key in ["hostUid", "guestUid"]:
			var uid: Variant = meta.get(key)
			if uid is String and not uid.is_empty() and not roster.has(uid):
				roster.append(uid)
	for section in ["members", "players"]:
		var entries: Variant = snapshot.get(section)
		if not entries is Dictionary:
			continue
		var uids: Array[String] = []
		for key in entries.keys():
			uids.append(str(key))
		uids.sort()
		for uid in uids:
			if not uid.is_empty() and not roster.has(uid):
				roster.append(uid)
	return roster


## Converts a snapshot value to `Array[Dictionary]`. Accepts an `Array` or a
## Dictionary with integer keys (values ordered by key); skips non-Dictionary
## elements. Returns `[]` for anything else.
func to_dict_array(value: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item in _to_untyped_array(value):
		if item is Dictionary:
			result.append(item)
	return result


## Converts a snapshot value to `Array[String]`. Accepts an `Array` or a
## Dictionary with integer keys (values ordered by key); converts elements with
## `str()` and skips `null`. Returns `[]` for anything else.
func to_string_array(value: Variant) -> Array[String]:
	var result: Array[String] = []
	for item in _to_untyped_array(value):
		if item != null:
			result.append(str(item))
	return result


## Converts a snapshot number (`int`, `float`, or numeric String) to `int`,
## returning `default_value` otherwise.
func to_int(value: Variant, default_value: int = 0) -> int:
	if value is int:
		return value
	if value is float:
		return int(value) if is_finite(value) else default_value
	if value is String:
		if value.is_valid_int():
			return value.to_int()
		if value.is_valid_float() and is_finite(value.to_float()):
			return int(value.to_float())
	return default_value


## Converts a snapshot value (`{"x": x, "y": y}` Dictionary or `[x, y]` Array)
## to `Vector2`, returning `default_value` otherwise.
func to_vector2(value: Variant, default_value: Vector2 = Vector2.ZERO) -> Vector2:
	if value is Vector2:
		return value
	var x: Variant = null
	var y: Variant = null
	if value is Dictionary:
		x = value.get("x")
		y = value.get("y")
	elif value is Array and value.size() >= 2:
		x = value[0]
		y = value[1]
	if (x is float or x is int) and (y is float or y is int):
		return Vector2(x, y)
	return default_value


## Encodes `value` as a JSON-safe `{"x": float, "y": float}` Dictionary.
func vector2_to_dict(value: Vector2) -> Dictionary:
	return {"x": float(value.x), "y": float(value.y)}


func _to_untyped_array(value: Variant) -> Array:
	if value is Array:
		return value
	if not value is Dictionary:
		return []
	var indexed: Dictionary = {}
	for key in value.keys():
		var key_text := str(key)
		if not key_text.is_valid_int():
			return []
		indexed[key_text.to_int()] = value[key]
	var indices: Array = indexed.keys()
	indices.sort()
	var result: Array = []
	for index in indices:
		result.append(indexed[index])
	return result


func _dispatch_events(
	snapshot: Variant,
	room_code: String,
	tracker: Dictionary,
	callback: Callable,
	include_self: bool,
) -> void:
	var seen: Dictionary = tracker["seen"]
	if not snapshot is Dictionary or room_code != tracker["room_code"]:
		seen.clear()
		tracker["initialized"] = false
		tracker["room_code"] = room_code
	if not snapshot is Dictionary:
		return
	var events: Variant = snapshot.get("events")
	if not events is Dictionary:
		events = {}
	var fire := bool(tracker["initialized"])
	tracker["initialized"] = true
	var local_uid := ""
	if fire and not include_self:
		var session_uid: Variant = get_session().get("uid")
		local_uid = str(session_uid) if session_uid != null else ""
	for key in events.keys():
		var data: Variant = events[key]
		if not data is Dictionary:
			continue
		var uid := str(key)
		var ts := str(data.get("_ts"))
		if seen.has(uid) and seen[uid] == ts:
			continue
		seen[uid] = ts
		if not fire or (not include_self and uid == local_uid):
			continue
		if callback.is_valid():
			callback.call(uid, data)


func _get_bridge() -> JavaScriptObject:
	if _bridge_checked:
		return _bridge
	_bridge_checked = true
	if OS.has_feature("web"):
		_bridge = JavaScriptBridge.get_interface(_BRIDGE_GLOBAL)
	return _bridge


func _ensure_room_subscription() -> void:
	if _room_sub_id != 0:
		return
	var bridge := _get_bridge()
	if bridge == null:
		return
	_room_callback = JavaScriptBridge.create_callback(_on_js_room_update)
	_room_sub_id = int(bridge.mpSubscribe(_room_callback))


func _on_js_room_update(js_args: Array) -> void:
	var raw_snapshot: Variant = js_args[0] if js_args.size() > 0 else null
	var snapshot_json := str(raw_snapshot) if raw_snapshot != null else "null"
	var raw_room_code: Variant = js_args[1] if js_args.size() > 1 else null
	var room_code := str(raw_room_code) if raw_room_code != null else ""
	var snapshot: Variant = null
	if snapshot_json != "" and snapshot_json != "null":
		snapshot = JSON.parse_string(snapshot_json)
	room_updated.emit(snapshot, room_code)
	for listener in _room_listeners.duplicate():
		if listener.is_valid():
			listener.call(snapshot, room_code)


func _call_bridge(method: String, args: Dictionary) -> Dictionary:
	var bridge := _get_bridge()
	if bridge == null:
		return {"ok": false, "data": null, "error": "Multiplayer bridge unavailable"}
	var req := _PendingRequest.new()
	var req_id := _next_request_id
	_next_request_id += 1
	var cb := JavaScriptBridge.create_callback(func(js_args: Array) -> void:
		_pending_callbacks.erase(req_id)
		var raw_arg: Variant = js_args[0] if js_args.size() > 0 else null
		var raw := str(raw_arg) if raw_arg != null else ""
		req.resolve(_parse_result(raw))
	)
	_pending_callbacks[req_id] = cb
	bridge.mpCall(method, JSON.stringify(args), cb)
	if not req.done:
		await req.completed
	return req.result


func _parse_result(raw: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(raw) if not raw.is_empty() else null
	if parsed is Dictionary:
		return {
			"ok": bool(parsed.get("ok", false)),
			"data": parsed.get("data", null),
			"error": str(parsed.get("error", "")),
		}
	return {"ok": false, "data": null, "error": "Malformed multiplayer bridge response"}
