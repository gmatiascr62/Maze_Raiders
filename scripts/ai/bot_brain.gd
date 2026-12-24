class_name BotBrain
extends RefCounted
## Explora, recuerda, persigue, embosca, esquiva y administra su resistencia según
## la personalidad del personaje y la dificultad.
## Solo decide a partir de un BotPercept; no tiene acceso al laberinto ni a MatchSim.

enum State { EXPLORE, SEEK_TREASURE, CHASE, INTERCEPT, RETURN_TO_BASE, EVADE, RECOVER_STAMINA,
		STUNNED, VICTORY, DEFEAT }

const ALIGN_TOLERANCE := 8.0
const ARRIVE_DISTANCE := 10.0
const CHASE_RANGE := 3
const STUCK_SECONDS := 1.5
const FORGET_INTERVAL := 1.0
## Celdas extra que acepta recorrer para esquivar a un rival.
const MAX_DETOUR := 8

var state: State = State.EXPLORE
var memory: MazeMemory
var stuck_events: int = 0

var _difficulty: BotDifficulty
var _stats: CharacterStats
var _personality: BotPersonality
var _clock: float = 0.0
var _last_cell := Vector2i(-1, -1)
var _forget_left: float = FORGET_INTERVAL
var _rng := RandomNumberGenerator.new()
var _noise_seed: int
var _path: Array[Vector2i] = []
var _decision_left: float = 0.0
var _sprinting: bool = false
var _wants_intercept: bool = false
var _last_carrier: int = -1
var _anchor: Vector2
var _still_time: float = 0.0


func _init(cols: int, rows: int, stats: CharacterStats, difficulty: BotDifficulty, seed_value: int) -> void:
	memory = MazeMemory.new(cols, rows)
	_stats = stats
	_personality = stats.personality if stats.personality else BotPersonality.new()
	_difficulty = difficulty
	_rng.seed = seed_value
	_noise_seed = _rng.randi()
	# Desfase inicial: los bots no replanifican todos en el mismo fotograma.
	_decision_left = _rng.randf() * 0.1


func finish(won: bool) -> void:
	state = State.VICTORY if won else State.DEFEAT


func think(percept: BotPercept) -> MoveCommand:
	_clock += MatchSim.TICK
	if percept.stunned:
		state = State.STUNNED
		_path.clear()
		_decision_left = 0.0
		_still_time = 0.0
		return MoveCommand.new()
	memory.observe(percept.seen, _clock)
	_forget()
	var cell := MazeData.world_to_cell(percept.position)
	while not _path.is_empty() and _path[0] == cell \
			and percept.position.distance_to(MazeData.cell_to_world(cell)) <= ARRIVE_DISTANCE:
		_path.pop_front()
	_decision_left -= MatchSim.TICK
	if cell != _last_cell:
		_last_cell = cell
		if _makes_mistake(cell):
			_decision_left = _difficulty.reaction_seconds + 0.6
	if _decision_left <= 0.0 or (_path.is_empty() and state != State.INTERCEPT):
		_decision_left = _difficulty.reaction_seconds
		_decide(percept, cell)
	var direction := _steer(percept, cell)
	_watch_stuck(percept.position, direction)
	return MoveCommand.new(direction, _should_run(percept))


func _decide(percept: BotPercept, cell: Vector2i) -> void:
	var radar := percept.radar
	if radar.carrier != _last_carrier:
		_last_carrier = radar.carrier
		var chance := _difficulty.intercept_chance * _stats.strategy / 50.0 * _personality.intercept_bias
		_wants_intercept = _rng.randf() < chance
	var goal: Vector2i
	var unknown_cost := _personality.unknown_distrust
	var avoid: Array[Vector2i] = []
	if radar.carrier == percept.index:
		state = State.RETURN_TO_BASE
		goal = MazeData.world_to_cell(radar.bases[percept.index])
		unknown_cost *= 1.7
		avoid = _threats(percept, cell, goal)
	elif radar.carrier == MatchSim.NOBODY:
		goal = MazeData.world_to_cell(radar.treasure)
		state = State.SEEK_TREASURE if memory.knows(goal) else State.EXPLORE
	else:
		goal = MazeData.world_to_cell(radar.treasure)
		state = State.CHASE
		var gate := MazeData.world_to_cell(radar.bases[radar.carrier])
		if _gap(cell, goal) > CHASE_RANGE:
			var ambush := _ambush_cell(cell, goal, gate) if _wants_intercept else goal
			if ambush != goal:
				goal = ambush
				state = State.INTERCEPT
			elif not _sprinting:
				state = State.RECOVER_STAMINA
	var heading := _path[0] if not _path.is_empty() else cell
	var noise := _difficulty.route_noise * (1.5 - _stats.orientation / 100.0)
	_path = memory.plan(cell, goal, unknown_cost, noise, _noise_seed, heading)
	if not avoid.is_empty() and _crosses(_path, avoid):
		var detour := memory.plan(cell, goal, unknown_cost, noise, _noise_seed, heading, avoid)
		if not detour.is_empty() and detour.size() + _gap(detour[-1], goal) \
				<= _path.size() + _gap(_path[-1], goal) + MAX_DETOUR:
			_path = detour
			state = State.EVADE


