class_name TutorialSession
extends MatchSession
## Partida guiada. Usa las reglas reales, pero los rivales siguen un guion: uno roba
## el tesoro para enseñar el aturdimiento y se deja alcanzar; el otro no se mueve.

signal step_changed(step: Step)

enum Step { MOVE, RUN, SEEK, RETURN, STUNNED, RECOVER, DELIVER, DONE }

const SEED := 12
const HUMAN := 0
const THIEF := 1
const WALK_GOAL := 260.0
const RUN_GOAL := 0.8
## Celdas que el ladrón se aleja del lugar del robo antes de esperar.
const ESCAPE_CELLS := 2
## Celdas a las que espera del tesoro.
const LURK_CELLS := 2

var current: Step = Step.MOVE
var _walked: float = 0.0
var _ran: float = 0.0
var _hideout: Vector2i
## Distancias ya calculadas hacia cada celda de destino.
var _distances: Dictionary[Vector2i, PackedInt32Array] = {}


static func create(character: StringName) -> TutorialSession:
	var tutorial_settings := MatchSettings.new()
	tutorial_settings.seed_value = SEED
	tutorial_settings.human_index = HUMAN
	tutorial_settings.characters.append(CharacterDatabase.get_character(character))
	for rival: StringName in [&"flash", &"zorro", &"max"]:
		if rival != character and tutorial_settings.characters.size() < 3:
			tutorial_settings.characters.append(CharacterDatabase.get_character(rival))
	return TutorialSession.new(tutorial_settings)


func step(human_command: MoveCommand = null) -> void:
	var command := human_command if human_command else MoveCommand.new()
	sim.step([command, _thief_command(), MoveCommand.new()] as Array[MoveCommand])
	_advance()


func thief_name() -> String:
	return sim.participants[THIEF].stats.display_name


## Camino sugerido desde el jugador hasta su próximo objetivo.
func guide() -> PackedVector2Array:
	var me := sim.participants[HUMAN]
	var points := PackedVector2Array()
	if me.is_stunned() or current == Step.DONE:
		return points
	points.append(me.position)
	for cell in path(MazeData.world_to_cell(me.position), _goal()).slice(1):
		points.append(MazeData.cell_to_world(cell))
	return points


## Celdas desde `from` hasta `to`, con ambas incluidas.
func path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	if not _distances.has(to):
		_distances[to] = maze.distances_from(to)
	var distances := _distances[to]
	var cells: Array[Vector2i] = [from]
	while cells[-1] != to:
		for dir in 4:
			var next := cells[-1] + MazeData.DIRS[dir]
			if maze.is_open(cells[-1], dir) and distances[maze.index_of(next)] < distances[maze.index_of(cells[-1])]:
				cells.append(next)
				break
	return cells


## Orden para avanzar hacia una celda sin rozar las esquinas.
func steer(p: Participant, to: Vector2i, run: bool) -> MoveCommand:
	var cell := MazeData.world_to_cell(p.position)
	var offset := MazeData.cell_to_world(cell) - p.position
	var cells := path(cell, to)
	if cells.size() == 1:
		return MoveCommand.new(offset.limit_length(20.0) / 20.0)
	var ahead := Vector2(cells[1] - cell)
	var sideways := offset - ahead * offset.dot(ahead)
	if sideways.length() > 12.0:
		return MoveCommand.new(offset.normalized(), run)
	return MoveCommand.new((ahead * 40.0 + sideways).normalized(), run)


func _goal() -> Vector2i:
	match current:
		Step.RETURN, Step.DELIVER:
			return sim.participants[HUMAN].base_cell
		Step.RECOVER:
			return MazeData.world_to_cell(sim.participants[THIEF].position)
	return maze.center


func _thief_command() -> MoveCommand:
	var thief := sim.participants[THIEF]
	thief.stamina = thief.stamina_max
	match current:
		Step.MOVE, Step.RUN, Step.SEEK:
			var way := path(thief.base_cell, maze.center)
			return steer(thief, way[maxi(0, way.size() - 1 - LURK_CELLS)], false)
		Step.RETURN:
			var target := sim.participants[HUMAN]
			if thief.position.distance_to(target.position) < MazeData.TILE:
				return MoveCommand.new(thief.position.direction_to(target.position), true)
			return steer(thief, MazeData.world_to_cell(target.position), true)
		Step.STUNNED, Step.RECOVER:
			return steer(thief, _hideout, false)
	return MoveCommand.new()


func _advance() -> void:
	var me := sim.participants[HUMAN]
	_walked += me.velocity.length() * MatchSim.TICK
	if me.running:
		_ran += MatchSim.TICK
	var next := current
	if sim.is_finished():
		next = Step.DONE
	elif sim.carrier == HUMAN:
		next = Step.RETURN if sim.transfers == 0 else Step.DELIVER
	elif sim.carrier == THIEF:
		next = Step.STUNNED if me.is_stunned() else Step.RECOVER
	elif current == Step.MOVE and _walked >= WALK_GOAL:
		next = Step.RUN
	elif current == Step.RUN and _ran >= RUN_GOAL:
		next = Step.SEEK
	if next == current:
		return
	if next == Step.STUNNED:
		var way := path(MazeData.world_to_cell(me.position), maze.center)
		# Escapa hacia el centro o, si el robo fue ahí mismo, hacia su propia base.
		if way.size() <= ESCAPE_CELLS:
			way = path(MazeData.world_to_cell(me.position), sim.participants[THIEF].base_cell)
		_hideout = way[mini(ESCAPE_CELLS, way.size() - 1)]
	current = next
	step_changed.emit(current)
