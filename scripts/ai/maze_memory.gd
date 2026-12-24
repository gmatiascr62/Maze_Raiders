class_name MazeMemory
extends RefCounted
## Mapa mental de un bot: solo contiene celdas que vio. Planifica sobre ese grafo
## y estima en línea recta lo que falta explorar.

const UNKNOWN := -1

var cols: int
var rows: int
var known_count: int = 0
var _masks: PackedInt32Array
var _last_seen: PackedFloat32Array
## Veces que volvió a pasar por la celda: lo familiar tarda más en olvidarse.
var _visits: PackedInt32Array

const REVISIT_GAP := 5.0


func _init(p_cols: int, p_rows: int) -> void:
	cols = p_cols
	rows = p_rows
	_masks.resize(cols * rows)
	_masks.fill(UNKNOWN)
	_last_seen.resize(cols * rows)
	_visits.resize(cols * rows)


func observe(seen: Dictionary, now: float = 0.0) -> void:
	for cell: Vector2i in seen:
		var i := cell.y * cols + cell.x
		if _masks[i] == UNKNOWN:
			known_count += 1
		_masks[i] = seen[cell]
		if _visits[i] == 0 or now - _last_seen[i] > REVISIT_GAP:
			_visits[i] += 1
		_last_seen[i] = now


## Olvida lo que no vio hace tiempo. Cada revisita duplica la retención, así que
## ningún bot puede perderse para siempre en la misma zona.
func forget(now: float, retention: float) -> void:
	for i in _masks.size():
		if _masks[i] != UNKNOWN and now - _last_seen[i] > retention * pow(2.0, _visits[i] - 1):
			_masks[i] = UNKNOWN
			known_count -= 1


## Distancias por caminos conocidos; -1 si no conoce una ruta.
func distances_known(start: Vector2i) -> PackedInt32Array:
	var dist := PackedInt32Array()
	dist.resize(cols * rows)
	dist.fill(-1)
	var queue := PackedInt32Array([start.y * cols + start.x])
	dist[queue[0]] = 0
	var offsets := PackedInt32Array([-cols, 1, cols, -1])
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		if _masks[i] == UNKNOWN:
			continue
		for dir in 4:
			if _masks[i] & (1 << dir) and dist[i + offsets[dir]] < 0:
				dist[i + offsets[dir]] = dist[i] + 1
				queue.append(i + offsets[dir])
	return dist


func knows(cell: Vector2i) -> bool:
	return _masks[cell.y * cols + cell.x] != UNKNOWN


func is_open(cell: Vector2i, dir: int) -> bool:
	var mask := _masks[cell.y * cols + cell.x]
	return mask != UNKNOWN and (mask & (1 << dir)) != 0


## Mejor ruta hacia `goal`: camino conocido, o la frontera más prometedora.
## `unknown_cost` > 1 desconfía de lo inexplorado; `noise` empeora la estimación.
## `avoid` son celdas por las que no se quiere pasar.
## `heading` favorece mantener el rumbo para no oscilar entre opciones parecidas.
func plan(start: Vector2i, goal: Vector2i, unknown_cost: float, noise: float,
		noise_seed: int, heading: Vector2i, avoid: Array[Vector2i] = []) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if start == goal:
		return path
	var parent := PackedInt32Array()
	parent.resize(cols * rows)
	parent.fill(-1)
	var dist := PackedInt32Array()
	dist.resize(cols * rows)
	dist.fill(-1)
	var start_i := start.y * cols + start.x
	var goal_i := goal.y * cols + goal.x
	var heading_i := heading.y * cols + heading.x
	var first := PackedInt32Array()
	first.resize(cols * rows)
	first.fill(-1)
	# Las celdas a evitar se marcan como visitadas: la búsqueda no las atraviesa.
	for cell in avoid:
		dist[cell.y * cols + cell.x] = 0
	dist[start_i] = 0
	var queue := PackedInt32Array([start_i])
	var offsets := PackedInt32Array([-cols, 1, cols, -1])
	var best := -1
	var best_cost := INF
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		var mask := _masks[i]
		if mask == UNKNOWN or i == goal_i:
			var cost := float(dist[i])
			if i != goal_i:
				var remaining := absi(i % cols - goal.x) + absi(i / cols - goal.y)
				cost += remaining * unknown_cost
				if noise > 0.0:
					cost += noise * float(hash([noise_seed, i]) % 1000) / 1000.0
			if first[i] == heading_i:
				cost -= 1.5
			if cost < best_cost:
				best_cost = cost
				best = i
			continue
		for dir in 4:
			if mask & (1 << dir):
				var next := i + offsets[dir]
				if dist[next] < 0:
					dist[next] = dist[i] + 1
					parent[next] = i
					first[next] = next if i == start_i else first[i]
					queue.append(next)
	while best >= 0 and best != start_i:
		path.push_front(Vector2i(best % cols, best / cols))
		best = parent[best]
	return path
