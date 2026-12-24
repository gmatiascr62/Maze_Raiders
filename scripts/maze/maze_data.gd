class_name MazeData
extends RefCounted
## Laberinto lógico: un grafo de celdas sobre una cuadrícula, sin nada gráfico.
## Cada celda guarda una máscara con sus cuatro lados abiertos. Para colisiones y
## dibujo se expande a baldosas: la celda (x, y) es la baldosa (2x+1, 2y+1).

const TILE := 96.0
const DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

var cols: int
var rows: int
var seed_value: int
var attempts: int = 1
var used_fallback: bool = false
var center: Vector2i
var entries: Array[Vector2i] = []
var masks: PackedInt32Array


func _init(p_cols: int, p_rows: int) -> void:
	cols = p_cols
	rows = p_rows
	center = Vector2i(cols / 2, rows / 2)
	masks.resize(cols * rows)


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < cols and cell.y < rows


func index_of(cell: Vector2i) -> int:
	return cell.y * cols + cell.x


func mask_at(cell: Vector2i) -> int:
	return masks[index_of(cell)]


func is_open(cell: Vector2i, dir: int) -> bool:
	return (masks[index_of(cell)] & (1 << dir)) != 0


func open_wall(cell: Vector2i, dir: int) -> void:
	var other := cell + DIRS[dir]
	if in_bounds(other):
		masks[index_of(cell)] |= 1 << dir
		masks[index_of(other)] |= 1 << ((dir + 2) % 4)


func degree(cell: Vector2i) -> int:
	var count := 0
	for dir in 4:
		if is_open(cell, dir):
			count += 1
	return count


func is_border(cell: Vector2i) -> bool:
	return cell.x == 0 or cell.y == 0 or cell.x == cols - 1 or cell.y == rows - 1


## Distancia en celdas desde `from` a todas las demás; -1 si no hay acceso.
func distances_from(from: Vector2i) -> PackedInt32Array:
	var dist := PackedInt32Array()
	dist.resize(cols * rows)
	dist.fill(-1)
	dist[index_of(from)] = 0
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		for dir in 4:
			if is_open(cell, dir):
				var next := cell + DIRS[dir]
				if dist[index_of(next)] < 0:
					dist[index_of(next)] = dist[index_of(cell)] + 1
					queue.append(next)
	return dist


func tile_size() -> Vector2i:
	return Vector2i(cols * 2 + 1, rows * 2 + 1)


func pixel_size() -> Vector2:
	return Vector2(tile_size()) * TILE


func is_wall_tile(tile: Vector2i) -> bool:
	if tile.x <= 0 or tile.y <= 0 or tile.x >= cols * 2 or tile.y >= rows * 2:
		return true
	# La sala central ocupa 3x3 baldosas.
	var from_center := (tile - (center * 2 + Vector2i.ONE)).abs()
	if from_center.x <= 1 and from_center.y <= 1:
		return false
	var odd_x := tile.x % 2 == 1
	var odd_y := tile.y % 2 == 1
	if odd_x and odd_y:
		return false
	if odd_x:
		return not is_open(Vector2i(tile.x / 2, tile.y / 2 - 1), 2)
	if odd_y:
		return not is_open(Vector2i(tile.x / 2 - 1, tile.y / 2), 1)
	return true


static func cell_to_world(cell: Vector2i) -> Vector2:
	return (Vector2(cell) * 2.0 + Vector2(1.5, 1.5)) * TILE


static func world_to_cell(pos: Vector2) -> Vector2i:
	return Vector2i(((pos / TILE - Vector2(1.5, 1.5)) / 2.0).round())
