class_name MatchResult
extends RefCounted
## Resultado oficial de una partida, igual para jugadas, observadas y simuladas.

const POINTS_WIN := 5
const POINTS_FIRST_PICK := 2
const POINTS_STEAL := 1

var winner: int
var first_pick: int
var steals: Array[int] = [0, 0, 0]
var seconds: float


static func from_sim(sim: MatchSim) -> MatchResult:
	var result := MatchResult.new()
	result.winner = sim.winner
	result.seconds = sim.elapsed()
	for p in sim.participants:
		result.steals[p.index] = p.steals
		if p.picked_first:
			result.first_pick = p.index
	return result


func points_of(index: int) -> int:
	return int(index == winner) * POINTS_WIN + int(index == first_pick) * POINTS_FIRST_PICK \
			+ int(steals[index] > 0) * POINTS_STEAL


func to_dict() -> Dictionary:
	return {"winner": winner, "first_pick": first_pick, "steals": steals, "seconds": seconds}


static func from_dict(data: Dictionary) -> MatchResult:
	var result := MatchResult.new()
	result.winner = int(data["winner"])
	result.first_pick = int(data["first_pick"])
	for i in 3:
		result.steals[i] = int(data["steals"][i])
	result.seconds = float(data["seconds"])
	return result
