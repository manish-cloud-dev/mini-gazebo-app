extends Node3D

@onready var world_container: Node3D = $WorldContainer
@onready var robot_anchor: Node3D = $RobotAnchor
@onready var telemetry_label: Label = $HUD/TopBar/TelemetryLabel
@onready var status_label: Label = $HUD/TopBar/StatusLabel
@onready var script_panel: PanelContainer = $HUD/ScriptPanel
@onready var script_editor: TextEdit = $HUD/ScriptPanel/VBox/ScriptEdit
@onready var joystick: Control = $HUD/VirtualJoystick
@onready var camera_rig: Node3D = $CameraRig

var ros_bus: Node = null
var active_robot: Node3D = null
var using_asset_robot: bool = false
var cmd_linear: float = 0.0
var cmd_angular: float = 0.0
var autonomy_enabled: bool = false
var autonomy_expr := Expression.new()

func _ready() -> void:
	status_label.text = "Booting Mini Gazebo..."
	if joystick and joystick.has_signal("joystick_updated"):
		joystick.joystick_updated.connect(_on_joystick_updated)
	_init_modules()
	_spawn_default_environment()
	_spawn_default_robot()

func _init_modules() -> void:
	if ResourceLoader.exists("res://modules/core/ros_bus.gd"):
		var bus_script = load("res://modules/core/ros_bus.gd")
		if bus_script:
			ros_bus = bus_script.new()
			ros_bus.name = "RosBus"
			add_child(ros_bus)
			status_label.text = "Core: Loaded"
			return
	status_label.text = "Core: Standalone Fallback"

func _spawn_default_environment() -> void:
	if ResourceLoader.exists("res://modules/assets/worlds/grid_world.tscn"):
		var world_scene = load("res://modules/assets/worlds/grid_world.tscn")
		if world_scene:
			var inst = world_scene.instantiate()
			if inst:
				world_container.add_child(inst)
				return

	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(40, 0.2, 40)
	col.shape = box_shape
	body.add_child(col)

	var mesh := MeshInstance3D.new()
	var plane := BoxMesh.new()
	plane.size = Vector3(40, 0.2, 40)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.2, 0.24)
	plane.material = mat
	mesh.mesh = plane
	body.add_child(mesh)
	world_container.add_child(body)

func _spawn_default_robot() -> void:
	if ResourceLoader.exists("res://modules/assets/robots/diff_bot.tscn"):
		var bot_scene = load("res://modules/assets/robots/diff_bot.tscn")
		if bot_scene:
			var inst = bot_scene.instantiate()
			if inst:
				active_robot = inst
				robot_anchor.add_child(active_robot)
				using_asset_robot = (active_robot.get_script() != null)
				status_label.text = "Core + Assets Active (60 FPS)"
				camera_rig.target_path = active_robot.get_path()
				return

	var bot := CharacterBody3D.new()
	bot.name = "FallbackRover"
	bot.position = Vector3(0, 0.35, 0)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.5, 0.25, 0.7)
	col.shape = shape
	bot.add_child(col)

	var chassis := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.5, 0.25, 0.7)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.45, 0.1)
	box.material = mat
	chassis.mesh = box
	bot.add_child(chassis)

	robot_anchor.add_child(bot)
	active_robot = bot
	using_asset_robot = false
	status_label.text = "Fallback Rover Active"
	camera_rig.target_path = active_robot.get_path()

func _on_joystick_updated(vec: Vector2) -> void:
	if autonomy_enabled:
		return
	cmd_linear = vec.y * 2.5
	cmd_angular = -vec.x * 2.5
	_publish_cmd_vel()

func _publish_cmd_vel() -> void:
	if ros_bus and ros_bus.has_method("publish"):
		ros_bus.publish("/cmd_vel", {"linear_x": cmd_linear, "angular_z": cmd_angular})

func _physics_process(delta: float) -> void:
	if not active_robot:
		return

	if autonomy_enabled:
		_run_autonomy_step()

	if not using_asset_robot and active_robot is CharacterBody3D:
		if cmd_linear == 0.0 and cmd_angular == 0.0:
			active_robot.velocity = Vector3.ZERO
		else:
			active_robot.rotate_y(cmd_angular * delta)
			var forward := -active_robot.global_transform.basis.z
			active_robot.velocity = forward * cmd_linear
			active_robot.move_and_slide()

	var pos := active_robot.global_position
	var rot_deg := rad_to_deg(active_robot.rotation.y)
	telemetry_label.text = "/odom | X: %.2f  Z: %.2f  Yaw: %.1f° | /cmd_vel: %.2f m/s" % [pos.x, pos.z, rot_deg, cmd_linear]

func _run_autonomy_step() -> void:
	var sectors := {"front_dist": 10.0, "left_dist": 10.0, "right_dist": 10.0}
	if active_robot.has_method("get_lidar_sectors"):
		sectors = active_robot.get_lidar_sectors()

	var err := autonomy_expr.parse(script_editor.text, ["x", "z", "yaw", "front_dist", "left_dist", "right_dist"])
	if err == OK and active_robot:
		var res = autonomy_expr.execute([
			active_robot.global_position.x,
			active_robot.global_position.z,
			active_robot.rotation.y,
			sectors["front_dist"],
			sectors["left_dist"],
			sectors["right_dist"]
		])
		if res is Array and res.size() >= 2:
			cmd_linear = clampf(float(res[0]), -3.0, 3.0)
			cmd_angular = clampf(float(res[1]), -3.0, 3.0)
			_publish_cmd_vel()

func _on_spawn_box_pressed() -> void:
	var box_body := StaticBody3D.new()
	var rng_x := randf_range(-6.0, 6.0)
	var rng_z := randf_range(-6.0, 6.0)
	box_body.position = Vector3(rng_x, 0.5, rng_z)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.0, 1.0, 1.0)
	col.shape = shape
	box_body.add_child(col)

	var mesh := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3(1.0, 1.0, 1.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.65, 0.85)
	box_mesh.material = mat
	mesh.mesh = box_mesh
	box_body.add_child(mesh)

	world_container.add_child(box_body)

func _on_toggle_follow_pressed() -> void:
	camera_rig.follow_robot = not camera_rig.follow_robot

func _on_reset_robot_pressed() -> void:
	cmd_linear = 0.0
	cmd_angular = 0.0
	_publish_cmd_vel()
	if active_robot:
		active_robot.global_position = Vector3(0, 0.14, 0)
		active_robot.rotation = Vector3.ZERO
		if active_robot is CharacterBody3D:
			active_robot.velocity = Vector3.ZERO

func _on_toggle_script_pressed() -> void:
	script_panel.visible = not script_panel.visible

func _on_run_script_pressed() -> void:
	autonomy_enabled = not autonomy_enabled
	if not autonomy_enabled:
		cmd_linear = 0.0
		cmd_angular = 0.0
		_publish_cmd_vel()
