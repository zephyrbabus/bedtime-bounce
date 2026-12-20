extends CanvasLayer
## All of Bedtime Bounce's screens: cinematic title, HUD, pause, end-of-night results and modals
## (How to Play, Settings, Credits). Main drives the game state through the public API and
## listens to the signals below.

signal play_pressed
signal resume_pressed
signal restart_pressed
signal menu_pressed
signal level_pressed(level: int)

const Kit := preload("res://scripts/ui/ui_kit.gd")
const DreamButton := preload("res://scripts/ui/dream_button.gd")
const CloudCard := preload("res://scripts/ui/cloud_card.gd")
const DreamFx := preload("res://scripts/ui/dream_fx.gd")
const Hud := preload("res://scripts/ui/hud.gd")

enum TitlePhase { NONE, ATTRACT, MENU, LEAVING }

var root: Control
var hud: Hud
var title_phase := TitlePhase.NONE

# title
var _title: Control
var _shade_left: TextureRect
var _shade_bottom: TextureRect
var _bars: Array[ColorRect] = []
var _logo_anchor: Control
var _logo: TextureRect
var _prompt: Control
var _menu: VBoxContainer
var _menu_buttons: Array[Button] = []
var _footer: Control
var _fade: ColorRect
var _title_fx: Control
var _t := 0.0

# overlays
var _pause: Control
var _pause_card: Control
var _pause_stats: HBoxContainer
var _end: Control
var _end_card: Control
var _modal_root: Control
var _modal_stack: Array[Control] = []
var _focus_stack: Array[Control] = []


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Kit.make_theme()
	add_child(root)
	hud = Hud.new()
	hud.visible = false
	root.add_child(hud)
	_build_title()
	_pause = _overlay_root()
	_end = _overlay_root()
	_modal_root = Control.new()
	_modal_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_modal_root)
	_fade = ColorRect.new()
	_fade.color = Color(0.03, 0.02, 0.08)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 0.0
	root.add_child(_fade)
	root.resized.connect(_layout_title)


func _process(delta: float) -> void:
	_t += delta
	if _title.visible and _logo:
		# gentle "breathing" float on the logo
		_logo.position.y = sin(_t * 1.3) * 8.0
		_logo.rotation = sin(_t * 0.9) * 0.015
		var s := 1.0 + sin(_t * 1.3 + 0.6) * 0.012
		_logo.scale = Vector2(s, 1.0 / s)
		if title_phase == TitlePhase.ATTRACT:
			_prompt.modulate.a = 0.55 + 0.45 * sin(_t * 3.0)


func _unhandled_input(event: InputEvent) -> void:
	# Modals: back out with Esc / B / pause.
	if not _modal_stack.is_empty():
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
			close_modal()
			get_viewport().set_input_as_handled()
		return
	if title_phase == TitlePhase.ATTRACT:
		var go := event.is_action_pressed("ui_accept") or event.is_action_pressed("jump")
		go = go or (event is InputEventMouseButton and event.pressed)
		go = go or (event is InputEventJoypadButton and event.pressed)
		if go:
			get_viewport().set_input_as_handled()
			_enter_menu()


# ================================================================== title
func _gradient_tex(c0: Color, c1: Color, horizontal: bool) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, c0)
	g.set_color(1, c1)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256 if horizontal else 8
	gt.height = 8 if horizontal else 256
	gt.fill_from = Vector2.ZERO
	gt.fill_to = Vector2(1, 0) if horizontal else Vector2(0, 1)
	return gt


