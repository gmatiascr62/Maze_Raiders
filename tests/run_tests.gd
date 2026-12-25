extends SceneTree
## Pruebas sin dependencias. Uso: godot --headless --path . -s tests/run_tests.gd
## Filtros opcionales tras "--": only=<texto> o skip=<texto> eligen pruebas por
## nombre; stats=<0-3> (con matches=<n>) imprime solo el equilibrio de ese tamaño.
## league=<semilla> count=<n> juega ligas completas e imprime cada personaje.
## tests/run_all.sh reparte todo en procesos paralelos.

const SIZES := [MazeSize.Tier.SMALL, MazeSize.Tier.MEDIUM, MazeSize.Tier.LARGE, MazeSize.Tier.GIANT]

var _failures := 0
var _checks := 0


func _initialize() -> void:
	var options := {}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=")
		options[parts[0]] = parts[1] if parts.size() > 1 else ""
	if options.has("league"):
		_print_league(int(options["league"]), int(options.get("count", "1")))
		quit()
		return
	if options.has("stats"):
		_print_stats(int(options["stats"]), int(options.get("matches", "20")))
		quit()
		return
	for method in get_method_list():
		var method_name: String = method.name
		if method_name.begins_with("test_") \
				and (not options.has("only") or method_name.contains(options["only"])) \
				and not (options.has("skip") and method_name.contains(options["skip"])):
			var before := _failures
			var start := Time.get_ticks_msec()
			call(method_name)
			print("%s %s (%d ms)" % ["ok   " if _failures == before else "FALLA", method_name,
					Time.get_ticks_msec() - start])
	print("%d comprobaciones, %d fallas" % [_checks, _failures])
	# Un filtro que no encuentra nada no debe pasar por éxito.
	quit(1 if _failures > 0 or _checks == 0 else 0)


func check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("   - ", message)


# --- Laberintos ---

func test_mazes_are_valid_and_fair() -> void:
	for tier: int in SIZES:
		var dead_ends := 0
		var fallbacks := 0
		for s in 100:
			var maze := MazeGenerator.generate(s, MazeSize.CELLS[tier])
			var errors := MazeValidator.validate(maze)
			check(errors.is_empty(), "tamaño %d semilla %d: %s" % [tier, s, errors])
			fallbacks += int(maze.used_fallback)
			for y in maze.rows:
				for x in maze.cols:
					dead_ends += int(maze.degree(Vector2i(x, y)) == 1)
		check(dead_ends > 100, "tamaño %d casi sin callejones" % tier)
		check(fallbacks == 0, "tamaño %d usó la recuperación %d veces" % [tier, fallbacks])


func test_maze_seed_is_reproducible() -> void:
	var a := MazeGenerator.generate(99, Vector2i(17, 11))
	var b := MazeGenerator.generate(99, Vector2i(17, 11))
	var c := MazeGenerator.generate(100, Vector2i(17, 11))
	check(a.masks == b.masks and a.entries == b.entries, "misma semilla, distinto laberinto")
	check(a.masks != c.masks, "distinta semilla, mismo laberinto")


func test_fallback_maze_is_valid() -> void:
	for tier: int in SIZES:
		for s in 10:
			var errors := MazeValidator.validate(MazeGenerator.generate_fallback(s, MazeSize.CELLS[tier]))
			check(errors.is_empty(), "recuperación inválida: %s" % errors)


func test_validator_rejects_bad_mazes() -> void:
	var closed := MazeData.new(13, 9)
	closed.entries = [Vector2i(0, 0), Vector2i(12, 0), Vector2i(6, 8)]
	check(not MazeValidator.validate(closed).is_empty(), "aceptó un laberinto cerrado")
	var unfair := MazeGenerator.generate_fallback(1, Vector2i(13, 9))
	unfair.entries = [Vector2i(0, 0), Vector2i(6, 0), Vector2i(12, 8)]
	check(not MazeValidator.validate(unfair).is_empty(), "aceptó entradas injustas")


func test_tiles_match_graph() -> void:
	var maze := MazeGenerator.generate(5, Vector2i(13, 9))
	for y in maze.rows:
		for x in maze.cols:
			var cell := Vector2i(x, y)
			check(MazeData.world_to_cell(MazeData.cell_to_world(cell)) == cell, "conversión de celda")
			for dir in 4:
				var tile: Vector2i = cell * 2 + Vector2i.ONE + MazeData.DIRS[dir]
				check(maze.is_wall_tile(tile) != maze.is_open(cell, dir), "baldosa y grafo difieren en %s" % tile)


