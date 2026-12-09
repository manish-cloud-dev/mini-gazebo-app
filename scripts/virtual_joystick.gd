extends Control

signal joystick_updated(output: Vector2)

@export var max_radius: float = 75.0
@export var deadzone: float = 0.12

var touch_index: int = -1
var output_vector: Vector2 = Vector2.ZERO

func _notification(what: int) -> void:
	if what == NOTIFICATION_FOCUS_EXIT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_reset_stick()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and touch_index == -1:
			touch_index = event.index
			_update_stick(event.position)
		elif not event.pressed and event.index == touch_index:
			_reset_stick()

	elif event is InputEventScreenDrag and event.index == touch_index:
		_update_stick(event.position)

func _reset_stick() -> void:
	touch_index = -1
	output_vector = Vector2.ZERO
	joystick_updated.emit(output_vector)
	queue_redraw()

func _update_stick(local_pos: Vector2) -> void:
	var center := size * 0.5
	var delta := local_pos - center
	if delta.length() > max_radius:
		delta = delta.normalized() * max_radius

	var raw := Vector2(delta.x / max_radius, -delta.y / max_radius)
	if raw.length() < deadzone:
		output_vector = Vector2.ZERO
	else:
		output_vector = raw

	joystick_updated.emit(output_vector)
	queue_redraw()

func _draw() -> void:
	var center := size * 0.5
	draw_arc(center, max_radius, 0, TAU, 32, Color(0.22, 0.74, 0.97, 0.65), 3.0)
	draw_circle(center, max_radius, Color(0.1, 0.15, 0.22, 0.45))
	var knob_pos := center + Vector2(output_vector.x, -output_vector.y) * max_radius
	draw_circle(knob_pos, 26.0, Color(0.22, 0.74, 0.97, 0.9))
