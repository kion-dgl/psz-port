class_name PSZRemotePlayer
extends Node3D
## Remote co-op party member avatar, driven by retail cat=2 sub=1 position packets.

var slot_id: int = 0
var peer_name: String = "DS-Player"
var room_idx: int = 0
var target_pos: Vector3 = Vector3.ZERO
var target_yaw: float = 0.0
var _avatar: PSZCharacterAvatar = null
var _speed: float = 0.0


func setup(p_slot: int, p_name: String, class_idx: int = 0) -> void:
	slot_id = p_slot
	peer_name = p_name
	name = "RemotePeer_%d" % slot_id
	_avatar = PSZCharacterAvatar.new()
	add_child(_avatar)
	var rec := PSZCharacterRecord.new()
	rec.char_name = p_name
	rec.class_id = class_idx
	_avatar.build_for_character(rec, GameState.db)
	var lbl := Label3D.new()
	lbl.text = "[P%d] %s" % [slot_id + 1, peer_name]
	lbl.position = Vector3(0.0, 2.25, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 32
	lbl.pixel_size = 0.0085
	lbl.modulate = Color(0.35, 0.95, 1.0)
	lbl.outline_size = 8
	add_child(lbl)


func apply_net_pos(world_pos: Vector3, yaw_rad: float, instant: bool = false) -> void:
	target_pos = world_pos
	target_yaw = yaw_rad
	if instant:
		position = world_pos
		rotation.y = yaw_rad


func trigger_attack(combo_step: int = 1) -> void:
	if _avatar != null:
		_avatar.trigger_attack_swing(combo_step)


func _process(delta: float) -> void:
	var prev := position
	var alpha := clampf(delta * 14.0, 0.0, 1.0)
	position = position.lerp(target_pos, alpha)
	rotation.y = lerp_angle(rotation.y, target_yaw, alpha)
	_speed = (position - prev).length() / maxf(delta, 0.0001)
	if _avatar != null:
		_avatar.update_motion(delta, _speed, false)