# --- Reglas ---

func test_first_pickup_and_delivery() -> void:
	var sim := _sim()
	sim.participants[1].position = sim.treasure_position
	_idle(sim)
	check(sim.carrier == 1 and sim.participants[1].picked_first, "no recogió el tesoro")
	sim.participants[1].position = MazeData.cell_to_world(sim.participants[0].base_cell)
	sim.participants[0].position = MazeData.cell_to_world(sim.maze.center)
	_idle(sim)
	check(not sim.is_finished(), "ganó en una entrada ajena")
	sim.participants[1].position = MazeData.cell_to_world(sim.participants[1].base_cell)
	_idle(sim)
	check(sim.winner == 1, "no ganó al volver a su entrada")


func test_steal_gives_immunity_and_stun() -> void:
	var sim := _sim_with_carrier(0)
	sim.participants[1].position = sim.participants[0].position + Vector2(30, 0)
	_idle(sim)
	check(sim.carrier == 1 and sim.participants[1].steals == 1, "no hubo robo")
	check(sim.participants[0].is_stunned() and sim.participants[1].is_immune(), "faltan efectos del robo")
	check(sim.radar_for(0) == null and sim.radar_for(1) != null, "el radar no se bloqueó")
	check(BotPercept.gather(sim, 0).seen.is_empty(), "el bot aturdido percibe")
	var frozen := sim.participants[0].position
	var push: Array[MoveCommand] = [MoveCommand.new(Vector2.RIGHT, true), MoveCommand.new(), MoveCommand.new()]
	for i in 178:
		sim.step(push)
	check(sim.participants[0].position == frozen and sim.participants[0].is_stunned(), "se movió aturdido")
	_idle(sim, 3)
	check(not sim.participants[0].is_stunned() and not sim.participants[1].is_immune(), "los efectos no duran 3 s")
	check(sim.radar_for(0) != null, "no recuperó el radar")


func test_steal_back_needs_separation() -> void:
	var sim := _sim_with_carrier(0)
	sim.participants[1].position = sim.participants[0].position + Vector2(30, 0)
	_idle(sim, 400)
	check(sim.transfers == 1, "robó de vuelta sin separarse")
	sim.participants[0].position += Vector2(-60, 0)
	_idle(sim)
	sim.participants[0].position += Vector2(60, 0)
	_idle(sim)
	check(sim.transfers == 2 and sim.carrier == 0, "no pudo robar con un contacto nuevo")


func test_immunity_blocks_third_player() -> void:
	var sim := _sim_with_carrier(0)
	sim.participants[1].position = sim.participants[0].position + Vector2(30, 0)
	_idle(sim)
	_idle(sim, 30)
	sim.participants[2].position = sim.participants[1].position + Vector2(0, 20)
	_idle(sim, 100)
	check(sim.carrier == 1, "robó a un portador inmune")
	_idle(sim, 60)
	check(sim.carrier == 2, "el contacto no valió al terminar la inmunidad")


func test_simultaneous_steal_is_single_and_deterministic() -> void:
	var thieves := {}
	for s in 20:
		var results: Array[int] = []
		for repeat in 2:
			var sim := _sim_with_carrier(0, s)
			sim.participants[1].position = sim.participants[0].position + Vector2(30, 0)
			sim.participants[2].position = sim.participants[0].position - Vector2(30, 0)
			_idle(sim)
			check(sim.transfers == 1, "más de una transferencia en un tick")
			results.append(sim.carrier)
		check(results[0] == results[1], "robo simultáneo no determinista")
		thieves[results[0]] = true
	check(thieves.size() == 2, "el empate favorece siempre al mismo índice")