func _build_title() -> void:
	_title = Control.new()
	_title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.visible = false
	root.add_child(_title)

	_shade_left = TextureRect.new()
	_shade_left.texture = _gradient_tex(Color(0.06, 0.04, 0.18, 0.82), Color(0.06, 0.04, 0.18, 0.0), true)
	_shade_left.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shade_left.stretch_mode = TextureRect.STRETCH_SCALE
	_shade_left.anchor_bottom = 1.0
	_shade_left.anchor_right = 0.62
	_shade_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade_left.modulate.a = 0.0
	_title.add_child(_shade_left)

	_shade_bottom = TextureRect.new()
	_shade_bottom.texture = _gradient_tex(Color(0.06, 0.04, 0.18, 0.0), Color(0.06, 0.04, 0.18, 0.7), false)
	_shade_bottom.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shade_bottom.stretch_mode = TextureRect.STRETCH_SCALE
	_shade_bottom.anchor_top = 0.6
	_shade_bottom.anchor_right = 1.0
	_shade_bottom.anchor_bottom = 1.0
	_shade_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_child(_shade_bottom)

	_title_fx = DreamFx.new()
	_title.add_child(_title_fx)

	# cinematic letterbox bars (retract when the menu opens)
	for i in 2:
		var b := ColorRect.new()
		b.color = Color(0.03, 0.02, 0.09)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.anchor_right = 1.0
		if i == 1:
			b.anchor_top = 1.0
			b.anchor_bottom = 1.0
		_title.add_child(b)
		_bars.append(b)

	_logo_anchor = Control.new()
	_logo_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_child(_logo_anchor)
	_logo = TextureRect.new()
	_logo.texture = Kit.tex("logo")
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_logo_anchor.add_child(_logo)
	_logo_anchor.resized.connect(func(): _logo.pivot_offset = _logo_anchor.size * 0.5)

	# "Press Space / Enter to Dream"
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 10)
	ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ph.add_child(Kit.label("Rüyaya geçmek için", 24, Kit.CREAM, 7))
	ph.add_child(Kit.keycap("Space", 20))
	ph.add_child(Kit.label("veya", 22, Kit.LAVENDER_SOFT, 6))
	ph.add_child(Kit.keycap("Enter", 20))
	ph.add_child(Kit.label("tuşuna bas", 24, Kit.GOLD_LIGHT, 7))
	_prompt = ph
	_title.add_child(_prompt)

	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", 14)
	_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_child(_menu)
	var items := [
		["Rüyaya Başla", DreamButton.Variant.PRIMARY, "icon_star", func(): _on_play()],
		["Nasıl Oynanır", DreamButton.Variant.SECONDARY, "icon_sheep_sleep", func(): open_controls()],
		["Ayarlar", DreamButton.Variant.SECONDARY, "icon_moon", func(): open_settings()],
		["Emeği Geçenler", DreamButton.Variant.SECONDARY, "icon_pillow", func(): open_credits()],
	]
	if not OS.has_feature("web"):
		items.append(["Çıkış", DreamButton.Variant.GHOST, "", func(): get_tree().quit()])
	for it in items:
		var b: Button = DreamButton.make(it[0], it[1], it[2], 330.0)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.pressed.connect(it[3])
		_menu.add_child(b)
		_menu_buttons.append(b)
	for i in _menu_buttons.size():
		var b := _menu_buttons[i]
		b.focus_neighbor_top = b.get_path_to(_menu_buttons[(i - 1 + _menu_buttons.size()) % _menu_buttons.size()])
		b.focus_neighbor_bottom = b.get_path_to(_menu_buttons[(i + 1) % _menu_buttons.size()])
	_menu.visible = false

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(Kit.keycap("↑", 14))
	foot.add_child(Kit.keycap("↓", 14))
	foot.add_child(Kit.label("Seç", 16, Kit.LAVENDER_SOFT, 5))
	var sp := Control.new()
	sp.custom_minimum_size.x = 10
	foot.add_child(sp)
	foot.add_child(Kit.keycap("Enter", 14))
	foot.add_child(Kit.label("Onayla", 16, Kit.LAVENDER_SOFT, 5))
	_footer = foot
	_footer.modulate.a = 0.0
	_title.add_child(_footer)


func _logo_rect(phase: TitlePhase) -> Rect2:
	var vs := root.size
	var aspect := 1400.0 / 702.0
	if phase == TitlePhase.ATTRACT:
		var w := minf(vs.x * 0.62, minf(940.0, vs.y * 0.62 * aspect))
		return Rect2(Vector2((vs.x - w) * 0.5, vs.y * 0.4 - w / aspect * 0.5), Vector2(w, w / aspect))
	var w2 := clampf(minf(vs.x * 0.38, vs.y * 0.34 * aspect), 320.0, 620.0)
	return Rect2(Vector2(maxf(vs.x * 0.055, 32.0), vs.y * 0.07), Vector2(w2, w2 / aspect))


