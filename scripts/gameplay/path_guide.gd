class_name PathGuide
extends Node2D
## Rastro de puntos del tutorial, que avanza hacia el objetivo.

const GAP := 44.0

var points := PackedVector2Array()
var _time: float = 0.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var carry := fmod(_time * 60.0, GAP)
	for i in range(1, points.size()):
		var length := points[i - 1].distance_to(points[i])
		while carry < length:
			var at := points[i - 1].move_toward(points[i], carry)
			if at.distance_to(points[0]) > 40.0:
				draw_circle(at, 9.0, Color(PlayerColors.INK, 0.7), true, -1.0, true)
				draw_circle(at, 6.5, PlayerColors.TREASURE, true, -1.0, true)
			carry += GAP
		carry -= length
