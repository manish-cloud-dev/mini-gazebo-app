extends Control

signal joystick_updated(output: Vector2)

@export var max_radius: float = 70.0
var touch_index: int = -1
var output_vector: Vector2 = Vector2.ZERO

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and touch_index == -1:
			touch_index = event.index
			_update_stick(event.position)
		elif not event.pressed and event.index == touch_index:
			touch_index = -1
			output_vector = Vector2.ZERO
			joystick_updated.emit(output_vector)
			queue_redraw()

	elif event is InputEventScreenDrag and event.index == touch_index:
		_update_stick(event.position)

func _update_stick(local_pos: Vector2) -> void:
	var center := size * 0.5
	var delta := local_pos - center
	if delta.length() > max_radius:
		delta = delta.normalized() * max_radius
	output_vector = Vector2(delta.x / max_radius, -delta.y / max_radius)
	joystick_updated.emit(output_vector)
	queue_redraw()

func _draw() -> void:
	var center := size * 0.5
	draw_arc(center, max_radius, 0, TAU, 32, Color(0.22, 0.74, 0.97, 0.55), 3.0)
	draw_circle(center, max_radius, Color(0.1, 0.15, 0.22, 0.35))
	var knob_pos := center + Vector2(output_vector.x, -output_vector.y) * max_radius
	draw_circle(knob_pos, 26.0, Color(0.22, 0.74, 0.97, 0.85))
