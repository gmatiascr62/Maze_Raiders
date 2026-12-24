class_name MazeSize
extends RefCounted
## Tamaños de laberinto por etapa. Ambas dimensiones son impares: hay celda central.

enum Tier { SMALL, MEDIUM, LARGE, GIANT }

const CELLS: Dictionary = {
	Tier.SMALL: Vector2i(13, 9),
	Tier.MEDIUM: Vector2i(17, 11),
	Tier.LARGE: Vector2i(23, 15),
	Tier.GIANT: Vector2i(29, 19),
}
