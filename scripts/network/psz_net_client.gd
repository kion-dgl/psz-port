class_name PSZNetClient
extends Node
## 1:1 Retail Phantasy Star Zero Multiplayer Cross-Play Client (Pure GDScript).
##
## Connects over WebSocket (ws:// or wss:// — works identically on native Godot AND WebGL!)
## to tools/ds_crossplay_bridge.py, exchanging authentic 4-byte-header retail PSZ packets:
##   Header: [word_len: u8, sender_slot: u8, category: u8, sub_opcode: u8]
##   - cat=7 sub=0: Stage Seed Sync (16-bit retail seed, area_code, story flag)
##   - cat=8 sub=0: Player Join (slot, name, class, hp, pp)
##   - cat=8 sub=2: Room Transition (slot, area_id, room_idx)
##   - cat=8 sub=3: HP / PP Status Sync
##   - cat=2 sub=1: Player Position (FX32 local room x, z, u16 angle)
##   - cat=2 sub=5: Player Attack Swing (combo_step)
##   - cat=4 sub=1: Enemy Kill (global retail enemy_key 0..N-1)
##   - cat=4 sub=2: Enemy Damage (global retail enemy_key, damage, remaining_hp)
##   - cat=5 sub=4: Key Pickup (room_idx, key_slot)
##   - cat=5 sub=5: Key Gate Unlock (room_idx, dir)
##   - cat=10 sub=0: Stage Clear / Victory Sync

signal connected_to_bridge(local_slot: int)
signal disconnected_from_bridge()
signal stage_seed_received(seed_u32: int, area_code: String, is_story: bool)
signal peer_joined(slot: int, peer_name: String, class_id: String, hp: int, max_hp: int)
signal peer_room_changed(slot: int, room_idx: int)
signal peer_pos_updated(slot: int, local_x: float, local_z: float, yaw_u16: int, flag: int)
signal peer_attacked(slot: int, combo_step: int)
signal peer_hp_updated(slot: int, hp: int, max_hp: int, pp: int, max_pp: int)
signal remote_enemy_damaged(enemy_key: int, damage: int, hp_after: int, attacker_slot: int)
signal remote_enemy_killed(enemy_key: int, killer_slot: int)
signal remote_key_picked(room_idx: int, slot: int)
signal remote_gate_unlocked(room_idx: int, dir_name: String)
signal remote_stage_cleared(sender_slot: int)
signal raw_packet_received(cat: int, sub: int, sender: int, raw: PackedByteArray)

var ws: WebSocketPeer = null
var server_url: String = ""
var local_slot: int = 3
var is_connected_bridge: bool = false
var packets_sent: int = 0
var packets_received: int = 0
var last_seed: int = 0
var peers: Dictionary = {}  # slot: int -> Dictionary

var _was_open: bool = false
var _pos_accum: float = 0.0


func connect_to_bridge(url: String, preferred_slot: int = 3) -> Error:
	server_url = url
	local_slot = preferred_slot
	ws = WebSocketPeer.new()
	ws.inbound_buffer_size = 262144
	ws.outbound_buffer_size = 262144
	_was_open = false
	is_connected_bridge = false
	return ws.connect_to_url(url)


func disconnect_bridge() -> void:
	if ws != null:
		ws.close()
	is_connected_bridge = false
	_was_open = false


func _process(delta: float) -> void:
	if ws == null:
		return
	ws.poll()
	var st := ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		if not _was_open:
			_was_open = true
			is_connected_bridge = true
			connected_to_bridge.emit(local_slot)
		while ws.get_available_packet_count() > 0:
			var pkt := ws.get_packet()
			if ws.was_string_packet():
				_handle_text_message(pkt.get_string_from_utf8())
			else:
				_handle_binary_retail_packet(pkt)
	elif st == WebSocketPeer.STATE_CLOSED and _was_open:
		_was_open = false
		is_connected_bridge = false
		disconnected_from_bridge.emit()
	_pos_accum += delta


