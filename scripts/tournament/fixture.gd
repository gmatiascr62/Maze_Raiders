class_name Fixture
extends RefCounted
## Una partida del campeonato: quiénes juegan, dónde y, al terminar, el resultado.

var stage: TournamentSeason.Stage
var round_index: int
var slot: int
var ids: Array[StringName] = []
var result: MatchResult


func key() -> String:
	return "%d-%d-%d" % [stage, round_index, slot]


func is_played() -> bool:
	return result != null


func winner_id() -> StringName:
	return ids[result.winner]


func to_dict() -> Dictionary:
	return {"stage": stage, "round": round_index, "slot": slot, "ids": ids.map(func(id: StringName) -> String: return id),
			"result": result.to_dict() if result else null}


static func from_dict(data: Dictionary) -> Fixture:
	var fixture := Fixture.new()
	fixture.stage = int(data["stage"]) as TournamentSeason.Stage
	fixture.round_index = int(data["round"])
	fixture.slot = int(data["slot"])
	for id: String in data["ids"]:
		fixture.ids.append(StringName(id))
	if data["result"] != null:
		fixture.result = MatchResult.from_dict(data["result"])
	return fixture