func _layout_title() -> void:
	if _title == null:
		return
	var vs := root.size
	var bar_h := vs.y * 0.085
	_bars[0].offset_bottom = bar_h if title_phase == TitlePhase.ATTRACT else 0.0
	_bars[1].offset_top = -bar_h if title_phase == TitlePhase.ATTRACT else 0.0
	if title_phase == TitlePhase.LEAVING:
		return
	var r := _logo_rect(title_phase)
	_logo_anchor.position = r.position
	_logo_anchor.size = r.size
	var left := r.position.x
	_menu.position = Vector2(left + 8.0, r.end.y + 24.0)
	_menu.size = _menu.get_combined_minimum_size()
	_prompt.size = _prompt.get_combined_minimum_size()
	_prompt.position = Vector2((vs.x - _prompt.size.x) * 0.5, vs.y - bar_h - _prompt.size.y - vs.y * 0.06)
	_footer.size = _footer.get_combined_minimum_size()
	_footer.position = Vector2(left + 8.0, vs.y - _footer.size.y - 22.0)


## Show the title in "attract" mode: fade from black, letterbox, big logo pop.
func show_title() -> void:
	title_phase = TitlePhase.ATTRACT
	_title.visible = true
	_menu.visible = false
	_layout_title.call_deferred()
	_fade.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_property(_fade, "modulate:a", 0.0, 1.4).set_trans(Tween.TRANS_SINE)
	_logo_anchor.modulate.a = 0.0
	_logo_anchor.scale = Vector2(0.7, 0.7)
	_prompt.modulate.a = 0.0
	var lt := create_tween().set_parallel(true)
	lt.tween_interval(0.5)
	lt.chain().tween_callback(func():
		_logo_anchor.pivot_offset = _logo_anchor.size * 0.5
		Sfx.play("whoosh", 0.0, -10.0))
	lt.chain().tween_property(_logo_anchor, "modulate:a", 1.0, 0.4)
	lt.parallel().tween_property(_logo_anchor, "scale", Vector2.ONE, 1.0).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _enter_menu() -> void:
	if title_phase != TitlePhase.ATTRACT:
		return
	title_phase = TitlePhase.MENU
	Sfx.play("confirm", 0.0, -6.0)
	var r := _logo_rect(TitlePhase.MENU)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_bars[0], "offset_bottom", 0.0, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_bars[1], "offset_top", 0.0, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_logo_anchor, "position", r.position, 0.75).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_logo_anchor, "size", r.size, 0.75).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_prompt, "modulate:a", 0.0, 0.2)
	tw.tween_property(_shade_left, "modulate:a", 1.0, 0.8)
	tw.tween_property(_footer, "modulate:a", 1.0, 0.6).set_delay(0.6)
	_logo_anchor.pivot_offset = r.size * 0.5
	tw.chain().tween_callback(func():
		_layout_title()
		_reveal_menu())


func _reveal_menu() -> void:
	_menu.visible = true
	_layout_title()
	var tw := create_tween().set_parallel(true)
	for i in _menu_buttons.size():
		var b := _menu_buttons[i]
		b.modulate.a = 0.0
		b.position.x = -60.0
		tw.tween_property(b, "modulate:a", 1.0, 0.3).set_delay(0.08 * i)
		tw.tween_property(b, "position:x", 0.0, 0.45).set_delay(0.08 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func(): Sfx.play("tick", 0.1, -16.0)).set_delay(0.08 * i)
	tw.chain().tween_callback(func(): (_menu_buttons[0] as DreamButton).focus_quietly())