## Build authentic retail 4-byte-header PSZ packet: [word_len, sender, cat, sub, payload...]
static func build_retail_packet(cat: int, sub: int, sender: int, payload: PackedByteArray) -> PackedByteArray:
	var padded_len := ((payload.size() + 3) / 4) * 4
	var total := 4 + padded_len
	var out := PackedByteArray()
	out.resize(total)
	out[0] = (total / 4) & 0xFF
	out[1] = sender & 0xFF
	out[2] = cat & 0xFF
	out[3] = sub & 0xFF
	for i in range(payload.size()):
		out[4 + i] = payload[i]
	return out


func send_retail_packet(cat: int, sub: int, payload: PackedByteArray, meta: Dictionary = {}) -> void:
	if not is_connected_bridge or ws == null:
		return
	var raw := build_retail_packet(cat, sub, local_slot, payload)
	var env := {
		"type": "pkt",
		"cat": cat,
		"sub": sub,
		"sender": local_slot,
		"hex": raw.hex_encode(),
	}
	if not meta.is_empty():
		env["meta"] = meta
	ws.send_text(JSON.stringify(env))
	packets_sent += 1


func send_join(player_name: String, class_id: String, hp: int, max_hp: int, pp: int, max_pp: int) -> void:
	var payload := PackedByteArray()
	payload.resize(16)
	payload.encode_u16(0, hp)
	payload.encode_u16(2, max_hp)
	payload.encode_u16(4, pp)
	payload.encode_u16(6, max_pp)
	send_retail_packet(8, 0, payload, {
		"name": player_name,
		"class_id": class_id,
		"hp": hp,
		"max_hp": max_hp,
		"pp": pp,
		"max_pp": max_pp,
	})


func send_room_change(area_id: int, room_idx: int, room_id: String = "") -> void:
	# Authentic FUN_02085fe0 (cat=8, sub=2, 12 bytes): [hdr, player_id:i32, area_id:u16, room_idx:u16]
	var payload := PackedByteArray()
	payload.resize(8)
	payload.encode_s32(0, local_slot)
	payload.encode_u16(4, area_id)
	payload.encode_u16(6, room_idx)
	send_retail_packet(8, 2, payload, {"area_id": area_id, "room_idx": room_idx, "room_id": room_id})


func send_player_pos(local_x: float, local_z: float, yaw_rad: float, flag: int = 0) -> void:
	# Authentic FUN_0208d4f0 (cat=2, sub=1, 16 bytes): [hdr, fx_x:i32, fx_z:i32, idx:i8, flag:u8, angle:u16]
	var payload := PackedByteArray()
	payload.resize(12)
	payload.encode_s32(0, int(round(local_x * 4096.0)))
	payload.encode_s32(4, int(round(local_z * 4096.0)))
	payload[8] = local_slot & 0xFF
	payload[9] = flag & 0xFF
	var angle_u16 := int(round(fposmod(yaw_rad, TAU) / TAU * 65536.0)) & 0xFFFF
	payload.encode_u16(10, angle_u16)
	send_retail_packet(2, 1, payload)


func send_player_attack(combo_step: int, yaw_rad: float = 0.0, target_eid: int = -1) -> void:
	# Retail-verified FUN_0208d688 (cat=2, sub=5, 16 bytes):
	# [hdr, yaw_u16:u16, combo_step:u16, player_slot:u32, target_eid:s32]
	var payload := PackedByteArray()
	payload.resize(12)
	var angle_u16 := int(round(fposmod(yaw_rad, TAU) / TAU * 65536.0)) & 0xFFFF
	payload.encode_u16(0, angle_u16)
	payload.encode_u16(2, combo_step & 0xFFFF)
	payload.encode_u32(4, local_slot)
	payload.encode_s32(8, target_eid)
	send_retail_packet(2, 5, payload, {"combo_step": combo_step})