func test_carrier_is_slower_and_diagonal_is_normalized() -> void:
	var sim := _sim()
	var center := MazeData.cell_to_world(sim.maze.center)
	var speeds: Array[float] = []
	for command: Vector2 in [Vector2.RIGHT, Vector2(1, 1)]:
		var p := sim.participants[2]
		p.velocity = Vector2.ZERO
		for i in 12:
			p.position = center + Vector2(0, -90)
			var before := p.position
			sim.carrier = 0
			sim._move(p, MoveCommand.new(command))
			if i == 11:
				speeds.append(before.distance_to(p.position))
	check(absf(speeds[0] - speeds[1]) < 0.01, "la diagonal es más rápida: %s" % [speeds])
	var carrier := sim.participants[0]
	for i in 12:
		carrier.position = center
		sim._move(carrier, MoveCommand.new(Vector2.RIGHT))
	var expected := sim.balance.walk_speed * sim.balance.attribute_factor(carrier.stats.speed) * 0.85
	check(absf(carrier.velocity.length() - expected) < 0.5, "el portador no va un 15% más lento")


func test_steal_cycles_always_end() -> void:
	var balance := BalanceConfig.new()
	check(is_equal_approx(balance.carrier_factor(6), 0.85), "el antibloqueo actúa antes de tiempo")
	check(is_equal_approx(balance.carrier_factor(500), 1.1), "el antibloqueo no tiene tope")
	# Con esta semilla dos bots difíciles se robaban el tesoro sin fin.
	var session := MatchRunner.run(_settings(1012, MazeSize.Tier.SMALL, 2))
	check(session.sim.is_finished() and session.sim.elapsed() < 300.0, "ciclo de robos: %.0f s" % session.sim.elapsed())


func test_stamina() -> void:
	var sim := _sim()
	var p := sim.participants[0]
	var start := p.position
	for i in 600:
		p.position = start
		sim._move(p, MoveCommand.new(Vector2.RIGHT, not p.exhausted))
		if p.exhausted:
			break
	check(p.exhausted, "la resistencia no se agota")
	sim._move(p, MoveCommand.new(Vector2.RIGHT, true))
	check(not p.running, "corre agotado")
	_idle(sim, 600)
	check(is_equal_approx(p.stamina_ratio(), 1.0), "la resistencia no se recupera")


func test_nobody_crosses_walls() -> void:
	var sim := _sim()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var commands: Array[MoveCommand] = [MoveCommand.new(), MoveCommand.new(), MoveCommand.new()]
	for i in 6000:
		if i % 20 == 0:
			for c in commands:
				c.direction = Vector2.from_angle(rng.randf() * TAU)
				c.run = rng.randf() < 0.5
		sim.step(commands)
		for p in sim.participants:
			if sim.maze.is_wall_tile(Vector2i((p.position / MazeData.TILE).floor())):
				check(false, "participante dentro de una pared")
				return
	check(true, "")


# --- IA ---

func test_bot_only_knows_what_it_saw() -> void:
	var session := MatchSession.new(_settings(11, MazeSize.Tier.MEDIUM))
	var seen: Array[Dictionary] = [{}, {}, {}]
	for i in 1200:
		for b in 3:
			seen[b].merge(BotPercept.gather(session.sim, b).seen)
		session.step()
		if session.sim.is_finished():
			break
	for b in 3:
		var memory := session.brains[b].memory
		check(memory.known_count == seen[b].size(), "el bot %d conoce celdas que no vio" % b)
		check(memory.known_count < session.maze.cols * session.maze.rows, "el bot %d conoce todo" % b)
	for path: String in ["bot_brain", "maze_memory"]:
		var source := FileAccess.get_file_as_string("res://scripts/ai/%s.gd" % path)
		for forbidden: String in ["MazeGenerator", "sim.", ".maze", "mask_at", "distances_from"]:
			check(not source.contains(forbidden), "%s usa %s" % [path, forbidden])


func test_bots_finish_small() -> void:
	_check_bots_finish(MazeSize.Tier.SMALL)


func test_bots_finish_medium() -> void:
	_check_bots_finish(MazeSize.Tier.MEDIUM)


func test_bots_finish_large() -> void:
	_check_bots_finish(MazeSize.Tier.LARGE)


func test_bots_finish_giant() -> void:
	_check_bots_finish(MazeSize.Tier.GIANT)


func test_memory_forgets_and_revisits_last_longer() -> void:
	var memory := MazeMemory.new(5, 5)
	memory.observe({Vector2i(1, 1): 2, Vector2i(2, 1): 8}, 0.0)
	memory.observe({Vector2i(2, 1): 8}, 10.0)
	memory.forget(45.0, 30.0)
	check(not memory.knows(Vector2i(1, 1)), "no olvidó un pasillo viejo")
	check(memory.knows(Vector2i(2, 1)) and memory.known_count == 1, "olvidó un pasillo familiar")


