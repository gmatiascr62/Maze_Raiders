class_name CharacterView
extends Node2D
## Dibuja y anima un participante. Usa su lámina de tres vistas si existe
## (tools/import_character.py) y, si no, un dibujo provisional por código.
## Lee un Participant, nunca lo modifica.

const OUTLINE := 3.5
const SHEET_PATH := "res://assets/characters/%s_sheet.png"
const SPRITE_HEIGHT := 92.0
const FEET_Y := 30.0
## Altura, desde arriba, del eje sobre el que se inclina el cuerpo.
const HIPS := 0.8

enum View { FRONT, SIDE, BACK }

var participant: Participant
var color: Color
var is_human: bool = false
var victorious: bool = false
## Solo cabeza y pañuelo, para generar retratos.
var portrait_mode: bool = false
var _sheet: Texture2D
var _phase: float = 0.0
var _time: float = 0.0
var _look: Vector2 = Vector2.DOWN


func setup(p: Participant, p_color: Color, human: bool) -> void:
	participant = p
	color = p_color
	is_human = human
	position = p.position
	var path := SHEET_PATH % p.stats.id
	if ResourceLoader.exists(path):
		_sheet = load(path)
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _process(delta: float) -> void:
	_time += delta
	_phase += participant.velocity.length() * delta * 0.045
	_look = _look.lerp(participant.facing, 1.0 - exp(-14.0 * delta))
	queue_redraw()


func _draw() -> void:
	var s := participant.stats
	if portrait_mode:
		_blob(Vector2(0, 30), 24.0, s.clothes)
		_draw_head(s, Vector2(0, 4))
		return
	var moving := participant.velocity.length() > 20.0
	var bounce := absf(sin(_phase)) * -5.0 if moving else sin(_time * 2.5) * 1.2
	if victorious:
		bounce = absf(sin(_time * 7.0)) * -16.0
	# Sombra y anillo de color.
	draw_set_transform(Vector2(0, 22), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 30.0, Color(0, 0, 0, 0.25), true, -1.0, true)
	draw_arc(Vector2.ZERO, 32.0, 0, TAU, 36, color, 7.0 if is_human else 5.0, true)
	draw_set_transform(Vector2.ZERO)
	if _sheet:
		_draw_sheet(moving, bounce)
	else:
		_draw_provisional(s, moving, bounce)
	_draw_effects()


## La lámina trae el cuerpo en la fila superior y las botas en la inferior, para que
## los pies den pasos por separado.
func _draw_sheet(moving: bool, bounce: float) -> void:
	var view := View.SIDE
	if absf(participant.facing.y) >= absf(participant.facing.x):
		view = View.FRONT if participant.facing.y > 0.0 else View.BACK
	var cell := Vector2(_sheet.get_width() / 3.0, _sheet.get_height() / 2.0)
	var size := Vector2(cell.x / cell.y, 1.0) * SPRITE_HEIGHT
	var flip := -1.0 if view == View.SIDE and participant.facing.x < 0.0 else 1.0
	var step := sin(_phase) if moving else 0.0
	var corner := Vector2(-size.x * 0.5, FEET_Y - SPRITE_HEIGHT)
	var boots := Rect2(Vector2(cell.x * view, cell.y), cell)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(flip, 1.0))
	if view == View.SIDE and moving:
		for foot: float in [-1.0, 1.0]:
			var offset := Vector2(step * foot * 10.0, -maxf(0.0, cos(_phase) * foot) * 5.0)
			draw_texture_rect_region(_sheet, Rect2(corner + offset, size), boots, Color(0.72, 0.72, 0.78) if foot < 0.0 else Color.WHITE)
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


func _draw_provisional(s: CharacterStats, moving: bool, bounce: float) -> void:
	# Pies.
	var swing := sin(_phase) * 9.0 if moving else 0.0
	var side := Vector2(-_look.y, _look.x) * 9.0
	_blob(Vector2(0, 18) + side + _look * swing, 7.5, s.fur_dark)
	_blob(Vector2(0, 18) - side - _look * swing, 7.5, s.fur_dark)
	# Cola, detrás del cuerpo salvo cuando mira hacia arriba.
	var tail := Vector2(-_look.x * 25.0, 10.0 - _look.y * 5.0 + bounce)
	if _look.y > -0.3:
		_blob(tail, 9.0, s.fur)
	# Cuerpo y pañuelo.
	_blob(Vector2(0, 8 + bounce), 17.0, s.clothes)
	_draw_head(s, Vector2(_look.x * 4.0, -16.0 + bounce))
	if _look.y <= -0.3:
		_blob(tail + Vector2(0, 6), 9.0, s.fur)


