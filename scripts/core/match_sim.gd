class_name MatchSim
extends RefCounted
## Reglas de la partida a paso fijo, sin nodos ni gráficos. La usan igual la
## partida en pantalla y la simulación acelerada.
##
## Orden de cada tick: movimiento, separaciones, recogida, entrega y robo. La
## entrega se resuelve antes que el robo, y hay como máximo una transferencia.

signal treasure_picked(index: int)
signal treasure_stolen(thief: int, victim: int)
signal stun_ended(index: int)
signal finished(winner: int)

const TICK := 1.0 / 60.0
const NOBODY := -1

var maze: MazeData
var balance: BalanceConfig
var participants: Array[Participant] = []
var treasure_position: Vector2
var carrier: int = NOBODY
var winner: int = NOBODY
var ticks: int = 0
var transfers: int = 0

## Desempate determinista de contactos idénticos, sorteado con la semilla.
var _priority: Array[int] = [0, 1, 2]
## Parejas que deben separarse antes de que su contacto vuelva a valer.
var _needs_separation: Dictionary = {}


func _init(p_maze: MazeData, characters: Array[CharacterStats], p_balance: BalanceConfig) -> void:
	maze = p_maze
	balance = p_balance
	treasure_position = MazeData.cell_to_world(maze.center)
	for i in characters.size():
		var p := Participant.new()
		p.index = i
		p.stats = characters[i]
		p.base_cell = maze.entries[i]
		p.position = MazeData.cell_to_world(p.base_cell)
		p.stamina_max = balance.stamina_max * balance.attribute_factor(p.stats.stamina)
		p.stamina = p.stamina_max
		participants.append(p)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([maze.seed_value, "priority"])
	for i in range(2, 0, -1):
		var j := rng.randi_range(0, i)
		var swap := _priority[i]
		_priority[i] = _priority[j]
		_priority[j] = swap


func elapsed() -> float:
	return ticks * TICK


func is_finished() -> bool:
	return winner != NOBODY


func step(commands: Array[MoveCommand]) -> void:
	if is_finished():
		return
	ticks += 1
	for p in participants:
		_advance_timers(p)
		_move(p, commands[p.index])
	_update_separations()
	if carrier == NOBODY:
		_try_pickup()
		return
	var holder := participants[carrier]
	treasure_position = holder.position
	if holder.position.distance_to(MazeData.cell_to_world(holder.base_cell)) <= balance.delivery_distance:
		winner = carrier
		finished.emit(winner)
		return
	_try_steal(holder)


## Radar del participante, o null mientras está aturdido.
func radar_for(index: int) -> RadarSnapshot:
	return null if participants[index].is_stunned() else snapshot()


## Posiciones de todos. Para participantes debe usarse radar_for().
func snapshot() -> RadarSnapshot:
	var snap := RadarSnapshot.new()
	snap.area = maze.pixel_size()
	for p in participants:
		snap.positions.append(p.position)
		snap.bases.append(MazeData.cell_to_world(p.base_cell))
	snap.treasure = treasure_position
	snap.carrier = carrier
	snap.carrier_immune = carrier != NOBODY and participants[carrier].is_immune()
	return snap


## Verdadero si el contacto entre ambos podría producir un robo.
func contact_is_armed(a: int, b: int) -> bool:
	return not _needs_separation.has(_pair(a, b))


func _advance_timers(p: Participant) -> void:
	p.immunity_left = maxf(0.0, p.immunity_left - TICK)
	if p.stun_left > 0.0:
		p.stun_left = maxf(0.0, p.stun_left - TICK)
		if p.stun_left < TICK * 0.5:
			p.stun_left = 0.0
			stun_ended.emit(p.index)


