class_name MazeValidator
extends RefCounted
## Comprueba que un laberinto sea jugable y justo. Devuelve los errores encontrados.

## Diferencia admitida entre las distancias entrada-centro, relativa a la menor.
const DISTANCE_TOLERANCE := 0.10
const MIN_DISJOINT_ROUTES := 2


static func validate(maze: MazeData) -> PackedStringArray:
	var errors := PackedStringArray()
	if maze.entries.size() != 3:
		errors.append("se esperaban 3 entradas")
		return errors
	var dist := maze.distances_from(maze.center)
	if dist.has(-1):
		errors.append("hay celdas inaccesibles")
		return errors
	var lengths: Array[int] = []
	for entry in maze.entries:
		if not maze.is_border(entry):
			errors.append("entrada fuera del borde")
		lengths.append(dist[maze.index_of(entry)])
		if disjoint_routes(maze, entry, maze.center, MIN_DISJOINT_ROUTES) < MIN_DISJOINT_ROUTES:
			errors.append("entrada sin rutas alternativas")
	var shortest: int = lengths.min()
	var longest: int = lengths.max()
	if longest - shortest > allowed_difference(shortest):
		errors.append("distancias desiguales al centro")
	if shortest < min_entry_distance(maze):
		errors.append("entrada demasiado cerca del centro")
	for i in 3:
		var a := maze.entries[i]
		var b := maze.entries[(i + 1) % 3]
		if absi(a.x - b.x) + absi(a.y - b.y) < maze.rows / 2:
			errors.append("entradas demasiado juntas")
	return errors


static func allowed_difference(shortest: int) -> int:
	return maxi(1, int(shortest * DISTANCE_TOLERANCE))


static func min_entry_distance(maze: MazeData) -> int:
	return maze.rows / 2 + 1


## Cantidad de rutas que no comparten ningún pasillo (flujo máximo), hasta `limit`.
static func disjoint_routes(maze: MazeData, from: Vector2i, to: Vector2i, limit: int) -> int:
	var used: Dictionary = {}
	var found := 0
	while found < limit:
		var previous: Dictionary = {from: -1}
		var queue: Array[Vector2i] = [from]
		var head := 0
		while head < queue.size() and not previous.has(to):
			var cell := queue[head]
			head += 1
			for dir in 4:
				var next := cell + MazeData.DIRS[dir]
				if maze.is_open(cell, dir) and not previous.has(next) \
						and not used.has(Vector3i(cell.x, cell.y, dir)):
					previous[next] = dir
					queue.append(next)
		if not previous.has(to):
			break
		var step := to
		while step != from:
			var dir: int = previous[step]
			var back := step - MazeData.DIRS[dir]
			var reverse := Vector3i(step.x, step.y, (dir + 2) % 4)
			# Recorrer un pasillo al revés cancela el uso anterior.
			if used.has(reverse):
				used.erase(reverse)
			else:
				used[Vector3i(back.x, back.y, dir)] = true
			step = back
		found += 1
	return found
