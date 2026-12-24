class_name BotDifficulty
extends RefCounted
## La dificultad cambia reacción y calidad de decisión, nunca la información
## disponible ni las capacidades físicas.

enum Level { EASY, NORMAL, HARD }

var reaction_seconds: float
var route_noise: float
var intercept_chance: float
## Fracción de resistencia que el bot reserva cuando no hay urgencia.
var stamina_reserve: float


static func create(level: Level) -> BotDifficulty:
	var d := BotDifficulty.new()
	match level:
		Level.EASY:
			d._set_values(0.7, 14.0, 0.1, 0.8)
		Level.NORMAL:
			d._set_values(0.35, 6.0, 0.45, 0.5)
		Level.HARD:
			d._set_values(0.15, 0.0, 0.8, 0.35)
	return d


func _set_values(reaction: float, noise: float, intercept: float, reserve: float) -> void:
	reaction_seconds = reaction
	route_noise = noise
	intercept_chance = intercept
	stamina_reserve = reserve