func _move(p: Participant, command: MoveCommand) -> void:
	if p.is_stunned():
		p.velocity = Vector2.ZERO
		p.running = false
		_recover_stamina(p)
		return
	var direction := command.direction.limit_length(1.0)
	var moving := direction.length() > 0.05
	p.running = command.run and moving and not p.exhausted and p.stamina > 0.0
	if p.running:
		p.stamina = maxf(0.0, p.stamina - balance.stamina_drain * TICK)
		p.exhausted = p.stamina <= 0.0
	else:
		_recover_stamina(p)
	var top := balance.run_speed if p.running else balance.walk_speed
	top *= balance.attribute_factor(p.stats.speed)
	if p.index == carrier:
		top *= balance.carrier_factor(transfers)
	var accel := balance.acceleration * balance.attribute_factor(p.stats.acceleration)
	p.velocity = p.velocity.move_toward(direction * top if moving else Vector2.ZERO, accel * TICK)
	if moving:
		p.facing = direction.normalized()
	var before := p.position
	p.position = _resolve_walls(p.position + p.velocity * TICK)
	# La velocidad real descuenta lo que frenó la pared.
	p.velocity = (p.position - before) / TICK


func _recover_stamina(p: Participant) -> void:
	p.stamina = minf(p.stamina_max, p.stamina + balance.stamina_regen * TICK)
	if p.stamina >= p.stamina_max * balance.stamina_recover_threshold:
		p.exhausted = false


## Círculo contra baldosas: empuja hacia afuera y permite deslizarse en esquinas.
func _resolve_walls(pos: Vector2) -> Vector2:
	var radius := balance.body_radius
	for iteration in 2:
		var tile := Vector2i((pos / MazeData.TILE).floor())
		for y in range(tile.y - 1, tile.y + 2):
			for x in range(tile.x - 1, tile.x + 2):
				if not maze.is_wall_tile(Vector2i(x, y)):
					continue
				var corner := Vector2(x, y) * MazeData.TILE
				var nearest := pos.clamp(corner, corner + Vector2.ONE * MazeData.TILE)
				var away := pos - nearest
				var distance := away.length()
				if distance > 0.0 and distance < radius:
					pos = nearest + away / distance * radius
	return pos


func _update_separations() -> void:
	for key: Vector2i in _needs_separation.keys():
		var gap := participants[key.x].position.distance_to(participants[key.y].position)
		if gap > balance.separation_distance:
			_needs_separation.erase(key)


func _try_pickup() -> void:
	var taker := _closest_to(treasure_position, balance.pickup_distance, NOBODY)
	if taker == NOBODY:
		return
	carrier = taker
	participants[taker].picked_first = true
	treasure_position = participants[taker].position
	treasure_picked.emit(taker)


func _try_steal(holder: Participant) -> void:
	if holder.is_immune():
		return
	var thief := _closest_to(holder.position, balance.contact_distance, holder.index)
	if thief == NOBODY:
		return
	var winner_of_contact := participants[thief]
	carrier = thief
	transfers += 1
	winner_of_contact.steals += 1
	winner_of_contact.immunity_left = balance.immunity_seconds
	holder.stun_left = balance.stun_seconds
	holder.velocity = Vector2.ZERO
	treasure_position = winner_of_contact.position
	for p in participants:
		if p.index != thief and p.position.distance_to(winner_of_contact.position) <= balance.separation_distance:
			_needs_separation[_pair(p.index, thief)] = true
	treasure_stolen.emit(thief, holder.index)


## El participante habilitado más cercano al punto; el empate lo define la semilla.
func _closest_to(point: Vector2, reach: float, holder: int) -> int:
	var best := NOBODY
	var best_distance := INF
	for i in _priority:
		var p := participants[i]
		if i == holder or p.is_stunned():
			continue
		if holder != NOBODY and not contact_is_armed(i, holder):
			continue
		var distance := p.position.distance_to(point)
		if distance <= reach and distance < best_distance:
			best = i
			best_distance = distance
	return best


static func _pair(a: int, b: int) -> Vector2i:
	return Vector2i(mini(a, b), maxi(a, b))