func _on_play() -> void:
	if title_phase != TitlePhase.MENU or not _modal_stack.is_empty():
		return
	title_phase = TitlePhase.LEAVING
	Sfx.play("whoosh", 0.0, -6.0)
	for b in _menu_buttons:
		b.release_focus()
		b.disabled = true
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_logo_anchor, "modulate:a", 0.0, 0.45)
	tw.tween_property(_logo_anchor, "position:y", _logo_anchor.position.y - 80.0, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	for i in _menu_buttons.size():
		var b := _menu_buttons[i]
		tw.tween_property(b, "position:x", -420.0, 0.4).set_delay(0.04 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_property(_footer, "modulate:a", 0.0, 0.3)
	tw.tween_property(_shade_left, "modulate:a", 0.0, 0.9)
	tw.tween_property(_shade_bottom, "modulate:a", 0.0, 0.9)
	tw.tween_property(_title_fx, "modulate:a", 0.0, 0.9)
	tw.chain().tween_callback(func():
		_title.visible = false
		title_phase = TitlePhase.NONE)
	play_pressed.emit()


func skip_title() -> void:
	_title.visible = false
	title_phase = TitlePhase.NONE
	_fade.modulate.a = 1.0
	create_tween().tween_property(_fade, "modulate:a", 0.0, 0.6)


## Fade to black (used when switching levels); returns the tween so callers can chain.
func fade_out(t := 0.35) -> Tween:
	var tw := create_tween()
	tw.tween_property(_fade, "modulate:a", 1.0, t).set_trans(Tween.TRANS_SINE)
	return tw


func is_title_menu() -> bool:
	return title_phase == TitlePhase.MENU


# ================================================================== overlays
func _overlay_root() -> Control:
	var o := Control.new()
	o.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	o.mouse_filter = Control.MOUSE_FILTER_IGNORE
	o.visible = false
	root.add_child(o)
	return o


func _card_in(parent: Control, card: Control, backdrop := true) -> void:
	for c in parent.get_children():
		c.queue_free()
	if backdrop:
		var bd := Kit.blur_backdrop()
		bd.modulate.a = 0.0
		parent.add_child(bd)
		bd.create_tween().tween_property(bd, "modulate:a", 1.0, 0.25)
		var fx := DreamFx.new()
		fx.sparkle_count = 30
		fx.zzz_count = 6
		fx.orb_count = 0
		fx.intensity = 0.8
		parent.add_child(fx)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(cc)
	cc.add_child(card)
	parent.visible = true
	(card as CloudCard).pop_in.call_deferred(0.05)


func _heading(tex_name: String, max_w: float, max_h: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Kit.tex(tex_name)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var ts := t.texture.get_size()
	var s := minf(max_w / ts.x, max_h / ts.y)
	t.custom_minimum_size = ts * s
	t.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _vcard(sep := 14) -> Array:
	var card := CloudCard.new()
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", sep)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(vb)
	return [card, vb]


func _chain_focus(buttons: Array) -> void:
	for i in buttons.size():
		var b: Control = buttons[i]
		b.focus_neighbor_top = b.get_path_to(buttons[(i - 1 + buttons.size()) % buttons.size()])
		b.focus_neighbor_bottom = b.get_path_to(buttons[(i + 1) % buttons.size()])


func _stat_chip(icon_name: String, text: String, accent: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := Kit.style(Color(0.08, 0.06, 0.22, 0.75), 26, accent * Color(1, 1, 1, 0.7), 2)
	sb.content_margin_left = 8
	sb.content_margin_right = 16
	sb.content_margin_top = 2
	sb.content_margin_bottom = 4
	pc.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	pc.add_child(hb)
	hb.add_child(Kit.icon_holder(icon_name, 38))
	hb.add_child(Kit.label(text, 22, Kit.CREAM, 6))
	return pc


## Pause menu. `info` = {stars, sheep, sheep_needed}
func show_pause(info: Dictionary) -> void:
	var cv := _vcard(12)
	var card: Control = cv[0]
	var vb: VBoxContainer = cv[1]
	_pause_card = card
	vb.add_child(_heading("head_pause", 420, 100))
	vb.add_child(Kit.label("Şşş... Pip dinleniyor.", 20, Kit.LAVENDER_SOFT, 5))
	var stats := HBoxContainer.new()
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	stats.add_theme_constant_override("separation", 12)
	stats.add_child(_stat_chip("icon_star", str(info.stars), Kit.GOLD))
	stats.add_child(_stat_chip("icon_sheep_awake", str(info.sheep), Kit.LAVENDER_SOFT))
	vb.add_child(stats)
	var gap := Control.new()
	gap.custom_minimum_size.y = 4
	vb.add_child(gap)
	var btns: Array = []
	var defs := [
		["Devam Et", DreamButton.Variant.PRIMARY, "icon_star", func(): resume_pressed.emit()],
		["Nasıl Oynanır", DreamButton.Variant.SECONDARY, "icon_sheep_sleep", func(): open_controls()],
		["Ayarlar", DreamButton.Variant.SECONDARY, "icon_moon", func(): open_settings()],
		["Geceyi Yeniden Başlat", DreamButton.Variant.SECONDARY, "icon_pillow", func(): restart_pressed.emit()],
		["Ana Menü", DreamButton.Variant.GHOST, "", func(): menu_pressed.emit()],
	]
	for d in defs:
		var b: Button = DreamButton.make(d[0], d[1], d[2], 320.0)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(d[3])
		vb.add_child(b)
		btns.append(b)
	_chain_focus(btns)
	_card_in(_pause, card)
	Sfx.play("back", 0.0, -10.0)
	(btns[0] as DreamButton).focus_quietly.call_deferred()


func hide_pause() -> void:
	close_all_modals()
	if not _pause.visible:
		return
	var old := _pause.get_children()
	for c in old:
		_pause.remove_child(c)
	var ghost := Control.new()
	ghost.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ghost)
	root.move_child(ghost, _pause.get_index())
	for c in old:
		ghost.add_child(c)
	_pause.visible = false
	var tw := ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, 0.18)
	tw.tween_callback(ghost.queue_free)


## End-of-level results: reveals how many stars were collected. data = {won, stars, sheep, sheep_needed, rank, rank_stars}
func show_end(data: Dictionary) -> void:
	var won: bool = data.won
	var cv := _vcard(14)
	var card: Control = cv[0]
	var vb: VBoxContainer = cv[1]
	_end_card = card
	vb.add_child(_heading("head_win" if won else "head_lose", 560, 110))
	var sub := "Pip rüyalar diyarına süzüldü. Tatlı rüyalar!" if won else "Çalar saatler ve kahve fincanları Pip'i uyandırdı..."
	if data.has("sub"):
		sub = data.sub
	vb.add_child(Kit.label(sub, 21, Kit.LAVENDER_SOFT, 5))

	# stats tray
	var tray := PanelContainer.new()
	var tsb := Kit.style(Color(0.07, 0.05, 0.2, 0.7), 26, Color(0.66, 0.58, 1.0, 0.35), 2)
	tsb.set_content_margin_all(18)
	tray.add_theme_stylebox_override("panel", tsb)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 10)
	tray.add_child(grid)
	vb.add_child(tray)

	var star_lbl := Kit.label("0", 28, Kit.GOLD_LIGHT, 8)
	_stat_row(grid, "icon_star", "Rüya Yıldızları", star_lbl)
	var sheep_lbl := Kit.label("0", 28, Kit.CREAM, 8)
	_stat_row(grid, "icon_sheep_awake", "Uykulu Koyunlar", sheep_lbl)

	# rank ribbon
	var rank_box: Control = null
	var rank_stars: Array[TextureRect] = []
	if won:
		var rb := VBoxContainer.new()
		rb.add_theme_constant_override("separation", 2)
		var sr := HBoxContainer.new()
		sr.alignment = BoxContainer.ALIGNMENT_CENTER
		sr.add_theme_constant_override("separation", 10)
		for i in 3:
			var h := Kit.icon_holder("icon_star", 56 if i == 1 else 46)
			var ic: TextureRect = h.get_child(0)
			ic.modulate = Color(0.3, 0.27, 0.5, 0.7)
			rank_stars.append(ic)
			sr.add_child(h)
		rb.add_child(sr)
		var ribbon := PanelContainer.new()
		ribbon.add_theme_stylebox_override("panel", Kit.pill(Kit.PINK, Color(0.75, 0.38, 0.55), Vector4(28, 4, 28, 6)))
		ribbon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ribbon.add_child(Kit.label(String(data.rank), 26, Kit.CREAM, 8))
		rb.add_child(ribbon)
		vb.add_child(rb)
		rank_box = ribbon
		ribbon.modulate.a = 0.0

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 16)
	var again: Button = DreamButton.make("Tekrar Oyna" if won else "Tekrar Dene", DreamButton.Variant.PRIMARY, "icon_star", 250.0)
	again.pressed.connect(func(): restart_pressed.emit())
	var menu: Button = DreamButton.make("Ana Menü", DreamButton.Variant.GHOST, "", 200.0)
	menu.pressed.connect(func(): menu_pressed.emit())
	hb.add_child(again)
	var row: Array = [again]
	if data.has("next_level"):
		var nl: int = data.next_level
		var next: Button = DreamButton.make(String(data.next_label), DreamButton.Variant.SECONDARY, "icon_moon", 250.0)
		next.pressed.connect(func(): level_pressed.emit(nl))
		hb.add_child(next)
		row.append(next)
	hb.add_child(menu)
	row.append(menu)
	for i in row.size():
		var b: Control = row[i]
		b.focus_neighbor_left = b.get_path_to(row[(i - 1 + row.size()) % row.size()])
		b.focus_neighbor_right = b.get_path_to(row[(i + 1) % row.size()])
	vb.add_child(hb)
	_card_in(_end, card)
	(again as DreamButton).focus_quietly.call_deferred()

	# --- celebratory reveal sequence
	var seq := card.create_tween()  # bound to the card: dies with it
	seq.tween_interval(0.55)
	var total_stars: int = data.stars
	var dur := clampf(total_stars * 0.05, 0.3, 1.4)
	seq.tween_method(func(v: float):
		var n := int(round(v))
		var txt := str(n)
		if star_lbl.text != txt:
			star_lbl.text = txt
			Sfx.play("tick", 0.15, -18.0), 0.0, float(total_stars), dur)
	seq.tween_callback(func(): _pop(star_lbl, 1.35))
	var sheep_n := int(data.sheep)
	if sheep_n > 0:
		seq.tween_interval(0.18)
		seq.tween_callback(func():
			sheep_lbl.text = str(sheep_n)
			_pop(sheep_lbl, 1.5)
			Sfx.play("pop", 0.08, -10.0))
	if won:
		for i in int(data.rank_stars):
			var ic := rank_stars[i]
			seq.tween_interval(0.25)
			seq.tween_callback(func():
				ic.modulate = Color.WHITE
				_pop(ic, 1.7)
				Sfx.play("rank", 0.0, -8.0 + i))
		seq.tween_interval(0.2)
		seq.tween_callback(func():
			rank_box.modulate.a = 1.0
			_pop(rank_box, 1.4))