func send_enemy_damage(enemy_key: int, damage: int, hp_after: int, room_idx: int = 0) -> void:
	# Retail-verified cat=4, sub=2 (FUN_02036148, 44 bytes = 0x0b words):
	# [hdr, entity_id:u32, delta_hp:s16, ..., entity_id:u32 @36, room_key:u32 @40]
	var payload := PackedByteArray()
	payload.resize(40)
	payload.encode_u32(0, enemy_key)
	payload.encode_s16(4, -absi(damage))
	payload.encode_u32(32, enemy_key)
	payload.encode_u16(36, 1)
	payload.encode_u16(38, room_idx & 0xFFFF)
	send_retail_packet(4, 2, payload, {"enemy_key": enemy_key, "damage": damage, "hp_after": hp_after, "room_idx": room_idx})


func send_enemy_kill(enemy_key: int, final_damage: int = 999, room_idx: int = 0) -> void:
	# Retail-verified cat=4, sub=1 (FUN_020514dc, 24 bytes = 0x06 words):
	# [hdr, entity_id:u32, dmg:u16, flags:u16, killer_slot:u32, entity_id:u32, room_key:u32]
	var payload := PackedByteArray()
	payload.resize(20)
	payload.encode_u32(0, enemy_key)
	payload.encode_u16(4, absi(final_damage) & 0x3FFF)
	payload.encode_u16(6, 0x0C00)
	payload.encode_u32(8, local_slot)
	payload.encode_u32(12, enemy_key)
	payload.encode_u16(16, 1)
	payload.encode_u16(18, room_idx & 0xFFFF)
	send_retail_packet(4, 1, payload, {"enemy_key": enemy_key, "damage": final_damage, "room_idx": room_idx})


func send_key_pickup(room_idx: int) -> void:
	var payload := PackedByteArray()
	payload.resize(8)
	payload.encode_s32(0, room_idx)
	payload.encode_s32(4, local_slot)
	send_retail_packet(5, 4, payload, {"room_idx": room_idx})


func send_gate_unlock(room_idx: int, dir_name: String) -> void:
	var payload := PackedByteArray()
	payload.resize(8)
	payload.encode_s32(0, room_idx)
	var dcode: int = {"N": 0, "E": 1, "S": 2, "W": 3}.get(dir_name, 0)
	payload.encode_s32(4, dcode)
	send_retail_packet(5, 5, payload, {"room_idx": room_idx, "dir": dir_name})


func send_stage_clear(area_code: String) -> void:
	var payload := PackedByteArray()
	payload.resize(4)
	payload.encode_u32(0, int(area_code))
	send_retail_packet(10, 0, payload, {"area_code": area_code})


func _handle_text_message(txt: String) -> void:
	var parsed = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return
	var msg: Dictionary = parsed
	var mtype := str(msg.get("type", ""))
	if mtype == "hello":
		local_slot = int(msg.get("assigned_slot", local_slot))
		if msg.has("seed"):
			last_seed = int(msg.get("seed", 0))
			stage_seed_received.emit(last_seed, str(msg.get("area_code", "01")), bool(msg.get("is_story", true)))
		return
	if mtype != "pkt":
		return
	var hex_str := str(msg.get("hex", ""))
	var raw := hex_str.hex_decode() if not hex_str.is_empty() else PackedByteArray()
	var cat := int(msg.get("cat", raw[2] if raw.size() >= 4 else 0))
	var sub := int(msg.get("sub", raw[3] if raw.size() >= 4 else 0))
	var sender := int(msg.get("sender", raw[1] if raw.size() >= 4 else 0))
	var meta: Dictionary = msg.get("meta", {}) if msg.get("meta", {}) is Dictionary else {}
	_dispatch_retail_packet(cat, sub, sender, raw, meta)


func _handle_binary_retail_packet(raw: PackedByteArray) -> void:
	if raw.size() < 4:
		return
	_dispatch_retail_packet(raw[2], raw[3], raw[1], raw, {})


