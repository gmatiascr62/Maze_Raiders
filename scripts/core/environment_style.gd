class_name EnvironmentStyle
extends Resource
## Aspecto de una ambientación. Es solo presentación: nunca cambia las reglas.
## El atlas lo genera tools/generate_environments.py.

const TILE := 96

@export var id: StringName
@export var name_key: String
@export var atlas: Texture2D
## Los adornos también aparecen afuera del laberinto (no en el mar ni en el espacio).
@export var decor_outside: bool = true

@export_group("Partículas")
@export var particle_color: Color = Color.WHITE
@export var particle_count: int = 24
@export var particle_size: float = 6.0
## Velocidad media en px/s de pantalla.
@export var particle_velocity: Vector2 = Vector2(0, 40)


func treasure_region() -> Rect2:
	return _region(4)


func base_region() -> Rect2:
	return _region(5)


## El tesoro de la ambientación, que también la identifica en los menús.
func icon() -> Texture2D:
	var texture := AtlasTexture.new()
	texture.atlas = atlas
	texture.region = treasure_region()
	return texture


func _region(column: int) -> Rect2:
	return Rect2(column * TILE, 4 * TILE, TILE, TILE)