func _stat_row(grid: GridContainer, icon_name: String, title: String, value: Control) -> void:
	var l := HBoxContainer.new()
	l.add_theme_constant_override("separation", 8)
	l.add_child(Kit.icon_holder(icon_name, 40))
	var tl := Kit.label(title, 22, Kit.LAVENDER_SOFT, 6)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.add_child(tl)
	grid.add_child(l)
	value.size_flags_horizontal = Control.SIZE_SHRINK_END | Control.SIZE_EXPAND
	if value is Label:
		(value as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	grid.add_child(value)


func _pop(c: Control, s: float) -> void:
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2(s, s)
	c.create_tween().tween_property(c, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


# ================================================================== modals
func _open_modal(card: Control) -> void:
	var holder := Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal_root.add_child(holder)
	_focus_stack.append(get_viewport().gui_get_focus_owner())
	_modal_stack.append(holder)
	_card_in(holder, card)
	Sfx.play("whoosh", 0.05, -14.0)


func close_modal() -> void:
	if _modal_stack.is_empty():
		return
	var holder: Control = _modal_stack.pop_back()
	var prev_v: Variant = _focus_stack.pop_back()
	Sfx.play("back", 0.0, -8.0)
	var tw := holder.create_tween().set_parallel(true)
	for c in holder.get_children():
		tw.tween_property(c, "modulate:a", 0.0, 0.16)
	tw.chain().tween_callback(holder.queue_free)
	if prev_v == null or not is_instance_valid(prev_v):
		return
	var prev := prev_v as Control
	if prev and prev.is_visible_in_tree() and not prev.is_queued_for_deletion():
		if prev is DreamButton:
			(prev as DreamButton).focus_quietly()
		else:
			prev.grab_focus()


func close_all_modals() -> void:
	for h in _modal_stack:
		h.queue_free()
	_modal_stack.clear()
	_focus_stack.clear()


func has_modal() -> bool:
	return not _modal_stack.is_empty()


func _modal_title(vb: VBoxContainer, text: String) -> void:
	var l := Kit.label(text, 44, Kit.GOLD_LIGHT, 12)
	vb.add_child(l)


func _back_button(vb: VBoxContainer) -> Button:
	var b: Button = DreamButton.make("Geri", DreamButton.Variant.PRIMARY, "", 220.0)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(close_modal)
	vb.add_child(b)
	return b


func open_controls() -> void:
	var cv := _vcard(14)
	var card: Control = cv[0]
	var vb: VBoxContainer = cv[1]
	_modal_title(vb, "Nasıl Oynanır")

	# goal strip
	var goals := HBoxContainer.new()
	goals.alignment = BoxContainer.ALIGNMENT_CENTER
	goals.add_theme_constant_override("separation", 10)
	var goal_defs := [["icon_star", "Rüya yıldızlarını topla"], ["icon_sheep_sleep", "3 uykulu koyunu bul"], ["icon_moon", "Uykulu Aya ulaş"]]
	for i in goal_defs.size():
		var g: Array = goal_defs[i]
		var chip := _stat_chip(g[0], g[1], Kit.GOLD if i == 0 else (Kit.LAVENDER_SOFT if i == 1 else Kit.PINK))
		goals.add_child(chip)
		if i < goal_defs.size() - 1:
			goals.add_child(Kit.label("›", 30, Kit.LAVENDER, 6))
	vb.add_child(goals)

	var tray := PanelContainer.new()
	var tsb := Kit.style(Color(0.07, 0.05, 0.2, 0.7), 24, Color(0.66, 0.58, 1.0, 0.35), 2)
	tsb.content_margin_left = 22
	tsb.content_margin_right = 22
	tsb.content_margin_top = 14
	tsb.content_margin_bottom = 14
	tray.add_theme_stylebox_override("panel", tsb)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 9)
	tray.add_child(grid)
	vb.add_child(tray)
	for h in ["", "Klavye & Fare", "Oyun Kolu"]:
		var hl := Kit.label(h, 16, Kit.LAVENDER, 4)
		hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		grid.add_child(hl)
	var A := Color(0.45, 0.78, 0.5)
	var X := Color(0.45, 0.6, 0.95)
	var SH := Color(0.55, 0.5, 0.75)
	var rows := [
		["Hareket", [["k", "W"], ["k", "A"], ["k", "S"], ["k", "D"]], [["p", "L-Stick", SH]]],
		["Zıpla · Çift Zıpla", [["k", "Space"]], [["p", "A", A]]],
		["Süzül", [["t", "basılı"], ["k", "Space"]], [["t", "basılı"], ["p", "A", A]]],
		["Yastık Atılışı", [["k", "Shift"]], [["p", "X", X], ["t", "/"], ["p", "RB", SH]]],
		["Kamera", [["t", "Fare"], ["k", "Q"], ["k", "E"]], [["p", "R-Stick", SH]]],
		["Duraklat", [["k", "Esc"]], [["p", "Start", SH]]],
		["Yeniden Başlat", [["k", "R"]], [["p", "Back", SH]]],
	]
	for r in rows:
		var al := Kit.label(r[0], 20, Kit.CREAM, 6)
		al.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		grid.add_child(al)
		for col in [r[1], r[2]]:
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 5)
			for g in col:
				match g[0]:
					"k":
						hb.add_child(Kit.keycap(g[1], 16))
					"p":
						hb.add_child(Kit.padglyph(g[1], g[2], 15))
					_:
						hb.add_child(Kit.label(g[1], 16, Kit.LAVENDER_SOFT, 4))
			grid.add_child(hb)

	var tip := HBoxContainer.new()
	tip.alignment = BoxContainer.ALIGNMENT_CENTER
	tip.add_theme_constant_override("separation", 10)
	tip.add_child(Kit.icon_holder("icon_pillow", 36))
	tip.add_child(Kit.label("Huysuz çalar saatlerin ve kahve fincanlarının üstüne zıpla!\nYataklarda ve pembe yastıklarda zıplayarak daha yükseğe çık.", 18, Kit.PINK.lightened(0.3), 5))
	vb.add_child(tip)
	var back := _back_button(vb)
	_open_modal(card)
	(back as DreamButton).focus_quietly.call_deferred()