func test_plan_avoids_cells() -> void:
	var maze := MazeGenerator.generate_fallback(1, Vector2i(5, 5))
	var memory := MazeMemory.new(5, 5)
	for y in 5:
		for x in 5:
			memory.observe({Vector2i(x, y): maze.mask_at(Vector2i(x, y))})
	var blocked: Array[Vector2i] = [Vector2i(2, 0)]
	var path := memory.plan(Vector2i(0, 0), Vector2i(4, 0), 1.0, 0.0, 0, Vector2i(0, 0), blocked)
	check(path.size() == 6 and not path.has(Vector2i(2, 0)), "no esquivó la celda: %s" % [path])


func test_all_bot_states_are_used() -> void:
	var used := {}
	for s in 12:
		var session := MatchSession.new(_settings(s, MazeSize.Tier.SMALL, 2))
		while not session.sim.is_finished():
			session.step()
			for brain in session.brains:
				used[brain.state] = true
	for state_name: String in BotBrain.State:
		check(used.has(BotBrain.State[state_name]), "estado sin uso: " + state_name)


func test_personality_changes_play() -> void:
	var ambush_ticks: Array[int] = []
	for kind: String in ["aggressive", "strategic"]:
		var ticks := 0
		for s in 10:
			var settings := _settings(s, MazeSize.Tier.MEDIUM, 2)
			for i in 3:
				settings.characters[i] = settings.characters[i].duplicate()
				settings.characters[i].personality = load("res://data/personalities/%s.tres" % kind)
			var session := MatchSession.new(settings)
			while not session.sim.is_finished():
				session.step()
				for brain in session.brains:
					ticks += int(brain.state == BotBrain.State.INTERCEPT)
		ambush_ticks.append(ticks)
	check(ambush_ticks[1] > ambush_ticks[0] * 1.5, "la estrategia no se nota: %s" % [ambush_ticks])


func test_bots_level_hard_beats_easy() -> void:
	var hard_wins := 0
	for s in 60:
		var settings := _settings(500 + s, MazeSize.Tier.MEDIUM)
		settings.bot_levels = [BotDifficulty.Level.EASY, BotDifficulty.Level.EASY, BotDifficulty.Level.EASY]
		settings.bot_levels[s % 3] = BotDifficulty.Level.HARD
		hard_wins += int(MatchRunner.run(settings).sim.winner == s % 3)
	print("       difícil contra dos fáciles: %d/60 victorias" % hard_wins)
	check(hard_wins >= 28, "el nivel difícil no se nota: %d/60" % hard_wins)


func test_match_is_reproducible() -> void:
	var a := MatchRunner.run(_settings(42, MazeSize.Tier.SMALL))
	var b := MatchRunner.run(_settings(42, MazeSize.Tier.SMALL))
	check(a.sim.ticks == b.sim.ticks and a.sim.winner == b.sim.winner, "la misma semilla dio otro resultado")


func test_translations_are_complete() -> void:
	var file := FileAccess.open("res://localization/strings.csv", FileAccess.READ)
	var keys := {}
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() > 1:
			check(row.size() == 5 and not row.has("") and not keys.has(row[0]), "traducción incompleta: %s" % row[0])
			keys[row[0]] = true
	for stats in CharacterDatabase.get_all():
		check(keys.has(stats.animal_key) and keys.has(stats.specialty_key), "faltan textos de %s" % stats.id)
		check(keys.has("DESC_" + String(stats.id).to_upper()), "sin descripción: %s" % stats.id)
	for id in EnvironmentDatabase.IDS:
		check(keys.has(EnvironmentDatabase.get_style(id).name_key), "ambientación sin nombre: %s" % id)
	for step: String in TutorialSession.Step.keys():
		check(step == "DONE" or keys.has("TUT_" + step), "paso del tutorial sin texto: %s" % step)
	# Toda clave usada en el código debe existir.
	var regex := RegEx.create_from_string("\"([A-Z]+(?:_[A-Z]+)+)\"")
	for folder: String in ["ui", "gameplay"]:
		for name in DirAccess.get_files_at("res://scripts/%s" % folder):
			if name.ends_with(".gd"):
				for found in regex.search_all(FileAccess.get_file_as_string("res://scripts/%s/%s" % [folder, name])):
					check(keys.has(found.get_string(1)), "clave sin traducir: %s" % found.get_string(1))


