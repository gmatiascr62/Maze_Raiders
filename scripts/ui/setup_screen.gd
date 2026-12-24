extends Screen
## Selección de personaje para partida rápida y campeonato, y ficha de consulta.

const SIZES := ["SIZE_SMALL", "SIZE_MEDIUM", "SIZE_LARGE", "SIZE_GIANT"]
const LEVELS := ["LEVEL_EASY", "LEVEL_NORMAL", "LEVEL_HARD"]
const TITLES := {"quick": "MENU_QUICK_MATCH", "championship": "MENU_NEW_CHAMPIONSHIP", "browse": "MENU_CHARACTERS"}
const COLUMNS := 7

var _roster := CharacterDatabase.get_all()
var _buttons: Array[Button] = []
var _sheet := VBoxContainer.new()
var _selected: int = 0
var _tier: int = GameManager.tier
var _level: int = GameManager.difficulty


func build() -> void:
	add_header(tr(TITLES[GameManager.setup_mode]))
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 16)
	body.add_child(columns)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.mouse_filter = Control.MOUSE_FILTER_PASS
	add_scroll(columns).add_child(grid)
	for i in _roster.size():
		var b := UiKit.button(_roster[i].display_name, _select.bind(i), UiKit.BUTTON, 18)
		b.icon = _roster[i].portrait
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(96, 176)
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		grid.add_child(b)
		_buttons.append(b)
		if _roster[i].id == GameManager.character_id:
			_selected = i

	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 430
	side.add_theme_constant_override("separation", 8)
	columns.add_child(side)
	_sheet.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sheet.add_theme_constant_override("separation", 3)
	side.add_child(_sheet)
	if GameManager.setup_mode != "browse":
		if GameManager.setup_mode == "quick":
			side.add_child(UiKit.label(tr("MENU_MAZE"), 20))
			_add_options(side, SIZES, _tier, func(i: int) -> void: _tier = i)
		side.add_child(UiKit.label(tr("MENU_DIFFICULTY"), 20))
		_add_options(side, LEVELS, _level, func(i: int) -> void: _level = i)
		var play := UiKit.button(tr("MENU_PLAY"), _play, UiKit.ACCENT, 32)
		play.custom_minimum_size.y = 70
		side.add_child(play)
	_select(_selected)


func _play() -> void:
	var id := _roster[_selected].id
	if GameManager.setup_mode == "quick":
		GameManager.character_id = id
		GameManager.tier = _tier as MazeSize.Tier
		GameManager.difficulty = _level as BotDifficulty.Level
		GameManager.start_quick()
		return
	var start := GameManager.start_season.bind(id, _level as BotDifficulty.Level)
	if GameManager.has_active_season():
		confirm(tr("CONFIRM_REPLACE"), tr("CONFIRM_REPLACE_YES"), start)
	else:
		start.call()


func _select(index: int) -> void:
	_selected = index
	_highlight(_buttons, index)
	for child in _sheet.get_children():
		child.queue_free()
	var stats := _roster[index]
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	_sheet.add_child(top)
	top.add_child(UiKit.portrait(stats, 104))
	var names := VBoxContainer.new()
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(names)
	for line: Array in [[stats.display_name, 32, UiKit.ACCENT], [tr(stats.animal_key), 20, Color.WHITE],
			["%s: %s" % [tr("STAT_SPECIALTY"), tr(stats.specialty_key)], 18, Color("8fe4ff")]]:
		var label := UiKit.label(line[0], line[1], line[2])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		names.add_child(label)
	_add_bar("STAT_SPEED", stats.speed)
	_add_bar("STAT_ACCELERATION", stats.acceleration)
	_add_bar("STAT_STAMINA", stats.stamina)
	_add_bar("STAT_ORIENTATION", stats.orientation)
	_add_bar("STAT_STRATEGY", stats.strategy)
	if GameManager.setup_mode == "browse":
		var note := UiKit.label(tr("STAT_AI_NOTE"), 16, Color(1, 1, 1, 0.6))
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_sheet.add_child(note)
		var record := GameManager.history.of(stats.id)
		for text: String in [
				"%s %d  ·  %s %d" % [tr("TABLE_PLAYED"), record["played"], tr("TABLE_WINS"), record["wins"]],
				"%s %d  ·  %s %d" % [tr("TABLE_PICKS"), record["picks"], tr("TABLE_STEALS"), record["steals"]],
				"%s %d  ·  %s %d" % [tr("HIST_FINALS"), record["finals"], tr("HIST_TITLES"), record["titles"]]]:
			_sheet.add_child(UiKit.label(text, 20))


func _add_bar(key: String, value: float) -> void:
	var row := HBoxContainer.new()
	_sheet.add_child(row)
	var label := UiKit.label(tr(key), 18)
	label.custom_minimum_size.x = 150
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(label)
	var bar := ProgressBar.new()
	bar.value = value
	bar.show_percentage = false
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.custom_minimum_size.y = 14
	for part: Array in [["fill", UiKit.ACCENT], ["background", Color(0, 0, 0, 0.35)]]:
		var style := UiKit.box(part[1], 7)
		style.set_content_margin_all(0)
		bar.add_theme_stylebox_override(part[0], style)
	row.add_child(bar)
	row.add_child(UiKit.label(" %d" % int(value), 18))


func _add_options(parent: Control, keys: Array, selected: int, on_select: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var buttons: Array[Button] = []
	for i in keys.size():
		var b := UiKit.button(tr(keys[i]), func() -> void:
			on_select.call(i)
			_highlight(buttons, i), UiKit.BUTTON, 18)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
		buttons.append(b)
	_highlight(buttons, selected)


func _highlight(buttons: Array[Button], selected: int) -> void:
	for i in buttons.size():
		UiKit.paint(buttons[i], UiKit.ACCENT if i == selected else UiKit.BUTTON)
