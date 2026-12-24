class_name CareerHistory
extends RefCounted
## Historial permanente de partidas oficiales. No se reinicia entre temporadas.

const EMPTY := {"played": 0, "wins": 0, "picks": 0, "steals": 0, "best_time": 0.0,
		"streak": 0, "best_streak": 0, "finals": 0, "titles": 0}

var champions: Array[Dictionary] = []
var seasons_started: int = 0
## Totales del usuario, con cualquier personaje.
var player: Dictionary = EMPTY.duplicate()
var titles_by_character: Dictionary = {}
var _characters: Dictionary = {}


func of(id: StringName) -> Dictionary:
	return _characters.get(String(id), EMPTY)


func register(season: TournamentSeason, fixture: Fixture) -> void:
	for i in 3:
		var id := String(fixture.ids[i])
		if not _characters.has(id):
			_characters[id] = EMPTY.duplicate()
		_add(_characters[id], fixture, i)
		if fixture.ids[i] == season.player_id:
			_add(player, fixture, i)
	if fixture.stage == TournamentSeason.Stage.FINAL:
		var champion := String(fixture.winner_id())
		var by_player := fixture.winner_id() == season.player_id
		champions.append({"season": season.number, "id": champion, "player": by_player})
		if by_player:
			titles_by_character[champion] = int(titles_by_character.get(champion, 0)) + 1


func to_dict() -> Dictionary:
	return {"champions": champions, "seasons": seasons_started, "player": player,
			"titles": titles_by_character, "characters": _characters}


static func from_dict(data: Dictionary) -> CareerHistory:
	var history := CareerHistory.new()
	history.seasons_started = int(data["seasons"])
	for entry: Dictionary in data["champions"]:
		history.champions.append({"season": int(entry["season"]), "id": entry["id"], "player": entry["player"]})
	history.player = _read(data["player"])
	for id: String in data["titles"]:
		history.titles_by_character[id] = int(data["titles"][id])
	for id: String in data["characters"]:
		history._characters[id] = _read(data["characters"][id])
	return history


static func _add(record: Dictionary, fixture: Fixture, index: int) -> void:
	var result := fixture.result
	var is_final := fixture.stage == TournamentSeason.Stage.FINAL
	record["played"] += 1
	record["picks"] += int(result.first_pick == index)
	record["steals"] += result.steals[index]
	record["finals"] += int(is_final)
	if result.winner != index:
		record["streak"] = 0
		return
	record["wins"] += 1
	record["titles"] += int(is_final)
	record["streak"] += 1
	record["best_streak"] = maxi(record["best_streak"], record["streak"])
	if record["best_time"] <= 0.0 or result.seconds < record["best_time"]:
		record["best_time"] = result.seconds


static func _read(data: Dictionary) -> Dictionary:
	var record := EMPTY.duplicate()
	for field: String in record:
		if data.has(field):
			record[field] = float(data[field]) if field == "best_time" else int(data[field])
	return record
