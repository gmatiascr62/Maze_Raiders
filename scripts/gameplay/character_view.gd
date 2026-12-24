class_name CharacterView
extends Node2D
## Personaje provisional dibujado por código: gira la cara hacia donde mira y
## anima pies, escudo y estrellas. Lee un Participant, nunca lo modifica.

const OUTLINE := 3.5

var participant: Participant
var color: Color
var is_human: bool = false
var victorious: bool = false
var _phase: float = 0.0
var _time: float = 0.0
var _look: Vector2 = Vector2.DOWN


func setup(p: Participant, p_color: Color, human: bool) -> void:
	participant = p
	color = p_color
	is_human = human
	position = p.position


func _process(delta: float) -> void:
	_time += delta
	_phase += participant.velocity.length() * delta * 0.045
	_look = _look.lerp(participant.facing, 1.0 - exp(-14.0 * delta))
	queue_redraw()


func _draw() -> void:
	var s := participant.stats
	var moving := participant.velocity.length() > 20.0
	var bounce := absf(sin(_phase)) * -5.0 if moving else sin(_time * 2.5) * 1.2
	if victorious:
		bounce = absf(sin(_time * 7.0)) * -16.0
	# Sombra y anillo de color.
	draw_set_transform(Vector2(0, 22), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 30.0, Color(0, 0, 0, 0.25), true, -1.0, true)
	draw_arc(Vector2.ZERO, 32.0, 0, TAU, 36, color, 7.0 if is_human else 5.0, true)
	draw_set_transform(Vector2.ZERO)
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
	if participant.is_immune():
		var pulse := 40.0 + sin(_time * 8.0) * 2.0
		draw_circle(Vector2(0, -6), pulse, Color(0.45, 0.85, 1.0, 0.22), true, -1.0, true)
		draw_arc(Vector2(0, -6), pulse, 0, TAU, 40, Color(0.75, 0.95, 1.0, 0.95), 4.0, true)
	if participant.is_stunned():
		for i in 3:
			var a := _time * 5.0 + i * TAU / 3.0
			_star(Vector2(cos(a) * 26.0, -46.0 + sin(a) * 8.0), 8.0)


func _draw_head(s: CharacterStats, at: Vector2) -> void:
	var back := _look.y < -0.45
	for sign_x: float in [-1.0, 1.0]:
		if s.ears == CharacterStats.Ears.POINTED:
			var tip := at + Vector2(sign_x * 19.0 - _look.x * 3.0, -29.0)
			var ear := PackedVector2Array([at + Vector2(sign_x * 23.0, -7.0), tip, at + Vector2(sign_x * 4.0, -18.0)])
			draw_colored_polygon(ear, s.fur)
			draw_polyline(ear, PlayerColors.INK, OUTLINE, true)
			if not back:
				var inner := PackedVector2Array([ear[0].lerp(tip, 0.25), tip.lerp(at, 0.2), ear[2].lerp(tip, 0.25)])
				draw_colored_polygon(inner, s.fur_dark)
		else:
			_blob(at + Vector2(sign_x * 18.0, -17.0), 7.5, s.fur)
	_blob(at, 23.0, s.fur)
	if s.pattern == CharacterStats.Pattern.SPOTS:
		for spot: Vector2 in [Vector2(-12, -13), Vector2(0, -17), Vector2(12, -13), Vector2(-17, -3), Vector2(17, -3)]:
			draw_circle(at + spot, 2.6, s.fur_dark, true, -1.0, true)
	if back:
		return
	# La cara se desplaza hacia donde mira.
	var face := at + Vector2(_look.x * 9.0, maxf(_look.y, 0.0) * 4.0 - 1.0)
	draw_circle(face + Vector2(0, 8), 11.0, s.fur_light, true, -1.0, true)
	if s.pattern == CharacterStats.Pattern.MASK:
		for sign_x: float in [-1.0, 1.0]:
			draw_circle(face + Vector2(sign_x * 8.0, -1.0), 8.5, s.fur_dark, true, -1.0, true)
	for sign_x: float in [-1.0, 1.0]:
		var eye := face + Vector2(sign_x * 7.0, -1.0)
		if participant.is_stunned():
			draw_line(eye + Vector2(-4, -4), eye + Vector2(4, 4), Color.WHITE, 3.0, true)
			draw_line(eye + Vector2(-4, 4), eye + Vector2(4, -4), Color.WHITE, 3.0, true)
		else:
			draw_circle(eye, 5.2, Color.WHITE, true, -1.0, true)
			draw_circle(eye + _look * 1.8, 2.7, PlayerColors.INK, true, -1.0, true)
	draw_circle(face + Vector2(0, 6), 3.4, PlayerColors.INK, true, -1.0, true)


func _blob(at: Vector2, radius: float, fill: Color) -> void:
	draw_circle(at, radius + OUTLINE * 0.5, PlayerColors.INK, true, -1.0, true)
	draw_circle(at, radius - OUTLINE * 0.5, fill, true, -1.0, true)


func _star(at: Vector2, radius: float) -> void:
	var points := PackedVector2Array()
	for i in 10:
		points.append(at + Vector2.from_angle(-PI / 2 + i * PI / 5) * (radius if i % 2 == 0 else radius * 0.45))
	draw_colored_polygon(points, PlayerColors.TREASURE)
