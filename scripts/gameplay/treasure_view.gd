class_name TreasureView
extends Node2D
## Cristal dorado con brillo; el mismo diseño del ícono.

var _time: float = 0.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var bob := sin(_time * 4.0) * 3.0
	draw_circle(Vector2(0, bob), 30.0 + sin(_time * 3.0) * 3.0, Color(1.0, 0.9, 0.3, 0.28), true, -1.0, true)
	draw_set_transform(Vector2(0, bob), 0.15)
	var hexagon := PackedVector2Array([Vector2(-10, -21), Vector2(11, -20), Vector2(20, -2),
			Vector2(9, 20), Vector2(-12, 19), Vector2(-20, -1)])
	draw_colored_polygon(hexagon, Color("ffc21a"))
	var shine := Vector2(-3, -5)
	draw_colored_polygon(PackedVector2Array([hexagon[0], hexagon[1], shine]), Color("fff3a8"))
	draw_colored_polygon(PackedVector2Array([hexagon[5], hexagon[0], shine]), Color("ffe25c"))
	draw_colored_polygon(PackedVector2Array([hexagon[2], hexagon[3], shine]), Color("f0a010"))
	draw_colored_polygon(PackedVector2Array([hexagon[3], hexagon[4], shine]), Color("d98407"))
	var outline := hexagon.duplicate()
	outline.append(hexagon[0])
	draw_polyline(outline, PlayerColors.INK, 4.0, true)
