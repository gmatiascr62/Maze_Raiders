class_name RadarView
extends Control
## Radar: solo posiciones, nunca paredes ni caminos. Null significa sin señal.

const WIDTH := 210.0
const PADDING := 12.0

var human_index: int = 0
var snapshot: RadarSnapshot:
	set(value):
		snapshot = value
		queue_redraw()


func fit_to(area: Vector2) -> void:
	custom_minimum_size = Vector2(WIDTH, WIDTH * area.y / area.x)


func _draw() -> void:
	var box := Rect2(Vector2.ZERO, size)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.05, 0.17, 0.82)
	style.border_color = Color(1, 1, 1, 0.9)
	style.set_border_width_all(3)
	style.set_corner_radius_all(14)
	draw_style_box(style, box)
	if snapshot == null:
		return
	for i in 3:
		var at := _map(snapshot.bases[i])
		var square := Rect2(at - Vector2(7, 7), Vector2(14, 14))
		draw_rect(square, Color(PlayerColors.ALL[i], 0.35))
		draw_rect(square, PlayerColors.ALL[i], false, 2.5)
	for i in 3:
		var at := _map(snapshot.positions[i])
		if i == human_index:
			draw_circle(at, 9.0, Color.WHITE, true, -1.0, true)
		draw_circle(at, 6.5, PlayerColors.ALL[i], true, -1.0, true)
	var t := _map(snapshot.treasure)
	if snapshot.carrier >= 0:
		t += Vector2(0, -11)
	var diamond := PackedVector2Array([t + Vector2(0, -8), t + Vector2(7, 0), t + Vector2(0, 8), t + Vector2(-7, 0)])
	draw_colored_polygon(diamond, PlayerColors.TREASURE)
	diamond.append(diamond[0])
	draw_polyline(diamond, PlayerColors.INK, 2.0, true)


func _map(world: Vector2) -> Vector2:
	return Vector2.ONE * PADDING + world / snapshot.area * (size - Vector2.ONE * PADDING * 2.0)
