class_name MazeGenerator
extends RefCounted
## Genera laberintos reproducibles por semilla: árbol en profundidad, apertura
## parcial de callejones (circuitos y atajos) y elección de tres entradas justas.

const MAX_ATTEMPTS := 40
const BRAID_CHANCE := 0.6
const EXTRA_OPENINGS := 0.05
const SECTOR_HALF_ANGLE := deg_to_rad(40.0)


static func generate(seed_value: int, size: Vector2i) -> MazeData:
	for attempt in MAX_ATTEMPTS:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed_value, attempt])
		var maze := MazeData.new(size.x, size.y)
		_carve(maze, rng)
		_braid(maze, rng)
		if _finish(maze, seed_value, attempt + 1, rng):
			return maze
	return generate_fallback(seed_value, size)


## Recuperación segura: cuadrícula totalmente abierta, siempre válida.
static func generate_fallback(seed_value: int, size: Vector2i) -> MazeData:
	var maze := MazeData.new(size.x, size.y)
	for y in size.y:
		for x in size.x:
			maze.open_wall(Vector2i(x, y), 1)
			maze.open_wall(Vector2i(x, y), 2)
	var rng := RandomNumberGenerator.new()
	# Alguna rotación de sectores siempre sirve; se prueban en orden determinista.
	for attempt in 360:
		rng.seed = hash([seed_value, attempt, "fallback"])
		if _finish(maze, seed_value, MAX_ATTEMPTS + attempt + 1, rng):
			break
	maze.used_fallback = true
	return maze


static func _finish(maze: MazeData, seed_value: int, attempts: int, rng: RandomNumberGenerator) -> bool:
	maze.seed_value = seed_value
	maze.attempts = attempts
	maze.entries = _pick_entries(maze, rng)
	return MazeValidator.validate(maze).is_empty()


static func _carve(maze: MazeData, rng: RandomNumberGenerator) -> void:
	var visited: Dictionary = {maze.center: true}
	var stack: Array[Vector2i] = [maze.center]
	while not stack.is_empty():
		var cell: Vector2i = stack.back()
		var options: Array[int] = []
		for dir in 4:
			var next := cell + MazeData.DIRS[dir]
			if maze.in_bounds(next) and not visited.has(next):
				options.append(dir)
		if options.is_empty():
			stack.pop_back()
			continue
		var chosen := options[rng.randi_range(0, options.size() - 1)]
		maze.open_wall(cell, chosen)
		visited[cell + MazeData.DIRS[chosen]] = true
		stack.append(cell + MazeData.DIRS[chosen])


static func _braid(maze: MazeData, rng: RandomNumberGenerator) -> void:
	for dir in 4:
		maze.open_wall(maze.center, dir)
	for y in maze.rows:
		for x in maze.cols:
			var cell := Vector2i(x, y)
			if (maze.degree(cell) == 1 and rng.randf() < BRAID_CHANCE) or rng.randf() < EXTRA_OPENINGS:
				var options: Array[int] = []
				for dir in 4:
					if maze.in_bounds(cell + MazeData.DIRS[dir]) and not maze.is_open(cell, dir):
						options.append(dir)
				if not options.is_empty():
					maze.open_wall(cell, options[rng.randi_range(0, options.size() - 1)])


## Busca una entrada por sector de 120° minimizando la diferencia de distancias.
static func _pick_entries(maze: MazeData, rng: RandomNumberGenerator) -> Array[Vector2i]:
	var dist := maze.distances_from(maze.center)
	var offset := rng.randf() * TAU
	var sectors: Array = [[], [], []]
	for y in maze.rows:
		for x in maze.cols:
			var cell := Vector2i(x, y)
			if not maze.is_border(cell) or maze.degree(cell) < 2:
				continue
			if dist[maze.index_of(cell)] < MazeValidator.min_entry_distance(maze):
				continue
			# Se normaliza por la proporción para repartir bien los bordes largos.
			var rel := Vector2(cell - maze.center) / Vector2(maze.cols, maze.rows)
			for i in 3:
				if absf(angle_difference(rel.angle(), offset + i * TAU / 3.0)) <= SECTOR_HALF_ANGLE:
					sectors[i].append(cell)
	var best: Array[Vector2i] = []
	var best_score := INF
	for a: Vector2i in sectors[0]:
		var da := dist[maze.index_of(a)]
		for b: Vector2i in sectors[1]:
			var db := dist[maze.index_of(b)]
			for c: Vector2i in sectors[2]:
				var dc := dist[maze.index_of(c)]
				var spread := maxi(da, maxi(db, dc)) - mini(da, mini(db, dc))
				var score := spread * 10.0 - (da + db + dc) / 3.0
				if score < best_score:
					best_score = score
					best = [a, b, c]
	# Orden aleatorio: ningún participante queda asociado a un sector fijo.
	for i in range(best.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap := best[i]
		best[i] = best[j]
		best[j] = swap
	return best
