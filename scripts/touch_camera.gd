extends Node3D

@export var target_path: NodePath
@export var distance: float = 6.0
@export var min_distance: float = 1.5
@export var max_distance: float = 25.0
@export var orbit_speed: float = 0.008
@export var zoom_speed: float = 0.02

var yaw: float = 0.78
var pitch: float = 0.65
var follow_robot: bool = true
var touches: Dictionary = {}
var last_pinch_dist: float = 0.0

@onready var camera: Camera3D = $Camera3D

func _ready() -> void:
	_update_camera_transform()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			touches[event.index] = event.position
		else:
			touches.erase(event.index)
			last_pinch_dist = 0.0

	elif event is InputEventScreenDrag:
		touches[event.index] = event.position
		if touches.size() == 1:
			yaw -= event.relative.x * orbit_speed
			pitch = clamp(pitch + event.relative.y * orbit_speed, 0.15, 1.45)
		elif touches.size() == 2:
			var keys := touches.keys()
			var p1: Vector2 = touches[keys[0]]
			var p2: Vector2 = touches[keys[1]]
			var current_dist := p1.distance_to(p2)
			if last_pinch_dist > 0.0:
				var delta_dist := last_pinch_dist - current_dist
				distance = clamp(distance + delta_dist * zoom_speed, min_distance, max_distance)
			last_pinch_dist = current_dist

func _process(_delta: float) -> void:
	_update_camera_transform()

func _update_camera_transform() -> void:
	var focus := Vector3.ZERO
	if follow_robot and has_node(target_path):
		var target_node := get_node(target_path) as Node3D
		if target_node:
			focus = target_node.global_position

	var offset := Vector3(
		distance * cos(pitch) * sin(yaw),
		distance * sin(pitch),
		distance * cos(pitch) * cos(yaw)
	)
	camera.global_position = focus + offset
	camera.look_at(focus, Vector3.UP)
