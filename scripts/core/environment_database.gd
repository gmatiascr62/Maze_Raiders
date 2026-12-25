class_name EnvironmentDatabase
extends RefCounted
## Las seis ambientaciones y su sorteo por temporada.

const IDS: Array[StringName] = [&"castle", &"egypt", &"jungle", &"ice", &"pirate", &"space"]


static func get_style(id: StringName) -> EnvironmentStyle:
	return load("res://data/environments/%s.tres" % id) as EnvironmentStyle


## Orden reproducible para `count` jornadas: cada tanda recorre las seis y nunca se
## repite la misma dos veces seguidas.
static func draw(seed_value: int, count: int) -> Array[StringName]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, "environments"])
	var order: Array[StringName] = []
	while order.size() < count:
		var pool := IDS.duplicate()
		while not pool.is_empty():
			var pick := rng.randi_range(0, pool.size() - 1)
			if not order.is_empty() and pool[pick] == order[-1]:
				pick = (pick + 1) % pool.size()
			order.append(pool[pick])
			pool.remove_at(pick)
	return order.slice(0, count)
