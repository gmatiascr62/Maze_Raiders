class_name CharacterDatabase
extends RefCounted
## Los 21 personajes del campeonato, todos disponibles desde el comienzo.

const IDS: Array[StringName] = [
	&"max", &"flash", &"zorro", &"cerebro", &"sombra", &"toro", &"turbo",
	&"ninja", &"rocky", &"loco", &"fantasma", &"rayo", &"tanque", &"joker",
	&"pixel", &"cobra", &"puas", &"dante", &"rex", &"titan", &"scout",
]


static func get_character(id: StringName) -> CharacterStats:
	return load("res://data/characters/%s.tres" % id) as CharacterStats


static func get_all() -> Array[CharacterStats]:
	var result: Array[CharacterStats] = []
	for id in IDS:
		result.append(get_character(id))
	return result