func _draw_effects() -> void:
	if participant.is_immune():
		var pulse := (52.0 if _sheet else 40.0) + sin(_time * 8.0) * 2.0
		draw_circle(Vector2(0, -12 if _sheet else -6), pulse, Color(0.45, 0.85, 1.0, 0.22), true, -1.0, true)
		draw_arc(Vector2(0, -12 if _sheet else -6), pulse, 0, TAU, 40, Color(0.75, 0.95, 1.0, 0.95), 4.0, true)
	if participant.is_stunned():
		for i in 3:
			var a := _time * 5.0 + i * TAU / 3.0
			_star(Vector2(cos(a) * 26.0, (-64.0 if _sheet else -46.0) + sin(a) * 8.0), 8.0)


func _draw_head(s: CharacterStats, at: Vector2) -> void:
	var back := _look.y < -0.45
	var ink := PlayerColors.INK
	match s.pattern:
		CharacterStats.Pattern.MANE:
			for i in 10:
				_blob(at + Vector2.from_angle(i * TAU / 10.0) * 22.0, 9.0, s.fur_dark)
		CharacterStats.Pattern.SPIKES:
			var crown := PackedVector2Array()
			for i in 26:
				crown.append(at + Vector2(0, -2) + Vector2.from_angle(PI * 0.8 + i * PI * 1.4 / 25.0) * (37.0 if i % 2 else 24.0))
			draw_colored_polygon(crown, s.fur_dark)
			draw_polyline(crown, ink, OUTLINE, true)
	for sign_x: float in [-1.0, 1.0]:
		_draw_ear(s, at, sign_x, back)
	_blob(at, 23.0, s.fur)
	if s.ears == CharacterStats.Ears.FLOPPY:
		for sign_x: float in [-1.0, 1.0]:
			_capsule(at + Vector2(sign_x * 18.0, -15.0), at + Vector2(sign_x * 26.0, 6.0), 7.5, s.fur_dark)
	if s.pattern == CharacterStats.Pattern.SPOTS:
		for spot: Vector2 in [Vector2(-12, -13), Vector2(0, -17), Vector2(12, -13), Vector2(-17, -3), Vector2(17, -3)]:
			draw_circle(at + spot, 2.6, s.fur_dark, true, -1.0, true)
	if back:
		return
	# La cara se desplaza hacia donde mira.
	var face := at + Vector2(_look.x * 9.0, maxf(_look.y, 0.0) * 4.0 - 1.0)
	var eye_size := 5.2
	match s.pattern:
		CharacterStats.Pattern.BEAK:
			eye_size = 6.8
			for sign_x: float in [-1.0, 1.0]:
				draw_circle(face + Vector2(sign_x * 8.0, -1.0), 10.0, s.fur_light, true, -1.0, true)
		CharacterStats.Pattern.SNOUT:
			_blob(face + Vector2(0, 11), 11.0, s.fur_light)
		CharacterStats.Pattern.SLIT:
			draw_circle(face + Vector2(0, 11), 9.0, s.fur_light, true, -1.0, true)
		_:
			draw_circle(face + Vector2(0, 8), 11.0, s.fur_light, true, -1.0, true)
	if s.pattern == CharacterStats.Pattern.MASK:
		for sign_x: float in [-1.0, 1.0]:
			draw_circle(face + Vector2(sign_x * 8.0, -1.0), 8.5, s.fur_dark, true, -1.0, true)
	for sign_x: float in [-1.0, 1.0]:
		var eye := face + Vector2(sign_x * 7.5, -1.0)
		if participant.is_stunned():
			draw_line(eye + Vector2(-4, -4), eye + Vector2(4, 4), Color.WHITE, 3.0, true)
			draw_line(eye + Vector2(-4, 4), eye + Vector2(4, -4), Color.WHITE, 3.0, true)
		elif s.pattern == CharacterStats.Pattern.SLIT:
			draw_circle(eye, eye_size, Color("fff27a"), true, -1.0, true)
			draw_line(eye + _look * 1.5 + Vector2(0, -4), eye + _look * 1.5 + Vector2(0, 4), ink, 2.8, true)
		else:
			draw_circle(eye, eye_size, Color.WHITE, true, -1.0, true)
			draw_circle(eye + _look * 1.8, 2.7, ink, true, -1.0, true)
		if not participant.is_stunned():
			draw_line(eye + Vector2(sign_x * 6.0, -8.5), eye + Vector2(sign_x * -4.5, -4.5), ink, 3.5, true)
	match s.pattern:
		CharacterStats.Pattern.BEAK:
			var beak := PackedVector2Array([face + Vector2(-5, 5), face + Vector2(5, 5), face + Vector2(0, 15)])
			draw_colored_polygon(beak, Color("ffb01f"))
			beak.append(beak[0])
			draw_polyline(beak, ink, 2.5, true)
		CharacterStats.Pattern.SNOUT:
			for sign_x: float in [-1.0, 1.0]:
				draw_circle(face + Vector2(sign_x * 4.5, 10.0), 2.0, ink, true, -1.0, true)
		CharacterStats.Pattern.SLIT:
			draw_arc(face + Vector2(0, 7), 7.0, PI * 0.15, PI * 0.85, 12, ink, 2.5, true)
		_:
			draw_circle(face + Vector2(0, 6), 3.4, ink, true, -1.0, true)
	if s.ears == CharacterStats.Ears.HORN:
		_triangle(face + Vector2(-5, -9), face + Vector2(0, -30), face + Vector2(5, -9), Color("f4ead2"))


