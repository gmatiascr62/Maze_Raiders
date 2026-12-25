extends Screen
## Centro del campeonato: partidas de la jornada y clasificación.

const QUALIFIED := 9

var _busy: Label


func build() -> void:
	var season := GameManager.season
	if season.stage == TournamentSeason.Stage.FINISHED:
		GameManager.go_to.call_deferred("ceremony")
		return
	var header := add_header("%s %d  ·  %s" % [tr("SEASON"), season.number, _stage_name(season)])
	var style := EnvironmentDatabase.get_style(season.environment_for(season.current_fixtures()[0]))
	header.add_child(UiKit.label(tr(style.name_key), 26))
	var icon := TextureRect.new()
	icon.texture = style.icon()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.custom_minimum_size = Vector2(48, 48)
	header.add_child(icon)
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 16)
	body.add_child(columns)
	_build_fixtures(columns, season)
	_build_table(columns, season)


func _stage_name(season: TournamentSeason) -> String:
	match season.stage:
		TournamentSeason.Stage.LEAGUE:
			return "%s %d/%d" % [tr("STAGE_ROUND"), season.round_index + 1, LeagueSchedule.ROUNDS]
		TournamentSeason.Stage.SEMIFINAL:
			return tr("STAGE_SEMIFINAL")
	return tr("STAGE_FINAL")


func _build_fixtures(parent: Control, season: TournamentSeason) -> void:
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.size_flags_stretch_ratio = 0.9
	parent.add_child(side)
	var mine := season.player_fixture()
	if mine and not mine.is_played():
		var key := "BTN_RESUME_MATCH" if GameManager.has_suspended(mine) else "BTN_PLAY_MATCH"
		var play := UiKit.button(tr(key), GameManager.play_fixture.bind(mine), UiKit.ACCENT, 28)
		play.custom_minimum_size.y = 72
		side.add_child(play)
	else:
		if mine == null:
			side.add_child(UiKit.label(tr("ELIMINATED"), 22, Color("ff9a8a")))
		var simulate := UiKit.button(tr("BTN_SIMULATE_REST"), _simulate.bind(season.pending_fixtures()), UiKit.ACCENT, 26)
		simulate.custom_minimum_size.y = 72
		side.add_child(simulate)
	var list := add_scroll(side)
	var ordered := season.current_fixtures()
	if mine:
		ordered.erase(mine)
		ordered.push_front(mine)
	for fixture in ordered:
		list.add_child(_fixture_card(season, fixture))


func _fixture_card(season: TournamentSeason, fixture: Fixture) -> Control:
	var is_mine := fixture.ids.has(season.player_id)
	var card := UiKit.panel(Color("3a2a75") if is_mine else UiKit.PANEL, UiKit.ACCENT if is_mine else PlayerColors.INK)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)
	for i in 3:
		var stats := CharacterDatabase.get_character(fixture.ids[i])
		var cell := VBoxContainer.new()
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(cell)
		var won := fixture.is_played() and fixture.result.winner == i
		var portrait := UiKit.portrait(stats, 46)
		portrait.modulate.a = 1.0 if won or not fixture.is_played() else 0.45
		cell.add_child(portrait)
		var text := stats.display_name
		if fixture.is_played() and fixture.stage == TournamentSeason.Stage.LEAGUE:
			text += " +%d" % fixture.result.points_of(i)
		cell.add_child(UiKit.label(text, 18, UiKit.ACCENT if won else Color.WHITE))
	if fixture.is_played():
		row.add_child(UiKit.label(UiKit.format_time(fixture.result.seconds), 18, Color(1, 1, 1, 0.7)))
	elif not is_mine:
		for option: Array in [["BTN_WATCH", GameManager.play_fixture.bind(fixture)], ["BTN_SIMULATE", _simulate.bind([fixture] as Array[Fixture])]]:
			var b := UiKit.button(tr(option[0]), option[1], UiKit.BUTTON, 20)
			b.mouse_filter = Control.MOUSE_FILTER_PASS
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(b)
	return card


func _build_table(parent: Control, season: TournamentSeason) -> void:
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(side)
	side.add_child(_table_row(["#", "", "", tr("TABLE_P"), tr("TABLE_W"), tr("TABLE_F"), tr("TABLE_S"), tr("TABLE_POINTS")], null, Color(1, 1, 1, 0.65)))
	var list := add_scroll(side)
	var table := season.standings()
	for i in table.size():
		var row := table[i]
		var stats := CharacterDatabase.get_character(row.id)
		var mine := row.id == season.player_id
		var panel := UiKit.panel(Color("6b4bd8") if mine else (Color("2f5a48") if i < QUALIFIED else UiKit.PANEL))
		var style := panel.get_theme_stylebox("panel") as StyleBoxFlat
		style.set_content_margin_all(3)
		style.set_border_width_all(0)
		panel.add_child(_table_row([i + 1, "", stats.display_name, row.played, row.wins, row.first_picks, row.steals, row.points], stats,
				UiKit.ACCENT if mine else Color.WHITE))
		list.add_child(panel)
	var legend := UiKit.label(tr("TABLE_LEGEND"), 16, Color(1, 1, 1, 0.65))
	side.add_child(legend)


func _table_row(values: Array, stats: CharacterStats, color: Color) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	for i in values.size():
		if i == 1:
			var icon: Control = UiKit.portrait(stats, 30) if stats else Control.new()
			icon.custom_minimum_size.x = 34
			row.add_child(icon)
			continue
		var label := UiKit.label(str(values[i]), 18, color)
		if i == 2:
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		else:
			label.custom_minimum_size.x = 52 if i == 7 else 38
		row.add_child(label)
	return row


func _simulate(fixtures: Array[Fixture]) -> void:
	if _busy:
		return
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.03, 0.12, 0.8)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_busy = UiKit.label(tr("SIMULATING"), 38, UiKit.ACCENT)
	_busy.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	shade.add_child(_busy)
	_busy.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var settings: Array[MatchSettings] = []
	for fixture in fixtures:
		settings.append(GameManager.season.settings_for(fixture))
	var results := await SimulationManager.simulate(settings, get_tree(),
			func(done: float) -> void: _busy.text = "%s %d%%" % [tr("SIMULATING"), int(done * 100.0)])
	for i in fixtures.size():
		GameManager.complete(fixtures[i], results[i])
	GameManager.go_to("hub")


func go_back() -> void:
	if _busy == null:
		super.go_back()
