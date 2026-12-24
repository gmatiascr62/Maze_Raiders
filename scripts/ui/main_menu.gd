extends Control
## Menú de la fase 1: solo partida rápida. El menú completo llega en la fase 4.

const SIZES := ["SIZE_SMALL", "SIZE_MEDIUM", "SIZE_LARGE", "SIZE_GIANT"]
const LEVELS := ["LEVEL_EASY", "LEVEL_NORMAL", "LEVEL_HARD"]


func _ready() -> void:
	var background := ColorRect.new()
	background.color = Color("1c1240")
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var art := TextureRect.new()
	art.texture = preload("res://assets/backgrounds/presplash_original.png")
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.anchor_right = 0.55

	var safe := MarginContainer.new()
	add_child(safe)
	UiKit.apply_safe_area(safe)
	safe.anchor_left = 0.55
	for side: String in ["left", "right", "top", "bottom"]:
		safe.add_theme_constant_override("margin_" + side, 26)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 12)
	safe.add_child(column)

	column.add_child(UiKit.label(tr("MENU_QUICK_MATCH"), 44, UiKit.ACCENT))
	_add_characters(column)
	column.add_child(UiKit.label(tr("MENU_MAZE"), 24))
	_add_options(column, SIZES, GameManager.tier, func(i: int) -> void: GameManager.tier = i as MazeSize.Tier)
	column.add_child(UiKit.label(tr("MENU_DIFFICULTY"), 24))
	_add_options(column, LEVELS, GameManager.difficulty,
			func(i: int) -> void: GameManager.difficulty = i as BotDifficulty.Level)
	var play := UiKit.button(tr("MENU_PLAY"), GameManager.start_match, UiKit.ACCENT, 40)
	play.custom_minimum_size.y = 84
	column.add_child(play)


func _add_characters(parent: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var details := UiKit.label("", 19, Color(1, 1, 1, 0.85))
	parent.add_child(details)
	var roster := CharacterDatabase.get_all()
	var buttons: Array[Button] = []
	var select := func(index: int) -> void:
		var stats := roster[index]
		GameManager.character_id = stats.id
		details.text = "%s %d  ·  %s %d  ·  %s %d" % [tr("STAT_SPEED"), int(stats.speed),
				tr("STAT_ACCELERATION"), int(stats.acceleration), tr("STAT_STAMINA"), int(stats.stamina)]
		_highlight(buttons, index)
	for i in roster.size():
		var b := UiKit.button("%s\n%s" % [roster[i].display_name, tr(roster[i].animal_key)], select.bind(i), UiKit.BUTTON, 20)
		b.icon = roster[i].portrait
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 170
		row.add_child(b)
		buttons.append(b)
	for i in roster.size():
		if roster[i].id == GameManager.character_id:
			select.call(i)


func _add_options(parent: Control, keys: Array, selected: int, on_select: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var buttons: Array[Button] = []
	for i in keys.size():
		var b := UiKit.button(tr(keys[i]), func() -> void:
			on_select.call(i)
			_highlight(buttons, i), UiKit.BUTTON, 21)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
		buttons.append(b)
	_highlight(buttons, selected)


func _highlight(buttons: Array[Button], selected: int) -> void:
	for i in buttons.size():
		UiKit.paint(buttons[i], UiKit.ACCENT if i == selected else UiKit.BUTTON)
