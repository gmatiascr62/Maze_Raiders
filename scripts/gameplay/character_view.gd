class_name CharacterView
extends Node2D
## Dibuja y anima un participante a partir de su lámina de tres vistas, generada
## con tools/import_character.py. Lee un Participant, nunca lo modifica.

const SHEET_PATH := "res://assets/characters/%s_sheet.png"
const SPRITE_HEIGHT := 92.0
const FEET_Y := 30.0
## Altura, desde arriba, del eje sobre el que se inclina el cuerpo.
const HIPS := 0.8
## Altura del eje de las piernas y cuánto se abren, de perfil.
const LEG_AXIS := 0.77
const STRIDE_WALK := 0.4
const STRIDE_RUN := 0.58

## Un pie tocó el suelo.
signal stepped

enum View { FRONT, SIDE, BACK }

var participant: Participant
var color: Color
var is_human: bool = false
var victorious: bool = false
var _sheet: Texture2D
var _phase: float = 0.0
var _time: float = 0.0


func setup(p: Participant, p_color: Color, human: bool) -> void:
	participant = p
	color = p_color
	is_human = human
	position = p.position
	_sheet = load(SHEET_PATH % p.stats.id)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _process(delta: float) -> void:
	_time += delta
	var before := floori(_phase / PI)
	_phase += participant.velocity.length() * delta * 0.045
	if floori(_phase / PI) > before:
		stepped.emit()
	queue_redraw()


func _draw() -> void:
	var moving := participant.velocity.length() > 20.0
	var bounce := absf(sin(_phase)) * -5.0 if moving else sin(_time * 2.5) * 1.2
	if victorious:
		bounce = absf(sin(_time * 7.0)) * -16.0
	# Sombra y anillo de color.
	draw_set_transform(Vector2(0, 22), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 30.0, Color(0, 0, 0, 0.25), true, -1.0, true)
	draw_arc(Vector2.ZERO, 32.0, 0, TAU, 36, color, 7.0 if is_human else 5.0, true)
	draw_set_transform(Vector2.ZERO)
	_draw_sheet(moving, bounce)
	_draw_effects()


## La lámina trae el cuerpo en la fila superior y las botas en la inferior, para que
## los pies den pasos por separado. De perfil camina con la pierna suelta.
func _draw_sheet(moving: bool, bounce: float) -> void:
	var view := View.SIDE
	if absf(participant.facing.y) >= absf(participant.facing.x):
		view = View.FRONT if participant.facing.y > 0.0 else View.BACK
	var cell := Vector2(_sheet.get_width() / 4.0, _sheet.get_height() / 2.0)
	var size := Vector2(cell.x / cell.y, 1.0) * SPRITE_HEIGHT
	var flip := -1.0 if view == View.SIDE and participant.facing.x < 0.0 else 1.0
	var step := sin(_phase) if moving else 0.0
	var corner := Vector2(-size.x * 0.5, FEET_Y - SPRITE_HEIGHT)
	var boots := Rect2(Vector2(cell.x * view, cell.y), cell)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(flip, 1.0))
	if view == View.SIDE and moving:
		# Una misma pierna oscila en sentidos opuestos; la de atrás, más oscura.
		var stride := STRIDE_RUN if participant.running else STRIDE_WALK
		var axis := SPRITE_HEIGHT * LEG_AXIS
		for foot: float in [-1.0, 1.0]:
			var angle := -step * foot * stride
			# Se despega del piso al avanzar y al empujar con la punta.
			var lift := maxf(0.0, cos(_phase) * foot) * 3.0 + maxf(0.0, angle) * 5.0
			draw_set_transform(Vector2(0, corner.y + axis - lift), angle * flip, Vector2(flip, 1.0))
			draw_texture_rect_region(_sheet, Rect2(Vector2(corner.x, -axis), size), Rect2(Vector2(cell.x * 3.0, cell.y), cell),
					Color(0.72, 0.72, 0.78) if foot < 0.0 else Color.WHITE)
		# El cuerpo sube cuando las piernas se cruzan, no cuando se abren.
		if not victorious:
			bounce = absf(cos(_phase)) * -3.0
	else:
		var half := Vector2(0.5, 1.0)
		for foot in 2:
			var lift := maxf(0.0, step * (1.0 if foot == 0 else -1.0)) * 6.0
			draw_texture_rect_region(_sheet, Rect2(corner + Vector2(foot * size.x * 0.5, -lift), size * half),
					Rect2(boots.position + Vector2(foot * cell.x * 0.5, 0), cell * half))
	# El cuerpo se inclina al correr, se balancea al caminar y se aplasta aturdido.
	var lean := 0.0
	if moving:
		lean = (0.12 if participant.running else 0.05) if view == View.SIDE else step * 0.05
	var squash := Vector2(1.0, 1.0 + sin(_time * 2.5) * 0.012)
	if participant.is_stunned():
		squash = Vector2(1.08, 0.88)
		lean = sin(_time * 6.0) * 0.06
	var hips := SPRITE_HEIGHT * HIPS
	draw_set_transform(Vector2(0, corner.y + hips + minf(bounce, 0.0) * 0.6), lean * flip, Vector2(flip, 1.0) * squash)
	draw_texture_rect_region(_sheet, Rect2(Vector2(corner.x, -hips), size), Rect2(Vector2(cell.x * view, 0), cell))
	draw_set_transform(Vector2.ZERO)


func _draw_effects() -> void:
	if participant.is_immune():
		var pulse := 52.0 + sin(_time * 8.0) * 2.0
		draw_circle(Vector2(0, -12), pulse, Color(0.45, 0.85, 1.0, 0.22), true, -1.0, true)
		draw_arc(Vector2(0, -12), pulse, 0, TAU, 40, Color(0.75, 0.95, 1.0, 0.95), 4.0, true)
	if participant.is_stunned():
		for i in 3:
			var a := _time * 5.0 + i * TAU / 3.0
			_star(Vector2(cos(a) * 26.0, -64.0 + sin(a) * 8.0), 8.0)


func _star(at: Vector2, radius: float) -> void:
	var points := PackedVector2Array()
	for i in 10:
		points.append(at + Vector2.from_angle(-PI / 2 + i * PI / 5) * (radius if i % 2 == 0 else radius * 0.45))
	draw_colored_polygon(points, PlayerColors.TREASURE)
