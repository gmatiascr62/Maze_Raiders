extends Screen
## Historial permanente: totales del usuario, campeones y tabla histórica.


func build() -> void:
	add_header(tr("MENU_HISTORY"))
	var history := GameManager.history
	var me := history.player
	var totals := GridContainer.new()
	totals.columns = 5
	totals.add_theme_constant_override("h_separation", 10)
	totals.add_theme_constant_override("v_separation", 8)
	body.add_child(totals)
	for entry: Array in [["HIST_SEASONS", history.seasons_started], ["HIST_TITLES", me["titles"]],
			["HIST_FINALS", me["finals"]], ["TABLE_WINS", me["wins"]], ["HIST_LOSSES", me["played"] - me["wins"]],
			["TABLE_PICKS", me["picks"]], ["TABLE_STEALS", me["steals"]], ["HIST_STREAK", me["best_streak"]],
			["HIST_BEST_TIME", _time(me["best_time"])]]:
		var card := UiKit.panel(UiKit.PANEL)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var box := VBoxContainer.new()
		card.add_child(box)
		box.add_child(UiKit.label(str(entry[1]), 26, UiKit.ACCENT))
		box.add_child(UiKit.label(tr(entry[0]), 16))
		totals.add_child(card)
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 16)
	body.add_child(columns)

	var champions := add_scroll(columns)
	champions.add_child(UiKit.label(tr("HIST_CHAMPIONS"), 24, UiKit.ACCENT))
	if history.champions.is_empty():
		champions.add_child(UiKit.label(tr("HIST_EMPTY"), 20, Color(1, 1, 1, 0.7)))
	for i in range(history.champions.size() - 1, -1, -1):
		var entry := history.champions[i]
		var text := "%s %d" % [tr("SEASON"), entry["season"]]
		champions.add_child(_row(entry["id"], text + ("  ·  " + tr("HUD_YOU") if entry["player"] else "")))

	var ranking := add_scroll(columns)
	ranking.add_child(UiKit.label(tr("MENU_CHARACTERS"), 24, UiKit.ACCENT))
	var ids := CharacterDatabase.IDS.duplicate()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool:
		var x := history.of(a)
		var y := history.of(b)
		return [x["titles"], x["wins"]] > [y["titles"], y["wins"]])
	for id: StringName in ids:
		var r := history.of(id)
		ranking.add_child(_row(id, "%s %d · %s %d/%d · %s" % [tr("HIST_TITLES"), r["titles"], tr("TABLE_WINS"),
				r["wins"], r["played"], _time(r["best_time"])]))


func _row(id: StringName, text: String) -> Control:
	var stats := CharacterDatabase.get_character(id)
	var panel := UiKit.panel(UiKit.PANEL)
	(panel.get_theme_stylebox("panel") as StyleBoxFlat).set_content_margin_all(5)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_child(row)
	row.add_child(UiKit.portrait(stats, 36))
	var label := UiKit.label(stats.display_name, 18)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(label)
	row.add_child(UiKit.label(text, 18, Color(1, 1, 1, 0.8)))
	return panel


func _time(seconds: float) -> String:
	return UiKit.format_time(seconds) if seconds > 0.0 else "-"