## Celdas ocupadas por rivales activos y cercanos, cuando ya podrían robarle.
func _threats(percept: BotPercept, cell: Vector2i, base: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for i in percept.radar.positions.size():
		if i == percept.index or percept.stunned_rivals.has(i):
			continue
		var rival := MazeData.world_to_cell(percept.radar.positions[i])
		if rival != cell and rival != base and _gap(cell, rival) <= _personality.evade_range:
			result.append(rival)
	return result


## Primer punto de la ruta probable del portador al que se puede llegar antes.
## Usa solo pasillos recordados; si no los conoce, custodia la entrada rival.
func _ambush_cell(cell: Vector2i, carrier_cell: Vector2i, gate: Vector2i) -> Vector2i:
	var mine := memory.distances_known(cell)
	var route := memory.plan(carrier_cell, gate, 1.0, 0.0, 0, carrier_cell)
	if not route.is_empty() and route[-1] == gate:
		for i in route.size():
			var reach := mine[route[i].y * memory.cols + route[i].x]
			if reach >= 0 and reach <= i:
				return route[i]
	return gate if _gap(cell, gate) <= _gap(carrier_cell, gate) else carrier_cell


## En una intersección puede tomar un pasillo al azar y tardar en corregirse.
func _makes_mistake(cell: Vector2i) -> bool:
	if _path.is_empty() or _rng.randf() >= _difficulty.mistake_chance:
		return false
	var exits: Array[Vector2i] = []
	for dir in 4:
		if memory.is_open(cell, dir):
			exits.append(cell + MazeData.DIRS[dir])
	if exits.size() < 3:
		return false
	_path = [exits[_rng.randi_range(0, exits.size() - 1)]]
	return true


func _forget() -> void:
	_forget_left -= MatchSim.TICK
	if _forget_left > 0.0 or _difficulty.memory_seconds <= 0.0:
		return
	_forget_left = FORGET_INTERVAL
	memory.forget(_clock, _difficulty.memory_seconds * _personality.memory_bias
			* (0.5 + _stats.orientation / 100.0))


static func _crosses(path: Array[Vector2i], cells: Array[Vector2i]) -> bool:
	for cell in cells:
		if path.has(cell):
			return true
	return false


func _steer(percept: BotPercept, cell: Vector2i) -> Vector2:
	if state == State.CHASE:
		var target := percept.radar.treasure
		var target_cell := MazeData.world_to_cell(target)
		if not percept.can_contact_carrier:
			# Está pegado al portador sin poder robar: lo deja alejarse.
			return Vector2.ZERO
		if target_cell == cell:
			return _toward(percept.position, target)
	if _path.is_empty():
		var center := MazeData.cell_to_world(cell)
		return Vector2.ZERO if percept.position.distance_to(center) <= ARRIVE_DISTANCE \
				else _toward(percept.position, center)
	var next := _path[0]
	var goal := MazeData.cell_to_world(next)
	var offset := goal - percept.position
	# Primero se alinea con el pasillo y después avanza, para no rozar esquinas.
	if next.x == cell.x and next.y != cell.y and absf(offset.x) > ALIGN_TOLERANCE:
		return Vector2(signf(offset.x), 0.0)
	if next.y == cell.y and next.x != cell.x and absf(offset.y) > ALIGN_TOLERANCE:
		return Vector2(0.0, signf(offset.y))
	return offset.normalized()


func _should_run(percept: BotPercept) -> bool:
	var reserve := minf(0.95, _difficulty.stamina_reserve * _personality.stamina_caution)
	if state in [State.RETURN_TO_BASE, State.EVADE, State.CHASE]:
		reserve *= 0.4
	if percept.stamina_ratio <= 0.04 or percept.exhausted:
		_sprinting = false
	elif percept.stamina_ratio >= maxf(reserve, 0.3):
		_sprinting = true
	return _sprinting


func _watch_stuck(position: Vector2, direction: Vector2) -> void:
	if direction == Vector2.ZERO or position.distance_to(_anchor) > MazeData.TILE * 0.4:
		_anchor = position
		_still_time = 0.0
		return
	_still_time += MatchSim.TICK
	if _still_time >= STUCK_SECONDS:
		stuck_events += 1
		_still_time = 0.0
		_path.clear()
		_noise_seed = _rng.randi()


static func _toward(from: Vector2, to: Vector2) -> Vector2:
	return (to - from).normalized()


static func _gap(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)