# --- Campeonato ---

func test_characters_share_budget() -> void:
	var ids := {}
	for stats in CharacterDatabase.get_all():
		ids[stats.id] = true
		check(is_equal_approx(stats.attribute_total(), 250.0), "%s no respeta el presupuesto" % stats.id)
		check(stats.personality != null and stats.portrait != null and stats.specialty_key != "", "%s incompleto" % stats.id)
		check(ResourceLoader.exists(CharacterView.SHEET_PATH % stats.id), "%s sin lámina" % stats.id)
	check(ids.size() == 21, "no hay 21 personajes")


func test_schedule_meets_every_pair_once() -> void:
	for s in 50:
		var errors := LeagueSchedule.validate(LeagueSchedule.build(s))
		check(errors.is_empty(), "calendario %d inválido: %s" % [s, errors])
	var broken := LeagueSchedule.build(1)
	broken[0][0][0] = broken[0][1][0]
	check(not LeagueSchedule.validate(broken).is_empty(), "aceptó un calendario roto")


func test_points_and_single_steal_bonus() -> void:
	var result := _result(0, 0, [4, 1, 0], 30.0)
	check(result.points_of(0) == 8 and result.points_of(1) == 1 and result.points_of(2) == 0, "puntuación incorrecta")


func test_tiebreakers() -> void:
	var base := {"points": 20, "wins": 3, "steals": 5, "win_seconds": 100.0, "draw": 7}
	for change: Array in [["points", 21], ["wins", 4], ["steals", 6], ["win_seconds", 90.0], ["draw", 6]]:
		var better := Standing.new()
		var worse := Standing.new()
		for field: String in base:
			better.set(field, base[field])
			worse.set(field, base[field])
		better.set(change[0], change[1])
		check(Standing.is_better(better, worse) and not Standing.is_better(worse, better), "desempate por %s" % change[0])


func test_full_season_flow() -> void:
	var season := TournamentSeason.create(1, 77, &"max", BotDifficulty.Level.NORMAL)
	var history := CareerHistory.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var guard := 0
	while season.stage != TournamentSeason.Stage.FINISHED and guard < 200:
		guard += 1
		if season.stage == TournamentSeason.Stage.SEMIFINAL and season.pending_fixtures().size() == 3:
			var table := season.standings()
			var expected := [[0, 5, 8], [1, 4, 7], [2, 3, 6]]
			for slot in 3:
				for i in 3:
					check(season.current_fixtures()[slot].ids[i] == table[expected[slot][i]].id, "cruce de semifinal")
			for row in table:
				check(row.played == 10, "%s no jugó 10 partidas" % row.id)
		var fixture := season.pending_fixtures()[0]
		var result := _result(rng.randi_range(0, 2), rng.randi_range(0, 2), [rng.randi_range(0, 2), 0, 1], rng.randf() * 90.0 + 10.0)
		check(season.record(fixture, result), "no registró una partida pendiente")
		history.register(season, fixture)
		check(not season.record(fixture, result), "registró dos veces la misma partida")
	check(guard == 74, "la temporada tuvo %d partidas" % guard)
	check(season.champion() == season.fixtures[-1].winner_id() and season.champion() != &"", "sin campeón")
	check(history.champions.size() == 1 and history.of(season.champion())["titles"] == 1, "historial sin campeón")
	check(history.player["played"] >= 10, "historial del usuario incompleto")
	# Ida y vuelta por JSON.
	var copy := TournamentSeason.from_dict(JSON.parse_string(JSON.stringify(season.to_dict())))
	check(copy.champion() == season.champion() and copy.standings()[0].id == season.standings()[0].id, "la temporada no se restaura")
	var past := CareerHistory.from_dict(JSON.parse_string(JSON.stringify(history.to_dict(), "", true, true)))
	check(past.of(&"flash") == history.of(&"flash") and past.champions == history.champions, "el historial no se restaura")


func test_watched_equals_simulated() -> void:
	var season := TournamentSeason.create(1, 9, &"max", BotDifficulty.Level.NORMAL)
	for fixture in season.current_fixtures().slice(0, 3):
		var simulated := MatchRunner.official_result(season.settings_for(fixture))
		var settings := season.settings_for(fixture)
		settings.human_index = -1
		var watched := MatchSession.new(settings)
		for i in 500:
			watched.step()
		MatchRunner.finish(watched)
		check(MatchResult.from_sim(watched.sim).to_dict() == simulated.to_dict(), "observar cambia el resultado")