func _slider_row(grid: GridContainer, title: String, value: float, cb: Callable, tick := true) -> HSlider:
	var l := Kit.label(title, 22, Kit.CREAM, 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	grid.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = value
	s.custom_minimum_size = Vector2(280, 36)
	s.focus_mode = Control.FOCUS_ALL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.add_child(s)
	var pct := Kit.label("%d%%" % int(round(value * 100.0)), 20, Kit.GOLD_LIGHT, 6)
	pct.custom_minimum_size.x = 64
	grid.add_child(pct)
	s.value_changed.connect(func(v: float):
		pct.text = "%d%%" % int(round(v * 100.0))
		cb.call(v)
		if tick:
			Sfx.play("tick", 0.05, -10.0))
	s.focus_entered.connect(func(): Sfx.play("hover", 0.06, -14.0))
	return s


func open_settings() -> void:
	var cv := _vcard(16)
	var card: Control = cv[0]
	var vb: VBoxContainer = cv[1]
	_modal_title(vb, "Ayarlar")
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 14)
	vb.add_child(grid)
	var focusables: Array = []
	focusables.append(_slider_row(grid, "Müzik", Settings.music, func(v: float):
		Settings.music = v
		Settings.apply(), false))
	focusables.append(_slider_row(grid, "Ses Efektleri", Settings.sfx, func(v: float):
		Settings.sfx = v
		Settings.apply()))
	var sens := _slider_row(grid, "Kamera Hızı", (Settings.sensitivity - 0.4) / 1.6, func(v: float):
		Settings.sensitivity = 0.4 + v * 1.6)
	focusables.append(sens)
	var fs_lbl := Kit.label("Tam Ekran", 22, Kit.CREAM, 6)
	fs_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	grid.add_child(fs_lbl)
	var fs: Button = DreamButton.make("Açık" if Settings.fullscreen else "Kapalı", DreamButton.Variant.SECONDARY, "", 140.0)
	fs.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	fs.pressed.connect(func():
		Settings.fullscreen = not Settings.fullscreen
		fs.text = "Açık" if Settings.fullscreen else "Kapalı"
		Settings.apply())
	grid.add_child(fs)
	grid.add_child(Control.new())
	focusables.append(fs)
	var back := _back_button(vb)
	back.pressed.connect(Settings.save)
	focusables.append(back)
	_chain_focus(focusables)
	_open_modal(card)
	(focusables[0] as Control).grab_focus.call_deferred()


