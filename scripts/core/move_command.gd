class_name MoveCommand
extends RefCounted
## Intención de movimiento de un tick. La producen por igual el joystick y la IA.

var direction: Vector2 = Vector2.ZERO
var run: bool = false


func _init(p_direction: Vector2 = Vector2.ZERO, p_run: bool = false) -> void:
	direction = p_direction
	run = p_run
