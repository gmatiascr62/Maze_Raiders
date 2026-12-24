class_name MazeView
extends TileMapLayer
## Dibuja un MazeData con baldosas. El atlas tiene 16 paredes según qué lados dan
## a un pasillo y 8 pisos (los últimos 4, con sombra de la pared superior).

const ATLAS := preload("res://assets/tilesets/castle.png")
const MARGIN := 10


func build(maze: MazeData) -> void:
	var tile_px := Vector2i.ONE * int(MazeData.TILE)
	var source := TileSetAtlasSource.new()
	source.texture = ATLAS
	source.texture_region_size = tile_px
	for y in 3:
		for x in 8:
			source.create_tile(Vector2i(x, y))
	tile_set = TileSet.new()
	tile_set.tile_size = tile_px
	tile_set.add_source(source, 0)
	var size := maze.tile_size()
	# El margen evita que la cámara muestre vacío alrededor del laberinto.
	for y in range(-MARGIN, size.y + MARGIN):
		for x in range(-MARGIN, size.x + MARGIN):
			var tile := Vector2i(x, y)
			set_cell(tile, 0, _atlas_coords(maze, tile))


func _atlas_coords(maze: MazeData, tile: Vector2i) -> Vector2i:
	if not maze.is_wall_tile(tile):
		var variant := posmod(hash(tile), 4)
		return Vector2i(variant + (4 if maze.is_wall_tile(tile + Vector2i.UP) else 0), 2)
	var mask := 0
	for dir in 4:
		if not maze.is_wall_tile(tile + MazeData.DIRS[dir]):
			mask |= 1 << dir
	return Vector2i(mask % 8, mask / 8)
