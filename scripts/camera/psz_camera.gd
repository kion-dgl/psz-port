class_name PSZCamera
extends Camera3D
## Authentic Nintendo DS Phantasy Star Zero 3rd-person follow camera (44 deg FOV, 5.0m follow, 11.25 deg pitch, Hold-L lock-on/snap).

@export var target_path: NodePath
@export var follow_distance: float = 5.0
@export var follow_height: float = 2.14
@export var look_height: float = 1.15
@export var pitch_deg: float = 11.25
@export var orbit_speed: float = 2.4

var target: Node3D
var lock_target: Node3D = null
var yaw: float = 0.0
var _target_yaw: float = 0.0
var fixed_city_mode: bool = false
var fixed_yaw: float = 0.0
var cutscene_override: bool = false


func set_cutscene_view(cam_pos: Vector3, look_pt: Vector3) -> void:
	cutscene_override = true
	if is_inside_tree():
		global_position = cam_pos
		look_at(look_pt, Vector3.UP)
	else:
		position = cam_pos


func clear_cutscene_view() -> void:
	cutscene_override = false
	_snap_immediate()


func _init() -> void:
	fov = 44.0


func _ready() -> void:
	fov = 44.0
	if not target_path.is_empty():
		target = get_node_or_null(target_path) as Node3D


func set_city_fixed_angle(p_yaw: float, p_distance: float = 5.0, p_height: float = 2.14, p_look_height: float = 1.45, p_fov: float = 44.0) -> void:
	fixed_city_mode = true
	fixed_yaw = p_yaw
	follow_distance = p_distance
	follow_height = p_height
	look_height = p_look_height
	fov = p_fov
	yaw = p_yaw
	_target_yaw = p_yaw
	if target != null:
		_snap_immediate()


func attach_target(node: Node3D) -> void:
	target = node
	if target != null:
		yaw = fixed_yaw if fixed_city_mode else target.rotation.y
		_target_yaw = yaw
		_snap_immediate()


func snap_behind_player() -> void:
	if fixed_city_mode:
		_target_yaw = fixed_yaw
	elif target != null:
		_target_yaw = target.rotation.y


func _effective_height() -> float:
	if fixed_city_mode:
		return follow_height
	return look_height + follow_distance * tan(deg_to_rad(clampf(pitch_deg, 2.0, 35.0)))


func _physics_process(delta: float) -> void:
	if cutscene_override:
		return
	if target == null:
		return
	var l_held := Input.is_action_pressed("ds_l") or Input.is_key_pressed(KEY_C)
	if fixed_city_mode:
		_target_yaw = fixed_yaw
	else:
		var lt := lock_target
		if lt == null and target.has_method("get_locked_target"):
			lt = target.get_locked_target() as Node3D
		if l_held and lt != null and is_instance_valid(lt):
			var to_t := lt.global_position - target.global_position
			to_t.y = 0.0
			if to_t.length() > 0.1:
				# Position camera behind player facing toward lock_target
				_target_yaw = atan2(-to_t.x, -to_t.z)
		elif l_held:
			snap_behind_player()
		else:
			var rot_in := 0.0
			for jid in Input.get_connected_joypads():
				var rx := Input.get_joy_axis(jid, JOY_AXIS_RIGHT_X)
				if absf(rx) > 0.22:
					rot_in = rx
					break
			if absf(rot_in) <= 0.01:
				if Input.is_key_pressed(KEY_BRACKETLEFT):
					rot_in = -1.0
				elif Input.is_key_pressed(KEY_BRACKETRIGHT):
					rot_in = 1.0
			if absf(rot_in) > 0.01:
				_target_yaw += rot_in * orbit_speed * delta

	yaw = lerp_angle(yaw, _target_yaw, minf(1.0, delta * 9.0))
	var h := _effective_height()
	var offset := Vector3(sin(yaw) * follow_distance, h, cos(yaw) * follow_distance)
	var desired := target.global_position + offset
	global_position = global_position.lerp(desired, minf(1.0, delta * 10.0))
	var look_pt := target.global_position + Vector3(0.0, look_height, 0.0)
	if not fixed_city_mode and l_held and lock_target != null and is_instance_valid(lock_target):
		look_pt = look_pt.lerp(lock_target.global_position + Vector3(0.0, 0.9, 0.0), 0.35)
	look_at(look_pt, Vector3.UP)


func _snap_immediate() -> void:
	if target == null:
		return
	var tpos := target.global_position if target.is_inside_tree() else target.position
	var offset := Vector3(sin(yaw) * follow_distance, _effective_height(), cos(yaw) * follow_distance)
	if is_inside_tree():
		global_position = tpos + offset
		look_at(tpos + Vector3(0.0, look_height, 0.0), Vector3.UP)
	else:
		position = tpos + offset