func test_interrupted_match_is_restored() -> void:
	var settings := _settings(21, MazeSize.Tier.SMALL)
	settings.human_index = 0
	var original := MatchSession.new(settings)
	var log := InputLog.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var command := MoveCommand.new()
	for i in 900:
		if i % 25 == 0:
			command = MoveCommand.new(Vector2.from_angle(rng.randf() * TAU) * rng.randf(), rng.randf() < 0.5)
		original.step(log.push(command))
	var restored := MatchSession.new(settings)
	var saved := InputLog.from_dict(JSON.parse_string(JSON.stringify(log.to_dict())))
	while not saved.replay(restored, 5):
		pass
	check(restored.sim.ticks == original.sim.ticks, "duración distinta al restaurar")
	for i in 3:
		check(restored.sim.participants[i].position == original.sim.participants[i].position, "posición distinta al restaurar")
	check(restored.sim.carrier == original.sim.carrier, "portador distinto al restaurar")


func test_save_recovers_from_damage() -> void:
	var store := SaveStore.new("user://test_save.json")
	for suffix: String in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(store.path + suffix)
	check(store.read().is_empty(), "leyó un guardado inexistente")
	check(store.write({"value": 1}) and store.write({"value": 2}), "no pudo guardar")
	check(store.read()["value"] == 2 and not store.recovered, "no leyó lo último")
	var file := FileAccess.open(store.path, FileAccess.WRITE)
	file.store_string("{\"version\":1,\"body\":\"cort")
	file.close()
	check(store.read()["value"] == 1 and store.recovered, "no usó el respaldo")
	check(store.write({"value": 3}) and store.read()["value"] == 3, "no volvió a guardar")
	DirAccess.remove_absolute(store.path)
	check(store.read()["value"] == 1, "el respaldo sano se pisó con datos rotos")
	for suffix: String in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(store.path + suffix)


# --- Presentación, tutorial y preferencias ---

func test_environments_are_complete_and_drawn_fairly() -> void:
	for id in EnvironmentDatabase.IDS:
		var style := EnvironmentDatabase.get_style(id)
		check(style.id == id and style.atlas.get_size() == Vector2(768, 480), "ambientación incompleta: %s" % id)
		var length := 0.0
		for layer: String in ["base", "chase", "home"]:
			var stream: AudioStreamOggVorbis = load("res://assets/audio/music/%s_%s.ogg" % [id, layer])
			check(stream.get_length() > 20.0 and (length == 0.0 or absf(stream.get_length() - length) < 0.001), "capas desparejas: %s" % id)
			length = stream.get_length()
		check(ResourceLoader.exists("res://assets/audio/ambience/%s.ogg" % id), "sin sonido ambiente: %s" % id)
	for s in 200:
		var order := EnvironmentDatabase.draw(s, 12)
		check(order == EnvironmentDatabase.draw(s, 12) and order.size() == 12, "sorteo no reproducible")
		for id in EnvironmentDatabase.IDS:
			check(order.count(id) == 2, "sorteo desparejo con semilla %d" % s)
		for i in range(1, order.size()):
			check(order[i] != order[i - 1], "ambientación repetida con semilla %d" % s)


func test_environment_does_not_change_the_match() -> void:
	var settings := _settings(42, MazeSize.Tier.SMALL)
	var a := MatchRunner.run(settings)
	settings.environment = &"space"
	var b := MatchRunner.run(settings)
	check(a.sim.ticks == b.sim.ticks and a.sim.winner == b.sim.winner, "la ambientación cambió el resultado")


## Un jugador que sigue las indicaciones, y otro que siempre corre, pasan por todos
## los pasos y terminan ganando, con cualquier personaje.
func test_tutorial_teaches_every_step() -> void:
	for id in CharacterDatabase.IDS:
		for hurry: bool in [false, true]:
			var session := TutorialSession.create(id)
			var seen: Array = [session.current]
			session.step_changed.connect(func(step: TutorialSession.Step) -> void: seen.append(step))
			var me := session.sim.participants[0]
			for tick in 60 * 180:
				if session.sim.is_finished():
					break
				var run := hurry or session.current == TutorialSession.Step.RUN
				session.step(session.steer(me, session._goal(), run))
			check(session.sim.winner == 0, "tutorial sin ganar: %s corriendo %s" % [id, hurry])
			check(seen == range(TutorialSession.Step.size()), "pasos del tutorial de %s: %s" % [id, seen])


