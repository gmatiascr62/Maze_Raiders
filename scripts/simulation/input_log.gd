class_name InputLog
extends RefCounted
## Movimientos del usuario, comprimidos. Como la partida es determinista, volver a
## aplicarlos reconstruye exactamente una partida interrumpida.

const ANGLES := 64
const LEVELS := 4

var _codes: Array[int] = []
var _counts: Array[int] = []


## Lleva un comando a los valores representables. Lo jugado y lo guardado coinciden.
static func encode(command: MoveCommand) -> int:
	var level := roundi(minf(command.direction.length(), 1.0) * LEVELS)
	if level == 0:
		return 0
	var angle := posmod(roundi(command.direction.angle() / TAU * ANGLES), ANGLES)
	return 1 + angle + ANGLES * (level - 1) + (ANGLES * LEVELS if command.run else 0)


static func decode(code: int) -> MoveCommand:
	if code == 0:
		return MoveCommand.new()
	var value := code - 1
	var run := value >= ANGLES * LEVELS
	value %= ANGLES * LEVELS
	var direction := Vector2.from_angle(value % ANGLES * TAU / ANGLES) * (value / ANGLES + 1.0) / LEVELS
	return MoveCommand.new(direction, run)


## Anota el comando y devuelve el que debe usar la partida.
func push(command: MoveCommand) -> MoveCommand:
	var code := encode(command)
	if not _codes.is_empty() and _codes[-1] == code:
		_counts[-1] += 1
	else:
		_codes.append(code)
		_counts.append(1)
	return decode(code)


func total_ticks() -> int:
	var total := 0
	for count in _counts:
		total += count
	return total


## Reproduce hasta `budget_msec` y devuelve verdadero al terminar.
func replay(session: MatchSession, budget_msec: int = 0) -> bool:
	var start := Time.get_ticks_msec()
	var tick := 0
	for i in _codes.size():
		var command := decode(_codes[i])
		var end := tick + _counts[i]
		while session.sim.ticks < end:
			if session.sim.is_finished():
				return true
			session.step(command)
			if budget_msec > 0 and Time.get_ticks_msec() - start >= budget_msec:
				return false
		tick = end
	return true


func to_dict() -> Dictionary:
	return {"codes": _codes, "counts": _counts}


static func from_dict(data: Dictionary) -> InputLog:
	var log := InputLog.new()
	for code: float in data["codes"]:
		log._codes.append(int(code))
	for count: float in data["counts"]:
		log._counts.append(int(count))
	return log
