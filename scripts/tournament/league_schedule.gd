class_name LeagueSchedule
extends RefCounted
## Calendario de 21 participantes en 10 jornadas de 7 tríos donde cada pareja se
## cruza exactamente una vez: un sistema triple de Kirkman de orden 21.
##
## Los participantes son puntos (x, nivel) de Z7 × 3. Sumar 0..6 a x en el día base
## da siete jornadas; las siete copias de cada trío transversal dan las otras tres.

const PLAYERS := 21
const ROUNDS := 10
const MATCHES := 7

const _BASE_DAY := [
	[Vector2i(0, 0), Vector2i(3, 0), Vector2i(4, 2)],
	[Vector2i(0, 1), Vector2i(6, 1), Vector2i(0, 2)],
	[Vector2i(1, 0), Vector2i(6, 0), Vector2i(1, 2)],
	[Vector2i(1, 1), Vector2i(4, 1), Vector2i(6, 2)],
	[Vector2i(2, 0), Vector2i(3, 1), Vector2i(5, 1)],
	[Vector2i(4, 0), Vector2i(5, 0), Vector2i(2, 1)],
	[Vector2i(2, 2), Vector2i(3, 2), Vector2i(5, 2)],
]
const _TRANSVERSALS := [
	[Vector2i(0, 0), Vector2i(0, 1), Vector2i(3, 2)],
	[Vector2i(0, 0), Vector2i(2, 1), Vector2i(6, 2)],
	[Vector2i(0, 0), Vector2i(6, 1), Vector2i(5, 2)],
]


## Jornadas -> partidas -> 3 índices de participante (0-20), mezclado por semilla.
static func build(seed_value: int) -> Array:
	var rounds: Array = []
	for shift in 7:
		var day: Array = []
		for block: Array in _BASE_DAY:
			day.append(_translate(block, shift))
		rounds.append(day)
	for block: Array in _TRANSVERSALS:
		var day: Array = []
		for shift in 7:
			day.append(_translate(block, shift))
		rounds.append(day)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, "schedule"])
	var names: Array = range(PLAYERS)
	_shuffle(names, rng)
	_shuffle(rounds, rng)
	for day: Array in rounds:
		_shuffle(day, rng)
		for trio: Array in day:
			for i in 3:
				trio[i] = names[trio[i]]
			_shuffle(trio, rng)
	return rounds


## Vacío si es válido; si no, la lista de problemas.
static func validate(rounds: Array) -> PackedStringArray:
	var errors := PackedStringArray()
	if rounds.size() != ROUNDS:
		errors.append("cantidad de jornadas incorrecta")
	var pairs: Dictionary = {}
	for day: Array in rounds:
		var present: Dictionary = {}
		if day.size() != MATCHES:
			errors.append("jornada sin 7 partidas")
		for trio: Array in day:
			for i in 3:
				present[trio[i]] = true
				var a: int = trio[i]
				var b: int = trio[(i + 1) % 3]
				var pair := Vector2i(mini(a, b), maxi(a, b))
				if a == b or pairs.has(pair):
					errors.append("cruce repetido: %s" % pair)
				pairs[pair] = true
		if present.size() != PLAYERS:
			errors.append("jornada incompleta")
	if pairs.size() != PLAYERS * (PLAYERS - 1) / 2:
		errors.append("faltan cruces")
	return errors


static func _translate(block: Array, shift: int) -> Array:
	var trio: Array = []
	for point: Vector2i in block:
		trio.append((point.x + shift) % 7 + point.y * 7)
	return trio


static func _shuffle(items: Array, rng: RandomNumberGenerator) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: Variant = items[i]
		items[i] = items[j]
		items[j] = swap