func _draw_ear(s: CharacterStats, at: Vector2, side: float, back: bool) -> void:
	match s.ears:
		CharacterStats.Ears.POINTED:
			var tip := at + Vector2(side * 19.0 - _look.x * 3.0, -29.0)
			var outer := at + Vector2(side * 23.0, -7.0)
			var inner := at + Vector2(side * 4.0, -18.0)
			_triangle(outer, tip, inner, s.fur)
			if not back:
				draw_colored_polygon(PackedVector2Array([outer.lerp(tip, 0.25), tip.lerp(at, 0.2), inner.lerp(tip, 0.25)]), s.fur_dark)
		CharacterStats.Ears.TUFTS:
			_triangle(at + Vector2(side * 22.0, -8.0), at + Vector2(side * 21.0, -31.0), at + Vector2(side * 9.0, -19.0), s.fur_dark)
		CharacterStats.Ears.LONG:
			var low := at + Vector2(side * 9.0, -18.0)
			var high := at + Vector2(side * 14.0, -42.0)
			_capsule(low, high, 7.0, s.fur)
			if not back:
				draw_line(low, high, s.fur_light, 5.0, true)
		CharacterStats.Ears.BIG:
			_blob(at + Vector2(side * 22.0, -17.0), 13.0, s.fur)
			if not back:
				draw_circle(at + Vector2(side * 22.0, -17.0), 7.5, s.fur_light, true, -1.0, true)
		CharacterStats.Ears.HORNS:
			_triangle(at + Vector2(side * 21.0, -4.0), at + Vector2(side * 33.0, -27.0), at + Vector2(side * 9.0, -17.0), Color("f4ead2"))
		CharacterStats.Ears.NONE, CharacterStats.Ears.FLOPPY:
			pass
		_:
			_blob(at + Vector2(side * 18.0, -17.0), 7.5, s.fur)
			if not back:
				draw_circle(at + Vector2(side * 18.0, -17.0), 3.5, s.fur_light, true, -1.0, true)


func _capsule(a: Vector2, b: Vector2, radius: float, fill: Color) -> void:
	for pass_index in 2:
		var r := radius + OUTLINE * (0.5 if pass_index == 0 else -0.5)
		var tint := PlayerColors.INK if pass_index == 0 else fill
		draw_circle(a, r, tint, true, -1.0, true)
		draw_circle(b, r, tint, true, -1.0, true)
		draw_line(a, b, tint, r * 2.0, true)


func _triangle(a: Vector2, b: Vector2, c: Vector2, fill: Color) -> void:
	draw_colored_polygon(PackedVector2Array([a, b, c]), fill)
	draw_polyline(PackedVector2Array([a, b, c]), PlayerColors.INK, OUTLINE, true)


func _blob(at: Vector2, radius: float, fill: Color) -> void:
	draw_circle(at, radius + OUTLINE * 0.5, PlayerColors.INK, true, -1.0, true)
	draw_circle(at, radius - OUTLINE * 0.5, fill, true, -1.0, true)


func _star(at: Vector2, radius: float) -> void:
	var points := PackedVector2Array()
	for i in 10:
		points.append(at + Vector2.from_angle(-PI / 2 + i * PI / 5) * (radius if i % 2 == 0 else radius * 0.45))
	draw_colored_polygon(points, PlayerColors.TREASURE)
