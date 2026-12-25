extends Screen
## Premiación: podio con los tres finalistas, trofeo, confeti y estadísticas.

const HEIGHTS := [190.0, 130.0, 90.0]


func build() -> void:
	var season := GameManager.season
	var champion := season.champion()
	var stats := CharacterDatabase.get_character(champion)
	var mine := champion == season.player_id
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(UiKit.label("%s %d" % [tr("SEASON"), season.number], 24))
	body.add_child(UiKit.label(tr("CEREMONY_YOU") if mine else tr(
			"CEREMONY_CHAMPION_F" if stats.feminine else "CEREMONY_CHAMPION").format({"name": stats.display_name}), 52, UiKit.ACCENT))
	# El resto del podio se ordena por la clasificación de la liga.
	var order: Array[StringName] = [champion]
	var table := season.standings()
	for row in table:
		if row.id != champion and season.fixtures[-1].ids.has(row.id):
			order.append(row.id)
	var podium := HBoxContainer.new()
	podium.alignment = BoxContainer.ALIGNMENT_CENTER
	podium.add_theme_constant_override("separation", 10)
	body.add_child(podium)
	for place: int in [1, 0, 2]:
		podium.add_child(_step(CharacterDatabase.get_character(order[place]), place))
	for i in table.size():
		if table[i].id == champion:
			body.add_child(UiKit.label("%s: %d° · %s %d · %s %d · %s %d" % [tr("CEREMONY_LEAGUE"), i + 1, tr("TABLE_POINTS"),
					table[i].points, tr("TABLE_WINS"), table[i].wins, tr("TABLE_STEALS"), table[i].steals], 22))
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	body.add_child(buttons)
	buttons.add_child(UiKit.button(tr("MENU_NEW_CHAMPIONSHIP"), func() -> void:
		GameManager.setup_mode = "championship"
		GameManager.go_to("setup"), UiKit.ACCENT))
	buttons.add_child(UiKit.button(tr("BTN_MENU"), go_back))
	_add_confetti()


func theme_music() -> String:
	return "ceremony"


func _step(stats: CharacterStats, place: int) -> Control:
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_END
	if place == 0:
		column.add_child(Trophy.new())
	column.add_child(UiKit.portrait(stats, 120 if place == 0 else 92))
	column.add_child(UiKit.label(stats.display_name, 22))
	var block := UiKit.panel([Color("ffc21a"), Color("b9c3d6"), Color("c98548")][place])
	block.custom_minimum_size = Vector2(170, HEIGHTS[place] * 0.7)
	block.add_child(UiKit.label(str(place + 1), 44))
	column.add_child(block)
	return column


func _add_confetti() -> void:
	for color in PlayerColors.ALL + ([PlayerColors.TREASURE] as Array[Color]):
		var confetti := CPUParticles2D.new()
		confetti.amount = 28
		confetti.lifetime = 5.0
		confetti.preprocess = 3.0
		confetti.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		confetti.emission_rect_extents = Vector2(get_viewport_rect().size.x * 0.5, 10)
		confetti.position = Vector2(get_viewport_rect().size.x * 0.5, -30)
		confetti.direction = Vector2.DOWN
		confetti.spread = 30.0
		confetti.gravity = Vector2(0, 40)
		confetti.initial_velocity_min = 60.0
		confetti.initial_velocity_max = 160.0
		confetti.angular_velocity_min = -300.0
		confetti.angular_velocity_max = 300.0
		confetti.scale_amount_min = 7.0
		confetti.scale_amount_max = 12.0
		confetti.color = color
		add_child(confetti)


class Trophy:
	extends Control

	func _init() -> void:
		custom_minimum_size = Vector2(120, 76)

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, 0)
		var ink := PlayerColors.INK
		var gold := PlayerColors.TREASURE
		for side: float in [-1.0, 1.0]:
			draw_arc(c + Vector2(side * 26, 20), 13.0, 0, TAU, 24, ink, 11.0, true)
			draw_arc(c + Vector2(side * 26, 20), 13.0, 0, TAU, 24, gold, 5.0, true)
		var cup := PackedVector2Array([c + Vector2(-27, 4), c + Vector2(27, 4), c + Vector2(20, 34), c + Vector2(7, 46),
				c + Vector2(7, 58), c + Vector2(20, 70), c + Vector2(-20, 70), c + Vector2(-7, 58), c + Vector2(-7, 46), c + Vector2(-20, 34)])
		draw_colored_polygon(cup, gold)
		cup.append(cup[0])
		draw_polyline(cup, ink, 4.0, true)
		draw_line(c + Vector2(-14, 12), c + Vector2(-10, 30), Color("fff3a8"), 5.0, true)
