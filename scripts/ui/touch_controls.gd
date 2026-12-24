class_name TouchControls
extends Control
## Joystick flotante, botón de correr y pausa, con multitoque real.
## En PC: WASD o flechas, Shift para correr y Esc para pausar.

signal pause_pressed

const STICK_RADIUS := 85.0
const KNOB_RADIUS := 38.0
const RUN_RADIUS := 68.0
const PAUSE_RADIUS := 32.0
const DEAD_ZONE := 0.15

var stamina_exhausted: bool = false
## En modo espectador solo queda el botón de pausa.
var spectator: bool = false

var _stick_finger: int = -1
var _run_finger: int = -1
var _stick_center: Vector2
var _stick_vector: Vector2 = Vector2.ZERO


func command() -> MoveCommand:
	var keys := Vector2(
			_key(KEY_D, KEY_RIGHT) - _key(KEY_A, KEY_LEFT),
			_key(KEY_S, KEY_DOWN) - _key(KEY_W, KEY_UP))
	var direction := keys.normalized() if keys != Vector2.ZERO else _stick_vector
	return MoveCommand.new(direction, _run_finger >= 0 or Input.is_key_pressed(KEY_SHIFT))


func release_all() -> void:
	_stick_finger = -1
	_run_finger = -1
	_stick_vector = Vector2.ZERO
	queue_redraw()


func run_center() -> Vector2:
	return size - Vector2(RUN_RADIUS + 38.0, RUN_RADIUS + 34.0)


func stick_rest() -> Vector2:
	return Vector2(STICK_RADIUS + 50.0, size.y - STICK_RADIUS - 40.0)


func pause_center() -> Vector2:
	return Vector2(PAUSE_RADIUS + 16.0, PAUSE_RADIUS + 14.0)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		_on_touch(event.index, event.position - global_position, event.pressed)
	elif event is InputEventScreenDrag and event.index == _stick_finger:
		_update_stick(event.position - global_position)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		pause_pressed.emit()


func _on_touch(finger: int, at: Vector2, pressed: bool) -> void:
	if not pressed:
		if finger == _stick_finger:
			_stick_finger = -1
			_stick_vector = Vector2.ZERO
		if finger == _run_finger:
			_run_finger = -1
	elif at.distance_to(pause_center()) <= PAUSE_RADIUS + 14.0:
		pause_pressed.emit()
	elif spectator:
		return
	elif at.distance_to(run_center()) <= RUN_RADIUS + 30.0:
		_run_finger = finger
	elif at.x < size.x * 0.5 and at.y > size.y * 0.3 and _stick_finger < 0:
		_stick_finger = finger
		# El joystick nace bajo el dedo, sin salirse de la pantalla.
		var margin := Vector2.ONE * STICK_RADIUS
		_stick_center = at.clamp(margin, size - margin)
		_update_stick(at)
	queue_redraw()


func _update_stick(at: Vector2) -> void:
	var raw := (at - _stick_center) / STICK_RADIUS
	_stick_vector = Vector2.ZERO if raw.length() < DEAD_ZONE else raw.limit_length(1.0)
	queue_redraw()


func _draw() -> void:
	if not spectator:
		_draw_stick_and_run()
	var pause := pause_center()
	draw_circle(pause, PAUSE_RADIUS, Color(0.1, 0.07, 0.2, 0.7), true, -1.0, true)
	draw_arc(pause, PAUSE_RADIUS, 0, TAU, 32, Color.WHITE, 3.0, true)
	draw_rect(Rect2(pause + Vector2(-11, -12), Vector2(8, 24)), Color.WHITE)
	draw_rect(Rect2(pause + Vector2(3, -12), Vector2(8, 24)), Color.WHITE)


func _draw_stick_and_run() -> void:
	var center := _stick_center if _stick_finger >= 0 else stick_rest()
	var alpha := 0.55 if _stick_finger >= 0 else 0.35
	draw_circle(center, STICK_RADIUS, Color(0.1, 0.07, 0.2, alpha), true, -1.0, true)
	draw_arc(center, STICK_RADIUS, 0, TAU, 48, Color(1, 1, 1, alpha + 0.2), 4.0, true)
	draw_circle(center + _stick_vector * (STICK_RADIUS - KNOB_RADIUS * 0.5), KNOB_RADIUS,
			Color(1, 1, 1, alpha + 0.3), true, -1.0, true)
	var run := run_center()
	var pressed := _run_finger >= 0
	var fill := Color("8a8a94") if stamina_exhausted else Color("ff8a1f")
	draw_circle(run, RUN_RADIUS, Color(PlayerColors.INK, 0.8), true, -1.0, true)
	draw_circle(run, RUN_RADIUS - (10.0 if pressed else 6.0), Color(fill, 0.95 if pressed else 0.75), true, -1.0, true)
	var font := get_theme_default_font()
	var text := tr("HUD_RUN")
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	draw_string(font, run + Vector2(-width * 0.5, 10), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color.WHITE)


func _key(a: Key, b: Key) -> float:
	return float(Input.is_key_pressed(a) or Input.is_key_pressed(b))
