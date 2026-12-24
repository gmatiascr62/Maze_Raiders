class_name Standing
extends RefCounted
## Fila de la clasificación.

var id: StringName
var played: int = 0
var wins: int = 0
var first_picks: int = 0
var steals: int = 0
var points: int = 0
var win_seconds: float = 0.0
## Sorteo determinista de la temporada, último criterio de desempate.
var draw: int = 0


## Orden: puntos, victorias, robos, menor tiempo en victorias y sorteo.
static func is_better(a: Standing, b: Standing) -> bool:
	if a.points != b.points:
		return a.points > b.points
	if a.wins != b.wins:
		return a.wins > b.wins
	if a.steals != b.steals:
		return a.steals > b.steals
	if not is_equal_approx(a.win_seconds, b.win_seconds):
		return a.win_seconds < b.win_seconds
	if a.draw != b.draw:
		return a.draw < b.draw
	return String(a.id) < String(b.id)
