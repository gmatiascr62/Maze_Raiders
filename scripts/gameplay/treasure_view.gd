class_name TreasureView
extends Node2D
## Tesoro de la ambientación, flotando con un halo dorado.

const SIDE := 62.0

var style: EnvironmentStyle
var _time: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var at := Vector2(0, sin(_time * 4.0) * 3.0)
	draw_circle(at, 34.0 + sin(_time * 3.0) * 3.0, Color(1.0, 0.9, 0.3, 0.3), true, -1.0, true)
	draw_set_transform(at, sin(_time * 2.0) * 0.08)
	draw_texture_rect_region(style.atlas, Rect2(Vector2.ONE * SIDE * -0.5, Vector2.ONE * SIDE), style.treasure_region())