func open_credits() -> void:
	var cv := _vcard(10)
	var card: Control = cv[0]
	var vb: VBoxContainer = cv[1]
	var logo := _heading("logo", 360, 180)
	vb.add_child(logo)
	vb.add_child(Kit.label("Yastık Pip, üç uykulu koyun ve çok uykulu bir ay hakkında\nsıcacık bir 3D platform oyunu.", 20, Kit.LAVENDER_SOFT, 5))
	var sep := Control.new()
	sep.custom_minimum_size.y = 6
	vb.add_child(sep)
	for line in [["Oyun Tasarımı & Kod", "Bedtime Bounce Ekibi"], ["Peluş Modeller & Dokular", "Blender'da üretildi"],
			["Müzik Kutusu Ninnisi & Sesler", "Nota nota canlı üretildi"], ["Oyun Motoru", "Godot Engine 4.5"]]:
		vb.add_child(Kit.label(line[0], 16, Kit.PINK.lightened(0.2), 4))
		vb.add_child(Kit.label(line[1], 22, Kit.CREAM, 6))
	vb.add_child(Kit.label("Oynadığın için teşekkürler. Tatlı rüyalar! ✦", 18, Kit.GOLD_LIGHT, 5))
	var back := _back_button(vb)
	_open_modal(card)
	(back as DreamButton).focus_quietly.call_deferred()
