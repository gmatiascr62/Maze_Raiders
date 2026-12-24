class_name CharacterDatabase
extends RefCounted
## Plantilla disponible. La fase 4 la amplía a los 21 personajes.

const IDS: Array[StringName] = [&"max", &"flash", &"zorro"]


static func get_character(id: StringName) -> CharacterStats:
	return load("res://data/characters/%s.tres" % id) as CharacterStats


static func get_all() -> Array[CharacterStats]:
	var result: Array[CharacterStats] = []
	for id in IDS:
		result.append(get_character(id))
	return result