func test_preferences_survive_and_accept_old_saves() -> void:
	var p := Preferences.new()
	p.language = "it"
	p.music = 0
	p.vibration = false
	var copy := Preferences.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	check(copy.to_dict() == p.to_dict(), "preferencias distintas al recargar")
	var old := Preferences.from_dict({})
	check(old.music == 3 and old.effects == 3 and old.vibration and old.language == "", "mal valor inicial")


# --- Publicidad y compras ---

## Imita al plugin de Android para probar las reglas sin un teléfono.
class FakeStore extends Object:
	signal consent_finished(allowed: bool)
	signal interstitial_failed(reason: String)
	signal interstitial_closed
	signal price_received(price: String)
	signal ownership_received(state: int)
	signal purchase_failed(code: int)
	var consent := true
	var fill := true
	var ready := false
	var shown := 0
	var ownership := 0

	func startAds(_children: bool) -> void:
		consent_finished.emit(consent)

	func loadInterstitial(_unit: String) -> void:
		ready = fill

	func isInterstitialReady() -> bool:
		return ready

	func showInterstitial() -> void:
		ready = false
		shown += 1

	func startBilling(_product: String, _key: String) -> void:
		refreshPurchases()

	func refreshPurchases() -> void:
		price_received.emit("$ 1")
		ownership_received.emit(ownership)

	func buy() -> void:
		pass


func _ads(state: MonetizationState, store: FakeStore, every: int = 3) -> Node:
	var config := MonetizationConfig.new()
	config.matches_per_ad = every
	var ads: Node = load("res://scripts/monetization/ads_manager.gd").new()
	ads.setup(config, state, store)
	return ads


func test_ads_follow_the_match_counter() -> void:
	for every: int in [2, 3]:
		var store := FakeStore.new()
		var ads := _ads(MonetizationState.new(), store, every)
		ads.start()
		var continued := [0]
		for played in range(1, every * 3 + 1):
			ads.register_match()
			ads.show_if_due(func() -> void: continued[0] += 1)
			check(store.shown == played / every, "anuncio fuera de lugar en la partida %d" % played)
			if played % every == 0:
				check(continued[0] == played - 1, "siguió antes de cerrar el anuncio")
				store.interstitial_closed.emit()
			check(continued[0] == played, "no se pudo continuar tras la partida %d" % played)
		ads.free()
		store.free()


func test_missing_ads_never_block() -> void:
	# Sin plugin, sin consentimiento o sin anuncio cargado, siempre se sigue jugando.
	for case: String in ["plugin", "consent", "fill"]:
		var store := FakeStore.new()
		store.consent = case != "consent"
		store.fill = case != "fill"
		var state := MonetizationState.new()
		var ads := _ads(state, null if case == "plugin" else store)
		ads.start()
		var continued := [0]
		for i in 5:
			ads.register_match()
			ads.show_if_due(func() -> void: continued[0] += 1)
		check(continued[0] == 5 and store.shown == 0, "se trabó sin %s" % case)
		check(ads.is_due(), "se perdió el anuncio pendiente sin %s" % case)
		if case == "fill":
			# Vuelve la conexión: aparece en la siguiente transición.
			store.fill = true
			ads.register_match()
			ads.show_if_due(func() -> void: pass)
			check(store.shown == 1 and state.matches == 0, "no recuperó el anuncio pendiente")
		ads.free()
		store.free()


