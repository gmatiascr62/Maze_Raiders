class_name Participant
extends RefCounted
## Estado de un competidor dentro de una partida.

var index: int
var stats: CharacterStats
var base_cell: Vector2i
var position: Vector2
var velocity: Vector2
var facing: Vector2 = Vector2.DOWN
var stamina: float
var stamina_max: float
var exhausted: bool = false
var running: bool = false
var stun_left: float = 0.0
var immunity_left: float = 0.0

var steals: int = 0
var picked_first: bool = false


func is_stunned() -> bool:
	return stun_left > 0.0


func is_immune() -> bool:
	return immunity_left > 0.0


func stamina_ratio() -> float:
	return stamina / stamina_max
