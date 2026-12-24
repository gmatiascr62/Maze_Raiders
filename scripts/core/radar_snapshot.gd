class_name RadarSnapshot
extends RefCounted
## Lo único que sabe el radar: posiciones. No incluye paredes ni caminos.
## Es la misma fuente para el HUD del jugador y para los bots.

var area: Vector2
var positions: PackedVector2Array
var bases: PackedVector2Array
var treasure: Vector2
var carrier: int = -1
var carrier_immune: bool = false
