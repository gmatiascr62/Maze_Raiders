class_name MazeMemory
extends RefCounted
## Mapa mental de un bot: solo contiene celdas que vio. Planifica sobre ese grafo
## y estima en línea recta lo que falta explorar.

const UNKNOWN := -1

var cols: int
var rows: int
var known_count: int = 0
var _masks: PackedInt32Array


func _init(p_cols: int, p_rows: int) -> void:
	cols = p_cols
	rows = p_rows
	_masks.resize(cols * rows)
	_masks.fill(UNKNOWN)


func observe(seen: Dictionary) -> void:
	for cell: Vector2i in seen:
		var i := cell.y * cols + cell.x
		if _masks[i] == UNKNOWN:
			known_count += 1
		_masks[i] = seen[cell]


func knows(cell: Vector2i) -> bool:
	return _masks[cell.y * cols + cell.x] != UNKNOWN


func is_open(cell: Vector2i, dir: int) -> bool:
	var mask := _masks[cell.y * cols + cell.x]
	return mask != UNKNOWN and (mask & (1 << dir)) != 0


## Mejor ruta hacia `goal`: camino conocido, o la frontera más prometedora.
## `unknown_cost` > 1 desconfía de lo inexplorado; `noise` empeora la estimación.
## `heading` favorece mantener el rumbo para no oscilar entre opciones parecidas.
func plan(start: Vector2i, goal: Vector2i, unknown_cost: float, noise: float,
		noise_seed: int, heading: Vector2i) -> Array[Vector2i]:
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