func test_purchase_is_restored_and_verified() -> void:
	var store := FakeStore.new()
	var state := MonetizationState.new()
	var ads := _ads(state, store)
	ads.start()
	var billing: Node = load("res://scripts/monetization/billing_manager.gd").new()
	billing.setup(MonetizationConfig.new(), state, store)
	var restored := []
	billing.restored.connect(func(found: bool) -> void: restored.append(found))
	check(billing.price == "$ 1" and not billing.is_owned(), "estado inicial incorrecto")
	billing.restore()
	store.purchase_failed.emit(1)
	check(restored == [false] and not billing.is_owned(), "quitó anuncios sin compra")
	store.ownership = 2
	billing.restore()
	check(billing.pending and not billing.is_owned(), "un pago pendiente no es una compra")
	store.ownership = 1
	billing.restore()
	check(restored.back() and billing.is_owned() and not billing.pending, "no restauró la compra")
	for i in 9:
		ads.register_match()
		ads.show_if_due(func() -> void: pass)
	check(store.shown == 0, "mostró anuncios después de la compra")
	# Sin conexión vale lo último verificado, incluso al volver a abrir el juego.
	store.ownership = -1
	billing.restore()
	var reopened := MonetizationState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	check(billing.is_owned() and reopened.ads_removed, "perdió la compra sin conexión")
	# Una devolución confirmada por Google sí la quita.
	store.ownership = 0
	billing.restore()
	check(not billing.is_owned(), "conservó una compra devuelta")
	check(MonetizationState.from_dict({}).matches == 0, "no acepta guardados anteriores")
	billing.free()
	ads.free()
	store.free()


# --- Utilidades ---

func _result(winner: int, first_pick: int, steals: Array, seconds: float) -> MatchResult:
	var result := MatchResult.new()
	result.winner = winner
	result.first_pick = first_pick
	result.steals.assign(steals)
	result.seconds = seconds
	return result


## Informe por personaje: juega `count` ligas completas entre bots.
func _print_league(first_seed: int, count: int) -> void:
	for s in range(first_seed, first_seed + count):
		var season := TournamentSeason.create(1, s, &"max", BotDifficulty.Level.NORMAL)
		for fixture in season.fixtures.slice(0, 70):
			season.record(fixture, MatchRunner.official_result(season.settings_for(fixture)))
		for row in season.standings():
			print("LIGA %s %d %d %d" % [row.id, row.wins, row.points, row.steals])


func _check_bots_finish(tier: int) -> void:
	for level in 3:
		for s in 4:
			var session := MatchRunner.run(_settings(s * 31 + 7, tier, level))
			var where := "tamaño %d nivel %d semilla %d" % [tier, level, session.settings.seed_value]
			check(session.sim.is_finished(), "partida sin terminar: " + where)
			for brain in session.brains:
				check(brain.stuck_events == 0, "bot trabado (%d): %s" % [brain.stuck_events, where])


func _settings(seed_value: int, tier: int, level: int = 1) -> MatchSettings:
	var settings := MatchSettings.new()
	settings.seed_value = seed_value
	settings.tier = tier as MazeSize.Tier
	settings.difficulty = level as BotDifficulty.Level
	settings.characters = _trio()
	return settings


func _trio() -> Array[CharacterStats]:
	return CharacterDatabase.get_all().slice(0, 3)


func _sim(seed_value: int = 1) -> MatchSim:
	return MatchSim.new(MazeGenerator.generate(seed_value, Vector2i(13, 9)),
			_trio(), BalanceConfig.new())


## Portador en la sala central; los otros dos siguen en sus entradas.
func _sim_with_carrier(index: int, seed_value: int = 1) -> MatchSim:
	var sim := _sim(seed_value)
	sim.participants[index].position = sim.treasure_position
	_idle(sim)
	return sim


func _idle(sim: MatchSim, count: int = 1) -> void:
	var commands: Array[MoveCommand] = [MoveCommand.new(), MoveCommand.new(), MoveCommand.new()]
	for i in count:
		sim.step(commands)


func _print_stats(tier: int, matches: int) -> void:
	for level in 3:
		var times: Array[float] = []
		var wins := [0, 0, 0]
		var ranks := [0, 0, 0]
		var steals := 0
		var unfinished := 0
		for s in matches:
			var session := MatchRunner.run(_settings(1000 + s, tier, level))
			times.append(session.sim.elapsed())
			steals += session.sim.transfers
			if session.sim.winner < 0:
				unfinished += 1
				continue
			wins[session.sim.winner] += 1
			var dist := session.maze.distances_from(session.maze.center)
			var own := dist[session.maze.index_of(session.maze.entries[session.sim.winner])]
			var rank := 0
			for e in session.maze.entries:
				rank += int(dist[session.maze.index_of(e)] < own)
			ranks[rank] += 1
		times.sort()
		print("tamaño %d nivel %d | mediana %.0f s, p90 %.0f, máx %.0f | robos %.1f | sin terminar %d | victorias %s | por cercanía %s" % [
				tier, level, times[matches / 2], times[matches * 9 / 10], times[-1],
				steals / float(matches), unfinished, wins, ranks])