func _dispatch_retail_packet(cat: int, sub: int, sender: int, raw: PackedByteArray, meta: Dictionary) -> void:
	packets_received += 1
	raw_packet_received.emit(cat, sub, sender, raw)
	if sender == local_slot and cat != 7:
		return

	match cat:
		7:
			if sub == 0:
				var seed_val := int(meta.get("seed", raw.decode_u32(4) if raw.size() >= 8 else 0))
				last_seed = seed_val
				stage_seed_received.emit(seed_val, str(meta.get("area_code", "01")), bool(meta.get("is_story", true)))
		8:
			if sub == 0:
				var pname := str(meta.get("name", "DS-Player"))
				var pcls := str(meta.get("class_id", "HUmar"))
				var php := int(meta.get("hp", 82))
				var pmhp := int(meta.get("max_hp", 82))
				peers[sender] = {"name": pname, "class_id": pcls, "hp": php, "max_hp": pmhp, "room_idx": int(meta.get("room_idx", 0))}
				peer_joined.emit(sender, pname, pcls, php, pmhp)
			elif sub == 2:
				var ridx := int(meta.get("room_idx", raw.decode_u16(10) if raw.size() >= 12 else 0))
				if peers.has(sender):
					peers[sender]["room_idx"] = ridx
				peer_room_changed.emit(sender, ridx)
			elif sub == 3:
				var php := int(meta.get("hp", 82))
				var pmhp := int(meta.get("max_hp", 82))
				var ppp := int(meta.get("pp", 67))
				var pmpp := int(meta.get("max_pp", 67))
				peer_hp_updated.emit(sender, php, pmhp, ppp, pmpp)
		2:
			if sub == 1 and raw.size() >= 16:
				var lx := float(raw.decode_s32(4)) / 4096.0
				var lz := float(raw.decode_s32(8)) / 4096.0
				var pslot := raw[12]
				var flag := raw[13]
				var yaw_u16 := raw.decode_u16(14)
				peer_pos_updated.emit(pslot, lx, lz, yaw_u16, flag)
			elif sub == 4 and raw.size() >= 16:
				# Retail stop / warp snap: [hdr, x_fx32, z_fx32, yaw_u16, flags:u8, slot:u8]
				var lx := float(raw.decode_s32(4)) / 4096.0
				var lz := float(raw.decode_s32(8)) / 4096.0
				var yaw_u16 := raw.decode_u16(12)
				var flag := raw[14]
				var pslot := raw[15]
				peer_pos_updated.emit(pslot, lx, lz, yaw_u16, flag)
			elif sub == 5:
				var step := int(meta.get("combo_step", raw.decode_u16(6) if raw.size() >= 8 else 1))
				peer_attacked.emit(sender, step)
			elif sub == 0x18 and raw.size() >= 10:
				var php := raw.decode_u16(6)
				var pmhp := raw.decode_u16(8)
				peer_hp_updated.emit(sender, php, pmhp, 0, 0)
		4:
			if sub == 1:
				var ekey := int(meta.get("enemy_key", raw.decode_u32(4) if raw.size() >= 8 else -1))
				if ekey >= 0:
					remote_enemy_killed.emit(ekey, sender)
			elif sub == 2:
				var ekey := int(meta.get("enemy_key", raw.decode_u32(4) if raw.size() >= 8 else -1))
				var dmg := int(meta.get("damage", absi(raw.decode_s16(8)) if raw.size() >= 10 else 1))
				var hp_after := int(meta.get("hp_after", -1))
				if ekey >= 0:
					remote_enemy_damaged.emit(ekey, dmg, hp_after, sender)
		5:
			if sub == 4:
				var ridx := int(meta.get("room_idx", raw.decode_s32(4) if raw.size() >= 8 else 0))
				remote_key_picked.emit(ridx, sender)
			elif sub == 5:
				var ridx := int(meta.get("room_idx", raw.decode_s32(4) if raw.size() >= 8 else 0))
				var dname := str(meta.get("dir", ["N", "E", "S", "W"][(raw.decode_s32(8) if raw.size() >= 12 else 0) % 4]))
				remote_gate_unlocked.emit(ridx, dname)
		10:
			if sub == 0:
				remote_stage_cleared.emit(sender)
