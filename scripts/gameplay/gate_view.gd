class_name GateView
extends Node2D
## Entrada de un participante: base de la ambientación con el color de su dueño.

var color: Color = Color.WHITE
var style: EnvironmentStyle
var highlighted: bool = false:
	set(value):
		highlighted = value
		set_process(value)
		queue_redraw()
var _time: float = 0.0


func _ready() -> void:
	set_process(highlighted)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var r := MazeData.TILE * 0.42
	draw_texture_rect_region(style.atlas, Rect2(Vector2.ONE * -r * 1.2, Vector2.ONE * r * 2.4), style.base_region())
	draw_circle(Vector2.ZERO, r - 5.0, PlayerColors.INK, true, -1.0, true)
	draw_circle(Vector2.ZERO, r - 8.0, color, true, -1.0, true)
	draw_circle(Vector2.ZERO, r - 12.0, color.lightened(0.45), true, -1.0, true)
	draw_circle(Vector2.ZERO, r - 16.0, color, true, -1.0, true)
	var star := PackedVector2Array()
	for i in 10:
		star.append(Vector2.from_angle(-PI / 2 + i * PI / 5) * (19.0 if i % 2 == 0 else 8.5))
	draw_colored_polygon(star, Color.WHITE)
	if highlighted:
		var wave := fmod(_time, 1.0)
		draw_arc(Vector2.ZERO, r + 6.0 + wave * 26.0, 0, TAU, 40, Color(color, 1.0 - wave), 6.0, true)
