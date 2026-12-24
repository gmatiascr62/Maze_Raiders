class_name MatchHud
extends CanvasLayer
## Interfaz de la partida. Solo muestra información; las reglas viven en MatchSim.

signal resume_requested
signal restart_requested
signal menu_requested

var controls := TouchControls.new()

var _root := Control.new()
var _radar := RadarView.new()
var _timer: Label
var _message: Label
var _message_left: float = 0.0
var _stamina := ProgressBar.new()
var _stamina_fill: StyleBoxFlat
var _blackout := ColorRect.new()
var _blackout_count: Label
var _cards: Array[PanelContainer] = []
var _status: Array[Label] = []
var _overlay: Control
var _sim: MatchSim
var _human: int


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_blackout.color = Color.BLACK
	_blackout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blackout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blackout.visible = false
	add_child(_blackout)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	UiKit.apply_safe_area(_root)
	get_viewport().size_changed.connect(UiKit.apply_safe_area.bind(_root))


func setup(sim: MatchSim, human: int) -> void:
	_sim = sim
	_human = human
	_blackout_count = UiKit.label("", 96, PlayerColors.TREASURE)
	_blackout_count.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blackout_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_blackout.add_child(_blackout_count)

	controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(controls)

	_radar.human_index = human
	_radar.fit_to(sim.maze.pixel_size())
	_radar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_radar)
	_radar.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_radar.offset_left = -_radar.custom_minimum_size.x - 14
	_radar.offset_right = -14
	_radar.offset_top = 14
	_radar.offset_bottom = 14 + _radar.custom_minimum_size.y

	_timer = UiKit.label("0:00", 30)
	_root.add_child(_timer)
	_timer.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 8)
	_timer.grow_horizontal = Control.GROW_DIRECTION_BOTH

	_message = UiKit.label("", 42, PlayerColors.TREASURE)
	_root.add_child(_message)
	_message.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_message.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_message.offset_top = 92

	_build_cards()
	_build_stamina()


func refresh(delta: float) -> void:
	var me := _sim.participants[_human]
	_radar.snapshot = _sim.radar_for(_human)
	_timer.text = UiKit.format_time(_sim.elapsed())
	_stamina.value = me.stamina_ratio()
	_stamina_fill.bg_color = Color("ff5a4a") if me.exhausted else Color("5fd84a")
	if controls.stamina_exhausted != me.exhausted:
		controls.stamina_exhausted = me.exhausted
		controls.queue_redraw()
	_blackout.visible = me.is_stunned()
	if me.is_stunned():
		_blackout_count.text = str(ceili(me.stun_left))
	for i in 3:
		var p := _sim.participants[i]
		# Aturdido, el jugador tampoco ve qué hacen los demás.
		_cards[i].visible = not me.is_stunned() or i == _human
		_cards[i].self_modulate = PlayerColors.TREASURE if i == _sim.carrier else Color.WHITE
		_status[i].text = "%d" % ceili(p.stun_left if p.is_stunned() else p.immunity_left) \
				if p.is_stunned() or p.is_immune() else ""
		_status[i].add_theme_color_override("font_color", Color("ff8080") if p.is_stunned() else Color("8fe4ff"))
	_message_left -= delta
	_message.modulate.a = clampf(_message_left * 3.0, 0.0, 1.0)


func show_message(text: String, seconds: float = 2.0) -> void:
	_message.text = text
	_message_left = seconds


func show_pause() -> void:
	var box := _open_overlay()
	box.add_child(UiKit.label(tr("PAUSE_TITLE"), 52))
	box.add_child(UiKit.label("%s: %d" % [tr("PAUSE_SEED"), _sim.maze.seed_value], 20, Color(1, 1, 1, 0.7)))
	box.add_child(UiKit.button(tr("BTN_RESUME"), resume_requested.emit, UiKit.ACCENT))
	box.add_child(UiKit.button(tr("BTN_MENU"), menu_requested.emit))


func show_result() -> void:
	var won := _sim.winner == _human
	var winner := _sim.participants[_sim.winner]
	var me := _sim.participants[_human]
	var box := _open_overlay()
	box.add_child(UiKit.label(tr("RESULT_VICTORY" if won else "RESULT_DEFEAT"), 60,
			PlayerColors.TREASURE if won else Color("ff7a6e")))
	var portrait := TextureRect.new()
	portrait.texture = winner.stats.portrait
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.custom_minimum_size = Vector2(130, 130)
	box.add_child(portrait)
	if not won:
		box.add_child(UiKit.label(tr("RESULT_WINNER").format({"name": winner.stats.display_name}), 28))
	var details := "%s %s   ·   %s %d" % [tr("RESULT_TIME"), UiKit.format_time(_sim.elapsed()), tr("RESULT_STEALS"), me.steals]
	box.add_child(UiKit.label(details, 24))
	if me.picked_first:
		box.add_child(UiKit.label(tr("RESULT_FIRST"), 24, Color("8fe4ff")))
	box.add_child(UiKit.button(tr("BTN_AGAIN"), restart_requested.emit, UiKit.ACCENT))
	box.add_child(UiKit.button(tr("BTN_MENU"), menu_requested.emit))


func close_overlay() -> void:
	if _overlay:
		_overlay.queue_free()
		_overlay = null
	controls.visible = true


func _open_overlay() -> VBoxContainer:
	close_overlay()
	controls.release_all()
	controls.visible = false
	_overlay = ColorRect.new()
	_overlay.color = Color(0.05, 0.03, 0.12, 0.6)
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	var style := UiKit.box(UiKit.PANEL, 26, UiKit.ACCENT, 5)
	style.set_content_margin_all(26)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 380
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	return box


func _build_cards() -> void:
	var row := HBoxContainer.new()
	row.position = Vector2(92, 12)
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(row)
	for i in 3:
		var stats := _sim.participants[i].stats
		var card := PanelContainer.new()
		var style := UiKit.box(PlayerColors.ALL[i].darkened(0.25), 14, Color.WHITE, 3)
		style.set_content_margin_all(5)
		card.add_theme_stylebox_override("panel", style)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(card)
		var content := HBoxContainer.new()
		card.add_child(content)
		var portrait := TextureRect.new()
		portrait.texture = stats.portrait
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.custom_minimum_size = Vector2(40, 40)
		content.add_child(portrait)
		content.add_child(UiKit.label(tr("HUD_YOU") if i == _human else stats.display_name, 19))
		var status := UiKit.label("", 24)
		status.custom_minimum_size.x = 18
		content.add_child(status)
		_cards.append(card)
		_status.append(status)


func _build_stamina() -> void:
	_stamina.max_value = 1.0
	_stamina.step = 0.0
	_stamina.show_percentage = false
	_stamina.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamina_fill = UiKit.box(Color("5fd84a"), 9)
	_stamina.add_theme_stylebox_override("fill", _stamina_fill)
	_stamina.add_theme_stylebox_override("background", UiKit.box(Color(0.07, 0.05, 0.17, 0.8), 11, Color.WHITE, 2))
	_root.add_child(_stamina)
	_stamina.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_stamina.offset_left = -150
	_stamina.offset_right = 150
	_stamina.offset_top = -46
	_stamina.offset_bottom = -20
