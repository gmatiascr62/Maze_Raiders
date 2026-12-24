class_name BotBrain
extends RefCounted
## Bot básico de la fase 1: explora, recuerda, persigue, intercepta y vuelve.
## Solo decide a partir de un BotPercept; no tiene acceso al laberinto ni a MatchSim.

enum State { EXPLORE, SEEK_TREASURE, CHASE, INTERCEPT, RETURN_TO_BASE, STUNNED }

const ALIGN_TOLERANCE := 8.0
const ARRIVE_DISTANCE := 10.0
const CHASE_RANGE := 3
const STUCK_SECONDS := 1.5

var state: State = State.EXPLORE
var memory: MazeMemory
var stuck_events: int = 0

var _difficulty: BotDifficulty
var _stats: CharacterStats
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
	_difficulty = difficulty
	_rng.seed = seed_value
	_noise_seed = _rng.randi()
	# Desfase inicial: los bots no replanifican todos en el mismo fotograma.
	_decision_left = _rng.randf() * 0.1


func think(percept: BotPercept) -> MoveCommand:
	if percept.stunned:
		state = State.STUNNED
		_path.clear()
		_decision_left = 0.0
		_still_time = 0.0
		return MoveCommand.new()
	memory.observe(percept.seen)
	var cell := MazeData.world_to_cell(percept.position)
	while not _path.is_empty() and _path[0] == cell \
			and percept.position.distance_to(MazeData.cell_to_world(cell)) <= ARRIVE_DISTANCE:
		_path.pop_front()
	_decision_left -= MatchSim.TICK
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
		var chance := _difficulty.intercept_chance * _stats.strategy / 50.0
		_wants_intercept = _rng.randf() < chance
	var goal: Vector2i
	var unknown_cost := 1.0
	if radar.carrier == percept.index:
		state = State.RETURN_TO_BASE
		goal = MazeData.world_to_cell(radar.bases[percept.index])
		unknown_cost = 1.7
	elif radar.carrier == MatchSim.NOBODY:
		goal = MazeData.world_to_cell(radar.treasure)
		state = State.SEEK_TREASURE if memory.knows(goal) else State.EXPLORE
	else:
		goal = MazeData.world_to_cell(radar.treasure)
		state = State.CHASE
		var gate := MazeData.world_to_cell(radar.bases[radar.carrier])
		if _wants_intercept and _gap(cell, goal) > CHASE_RANGE and _gap(cell, gate) <= _gap(goal, gate):
			goal = gate
			state = State.INTERCEPT
	var heading := _path[0] if not _path.is_empty() else cell
	var noise := _difficulty.route_noise * (1.5 - _stats.orientation / 100.0)
	_path = memory.plan(cell, goal, unknown_cost, noise, _noise_seed, heading)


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
	var reserve := _difficulty.stamina_reserve
	if state == State.RETURN_TO_BASE or state == State.CHASE:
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
