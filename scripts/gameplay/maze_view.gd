class_name MazeView
extends TileMapLayer
## Dibuja un MazeData con las baldosas de su ambientación: esta capa lleva pisos,
## muros y exterior; una segunda capa, adornos sobre los muros y calcos en el piso.

const MARGIN := 10
## Proporción más ancha de pantalla que hay que cubrir al ver el laberinto entero.
const WIDEST_VIEW := 3.1
const WALL_DECOR_CHANCE := 0.22
const OUTSIDE_DECOR_CHANCE := 0.1
const FLOOR_DECAL_CHANCE := 0.13

var _maze: MazeData
var _style: EnvironmentStyle


func build(maze: MazeData, style: EnvironmentStyle) -> void:
	_maze = maze
	_style = style
	var tile_px := Vector2i.ONE * int(MazeData.TILE)
	var source := TileSetAtlasSource.new()
	source.texture = style.atlas
	source.texture_region_size = tile_px
	for y in 5:
		for x in (4 if y == 4 else 8):
			source.create_tile(Vector2i(x, y))
	tile_set = TileSet.new()
	tile_set.tile_size = tile_px
	tile_set.add_source(source, 0)
	var decor := TileMapLayer.new()
	decor.tile_set = tile_set
	add_child(decor)
	var size := maze.tile_size()
	# El margen evita que la cámara muestre vacío alrededor del laberinto.
	var side := maxi(MARGIN, ceili((size.y * WIDEST_VIEW - size.x) * 0.5))
	for y in range(-MARGIN, size.y + MARGIN):
		for x in range(-side, size.x + side):
			var tile := Vector2i(x, y)
			set_cell(tile, 0, _ground(tile))
			var extra := _decor(tile)
			if extra.x >= 0:
				decor.set_cell(tile, 0, extra)


func _ground(tile: Vector2i) -> Vector2i:
	if not _inside(tile):
		# La cuarta variante es la más llamativa: aparece poco.
		return Vector2i(4 + (3 if _chance(tile, "rare") < 0.03 else posmod(hash(tile), 3)), 3)
	if not _maze.is_wall_tile(tile):
		return Vector2i(posmod(hash(tile), 4) + (4 if _is_solid(tile + Vector2i.UP) else 0), 2)
	var mask := _open_sides(tile)
	return Vector2i(mask % 8, mask / 8)


## Baldosa de adorno, o (-1, -1) si no lleva. No se adornan los muros que muestran
## su cara frontal, para que se lea bien dónde termina el pasillo.
func _decor(tile: Vector2i) -> Vector2i:
	var roll := _chance(tile, "decor")
	var variant := posmod(hash([tile, "variant"]), 4)
	if not _inside(tile):
		if _style.decor_outside and roll < OUTSIDE_DECOR_CHANCE:
			return Vector2i(variant, 3)
	elif not _maze.is_wall_tile(tile):
		if roll < FLOOR_DECAL_CHANCE:
			return Vector2i(variant, 4)
	elif roll < WALL_DECOR_CHANCE and _open_sides(tile) & 4 == 0:
		return Vector2i(variant, 3)
	return Vector2i(-1, -1)


func _inside(tile: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, _maze.tile_size()).has_point(tile)


func _is_solid(tile: Vector2i) -> bool:
	return _inside(tile) and _maze.is_wall_tile(tile)


func _open_sides(tile: Vector2i) -> int:
	var mask := 0
	for dir in 4:
		if not _is_solid(tile + MazeData.DIRS[dir]):
			mask |= 1 << dir
	return mask


func _chance(tile: Vector2i, salt: String) -> float:
	return posmod(hash([tile, salt, _maze.seed_value]), 1000) / 1000.0
