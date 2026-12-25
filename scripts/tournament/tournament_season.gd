class_name TournamentSeason
extends RefCounted
## Temporada completa: liga de 10 jornadas, tres semifinales y final. Solo datos y
## reglas; no guarda archivos ni abre pantallas.

enum Stage { LEAGUE, SEMIFINAL, FINAL, FINISHED }

const SEMIFINAL_RANKS := [[1, 6, 9], [2, 5, 8], [3, 4, 7]]

var number: int
var seed_value: int
var player_id: StringName
var difficulty: BotDifficulty.Level
var stage: Stage = Stage.LEAGUE
var round_index: int = 0
var fixtures: Array[Fixture] = []


static func create(p_number: int, p_seed: int, p_player: StringName, p_difficulty: BotDifficulty.Level) -> TournamentSeason:
	var season := TournamentSeason.new()
	season.number = p_number
	season.seed_value = p_seed
	season.player_id = p_player
	season.difficulty = p_difficulty
	var schedule := LeagueSchedule.build(p_seed)
	assert(LeagueSchedule.validate(schedule).is_empty())
	for r in schedule.size():
		for slot in schedule[r].size():
			var ids: Array[StringName] = []
			for i: int in schedule[r][slot]:
				ids.append(CharacterDatabase.IDS[i])
			season._add_fixture(Stage.LEAGUE, r, slot, ids)
	return season


func current_fixtures() -> Array[Fixture]:
	return fixtures.filter(func(f: Fixture) -> bool: return f.stage == stage and f.round_index == round_index)


func pending_fixtures() -> Array[Fixture]:
	return current_fixtures().filter(func(f: Fixture) -> bool: return not f.is_played())


## Partida del usuario en la etapa actual, o null si quedó eliminado.
func player_fixture() -> Fixture:
	for f in current_fixtures():
		if f.ids.has(player_id):
			return f
	return null


func find(key: String) -> Fixture:
	for f in fixtures:
		if f.key() == key:
			return f
	return null


## Registra un resultado una única vez y avanza de etapa cuando corresponde.
func record(fixture: Fixture, result: MatchResult) -> bool:
	if fixture.is_played() or result.winner < 0 or not pending_fixtures().has(fixture):
		return false
	fixture.result = result
	if pending_fixtures().is_empty():
		_advance()
	return true


func champion() -> StringName:
	return fixtures[-1].winner_id() if stage == Stage.FINISHED else &""


func standings() -> Array[Standing]:
	var rows: Dictionary = {}
	for id in CharacterDatabase.IDS:
		var row := Standing.new()
		row.id = id
		row.draw = hash([seed_value, "draw", String(id)])
		rows[id] = row
	for f in fixtures:
		if f.stage != Stage.LEAGUE or not f.is_played():
			continue
		for i in 3:
			var row: Standing = rows[f.ids[i]]
			row.played += 1
			row.points += f.result.points_of(i)
			row.steals += f.result.steals[i]
			row.first_picks += int(f.result.first_pick == i)
			if f.result.winner == i:
				row.wins += 1
				row.win_seconds += f.result.seconds
	var table: Array[Standing] = []
	table.assign(rows.values())
	table.sort_custom(Standing.is_better)
	return table


func tier_for(fixture: Fixture) -> MazeSize.Tier:
	match fixture.stage:
		Stage.LEAGUE:
			return MazeSize.Tier.SMALL if fixture.round_index < 5 else MazeSize.Tier.MEDIUM
		Stage.SEMIFINAL:
			return MazeSize.Tier.LARGE
	return MazeSize.Tier.GIANT


## Ambientación de la jornada; las semifinales y la final también tienen la suya.
func environment_for(fixture: Fixture) -> StringName:
	var day := fixture.round_index + (0 if fixture.stage == Stage.LEAGUE else LeagueSchedule.ROUNDS + fixture.stage - Stage.SEMIFINAL)
	return EnvironmentDatabase.draw(seed_value, LeagueSchedule.ROUNDS + 2)[day]


## La semilla depende solo de la temporada y la partida: observar o simular da
## exactamente el mismo resultado.
func settings_for(fixture: Fixture) -> MatchSettings:
	var settings := MatchSettings.new()
	settings.seed_value = hash([seed_value, fixture.key()])
	settings.tier = tier_for(fixture)
	settings.difficulty = difficulty
	settings.environment = environment_for(fixture)
	settings.human_index = fixture.ids.find(player_id)
	for id in fixture.ids:
		settings.characters.append(CharacterDatabase.get_character(id))
	return settings


func to_dict() -> Dictionary:
	return {
		"number": number, "seed": seed_value, "player": String(player_id), "difficulty": difficulty,
		"stage": stage, "round": round_index,
		"fixtures": fixtures.map(func(f: Fixture) -> Dictionary: return f.to_dict()),
	}


static func from_dict(data: Dictionary) -> TournamentSeason:
	var season := TournamentSeason.new()
	season.number = int(data["number"])
	season.seed_value = int(data["seed"])
	season.player_id = StringName(data["player"])
	season.difficulty = int(data["difficulty"]) as BotDifficulty.Level
	season.stage = int(data["stage"]) as Stage
	season.round_index = int(data["round"])
	for entry: Dictionary in data["fixtures"]:
		season.fixtures.append(Fixture.from_dict(entry))
	return season


func _advance() -> void:
	match stage:
		Stage.LEAGUE:
			round_index += 1
			if round_index < LeagueSchedule.ROUNDS:
				return
			var table := standings()
			for slot in SEMIFINAL_RANKS.size():
				var ids: Array[StringName] = []
				for rank: int in SEMIFINAL_RANKS[slot]:
					ids.append(table[rank - 1].id)
				_add_fixture(Stage.SEMIFINAL, 0, slot, ids)
			stage = Stage.SEMIFINAL
			round_index = 0
		Stage.SEMIFINAL:
			var finalists: Array[StringName] = []
			for f in current_fixtures():
				finalists.append(f.winner_id())
			_add_fixture(Stage.FINAL, 0, 0, finalists)
			stage = Stage.FINAL
		Stage.FINAL:
			stage = Stage.FINISHED


func _add_fixture(p_stage: Stage, p_round: int, slot: int, ids: Array[StringName]) -> void:
	var fixture := Fixture.new()
	fixture.stage = p_stage
	fixture.round_index = p_round
	fixture.slot = slot
	fixture.ids = ids
	fixtures.append(fixture)
