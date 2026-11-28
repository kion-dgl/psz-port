class_name PSZPlayer
extends Node3D
## 1:1 Phantasy Star Zero Player Controller @ 30 Hz.
## DS A/B/Y + R action palette, Hold-to-Charge PA/Techs, Hold-L Lock-On/strafe + 3D Reticle,
## 10-frame Dodge Roll, file_022 weapon timings, Shield Guard, all 11 Techs & EVP/Resistance defense.

signal stats_changed()
signal status_message(msg: String)
signal player_defeated()

const MOVE_SPEED := 5.4
const ROLL_SPEED := 9.8
const ROLL_ANIM_SPEED := 1.75
const ROLL_TOTAL_FRAMES := 39.0               # Exact file_022 slot 3 (esc_f) duration_frames = 39 across all 17 weapon categories
const ROLL_IFRAME_DURATION := 10.0 / 30.0     # Exact 10-frame (0.333s @ 30Hz) invulnerability covering launch + f=3..14 somersault + touchdown
const ROLL_DURATION := ROLL_TOTAL_FRAMES / (30.0 * ROLL_ANIM_SPEED)  # ~0.743s full roll + stand-up recovery
const ROLL_RUN_CANCEL_FRAME := 31.0           # ~0.590s: feet planted & rising from crouch -> seamless run transition if direction held
const ROLL_ACTION_CANCEL_FRAME := 35.0        # ~0.667s: near-upright stand-up -> responsive chain into attack/tech/next roll
# Exact 41-frame ROM 000_Root.z displacement curve (meters) from pmsa_esc_f (identical across all 17 weapons & 4 body groups)
const ROLL_ROOT_Z: Array[float] = [
	0.000, 0.034, 0.199, 0.807, 1.449, 1.810, 2.085, 2.350, 2.615, 2.877,
	3.186, 3.477, 3.692, 3.860, 4.001, 4.124, 4.222, 4.302, 4.371, 4.422,
	4.450, 4.461, 4.469, 4.473, 4.475, 4.475, 4.472, 4.469, 4.464, 4.460,
	4.455, 4.450, 4.443, 4.434, 4.424, 4.414, 4.403, 4.392, 4.381, 4.370, 4.361,
]
const COMBO_WINDOW := 0.55
const CHARGE_HOLD_START := 0.18
const CHARGE_DURATION := 0.72
const LOCK_RANGE := 14.0

var character: PSZCharacterRecord
var avatar: PSZCharacterAvatar
var mag_engine: PSZMagEngine
var collision: PSZCollision
var stage_ref: Node

var controls_enabled: bool = true
var hp: int = 82
var max_hp: int = 82
var last_damage_amount: int = 0
var pp: int = 67
var max_pp: int = 67
var atp: int = 56
var dfp: int = 10
var mst: int = 33
var chain_count: int = 0
var _chain_timer: float = 0.0

var locked_target: Node3D = null
var _lock_reticle: MeshInstance3D = null

var _roll_timer: float = 0.0
var _roll_dir: Vector3 = Vector3.FORWARD
var _roll_elapsed: float = 0.0
var _roll_prev_z: float = 0.0
var _is_guarding: bool = false

var _held_charge_btn: String = ""
var _held_charge_action: String = ""
var _held_charge_time: float = 0.0

var _attack_cooldown: float = 0.0
var _attack_phase_timer: float = 0.0
var _attack_hit_timer: float = 0.0
var _attack_step_vel: Vector3 = Vector3.ZERO
var _pending_attack: Dictionary = {}
var _buffered_attack: Dictionary = {}
var _tech_cast_timer: float = 0.0
var _pending_tech: Dictionary = {}
var last_cast_accepted: bool = false
var _combo_step: int = 0
var _combo_timer: float = 0.0
var _invuln_timer: float = 0.0
var _shifta_timer: float = 0.0
var _deband_timer: float = 0.0
var status_effect: String = ""
var status_lv: int = 1
var _status_timer: float = 0.0
var _status_tick_accum: float = 0.0
var _pp_regen_accum: float = 0.0
var _hp_regen_accum: float = 0.0
var is_restrained: bool = false
var _restraint_anchor: Vector3 = Vector3.ZERO
var restraint_struggle_hits: int = 0


func set_restrained(active: bool, anchor: Vector3 = Vector3.ZERO) -> void:
	is_restrained = active
	_restraint_anchor = anchor
	if active:
		restraint_struggle_hits = 0
		_roll_timer = 0.0
		_buffered_attack.clear()
		_pending_attack.clear()
		_pending_tech.clear()
		_tech_cast_timer = 0.0
		_attack_step_vel = Vector3.ZERO
		position = _restraint_anchor
		stats_changed.emit()


func is_casting_tech() -> bool:
	return not _pending_tech.is_empty()


func reset_action_cooldown() -> void:
	_attack_cooldown = 0.0
	_attack_phase_timer = 0.0
	_tech_cast_timer = 0.0
	_pending_tech.clear()
	_pending_attack.clear()


func apply_external_pull(displacement: Vector3) -> void:
	if not controls_enabled or is_restrained:
		return
	var scale := 0.45 if _roll_timer > 0.0 else 1.0
	var target := position + Vector3(displacement.x, 0.0, displacement.z) * scale
	position = _resolve_world_move(position, target)


static func normalize_status_name(raw_name: String) -> String:
	match raw_name:
		"Heat", "Fire", "Burn":
			return "Burn"
		"Ice", "Freeze":
			return "Freeze"
		"Light", "Confuse":
			return "Confuse"
		"Dark", "Poison":
			return "Poison"
		"Paralyze", "Shock":
			return "Paralyze"
		"Lightning", "Stun":
			return "Stun"
		"Slow":
			return "Slow"
		_:
			return raw_name


func is_immune_to_status(status_name: String) -> bool:
	var norm := normalize_status_name(status_name)
	if norm.is_empty():
		return false
	if character != null:
		if character.get_race_index(GameState.db) == 2 and norm in ["Poison", "Paralyze"]:
			return true
		var st := character.get_derived_stats(GameState.db)
		var imm_list: Array = st.get("status_immunities", [])
		if norm in imm_list:
			return true
	return false


func get_status_time_remaining() -> float:
	return _status_timer if not status_effect.is_empty() else 0.0


func get_buff_timers() -> Dictionary:
	return {"shifta": _shifta_timer, "deband": _deband_timer}


func apply_status_effect(status_name: String, dur: float = 6.0) -> void:
	var norm := normalize_status_name(status_name)
	if norm.is_empty():
		return
	if _roll_timer > 0.0 and _invuln_timer > 0.0:
		return
	if is_immune_to_status(norm):
		status_message.emit("Immune to %s!" % norm)
		return
	var next_se := PSZCombat.apply_status_non_stacking(status_effect, norm)
	if next_se != status_effect or status_effect == norm:
		status_effect = next_se
		status_lv = 1
		var max_dur := 2.2 if norm in ["Freeze", "Paralyze", "Stun"] else dur
		_status_timer = maxf(_status_timer, max_dur)
		_status_tick_accum = 0.0
		status_message.emit("Afflicted with %s!" % norm)
		stats_changed.emit()


func initialize(rec: PSZCharacterRecord, col: PSZCollision, p_stage: Node) -> void:
	character = rec
	collision = col
	stage_ref = p_stage

	avatar = PSZCharacterAvatar.new()
	avatar.name = "Avatar"
	avatar.rotation.y = PI
	add_child(avatar)
	avatar.set_weapon_visible(not (p_stage is DaironCityStage))
	avatar.build_for_character(character, GameState.db)

	mag_engine = PSZMagEngine.new()
	mag_engine.name = "MagCompanion"
	add_child(mag_engine)
	mag_engine.initialize(character)
	mag_engine.visible = character.mag_equipped

	sync_stats_from_record(true)


func sync_stats_from_record(preserve_hp_pp: bool = true) -> void:
	if character == null:
		return
	var st := character.get_derived_stats(GameState.db)
	max_hp = int(st["max_hp"])
	max_pp = int(st["max_pp"])
	atp = int(st["atp"])
	dfp = int(st["dfp"])
	mst = int(st["mst"])
	if preserve_hp_pp:
		hp = clampi(character.current_hp, 1, max_hp)
		pp = clampi(character.current_pp, 0, max_pp)
	else:
		hp = max_hp
		pp = max_pp
	character.current_hp = hp
	character.current_pp = pp
	if avatar != null:
		avatar.refresh_weapon(character.equipped_weapon_id, GameState.db)
	if mag_engine != null:
		mag_engine.refresh_model()
		mag_engine.visible = character.mag_equipped
	stats_changed.emit()


func get_charge_progress() -> float:
	if _held_charge_btn.is_empty() or _held_charge_time < CHARGE_HOLD_START:
		return 0.0
	var compress := character != null and bool(character.get_derived_stats(GameState.db).get("compress_pa", false))
	var eff_dur := CHARGE_DURATION * (0.60 if compress else 1.0)
	return clampf((_held_charge_time - CHARGE_HOLD_START) / eff_dur, 0.0, 1.0)


func get_locked_target() -> Node3D:
	if locked_target != null and is_instance_valid(locked_target):
		var target_hp = locked_target.get("hp")
		if target_hp == null or int(target_hp) > 0:
			return locked_target
	locked_target = null
	return null


func _ensure_reticle() -> MeshInstance3D:
	if _lock_reticle == null or not is_instance_valid(_lock_reticle):
		_lock_reticle = MeshInstance3D.new()
		_lock_reticle.name = "LockOnReticle"
		var tm := TorusMesh.new()
		tm.inner_radius = 0.62
		tm.outer_radius = 0.78
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.25, 0.95, 1.0, 0.90)
		mat.emission_enabled = true
		mat.emission = Color(0.25, 0.95, 1.0)
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tm.material = mat
		_lock_reticle.mesh = tm
		_lock_reticle.visible = false
		if get_parent() != null:
			get_parent().add_child(_lock_reticle)
	return _lock_reticle


func _cycle_lock_target(prefer_next: bool = false) -> void:
	if stage_ref == null or not stage_ref.has_method("get_active_enemies"):
		locked_target = null
		return
	var list: Array = []
	for raw_e in stage_ref.get_active_enemies():
		var e := raw_e as Node3D
		if e != null and is_instance_valid(e) and position.distance_to(e.position) <= LOCK_RANGE:
			list.append(e)
	if list.is_empty():
		locked_target = null
		return
	list.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return position.distance_squared_to(a.position) < position.distance_squared_to(b.position)
	)
	if prefer_next and locked_target != null:
		var idx := list.find(locked_target)
		if idx >= 0 and list.size() > 1:
			locked_target = list[(idx + 1) % list.size()]
			return
	locked_target = list[0]


func register_chain_hit() -> void:
	chain_count = mini(99, chain_count + 1)
	_chain_timer = 3.2


func get_chain_multiplier() -> float:
	if chain_count <= 1:
		return 1.0
	return minf(2.0, 1.0 + float(chain_count - 1) * 0.12)


func _physics_process(delta: float) -> void:
	if character != null:
		character.play_time_seconds += delta

	_invuln_timer = maxf(0.0, _invuln_timer - delta)
	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	_attack_phase_timer = maxf(0.0, _attack_phase_timer - delta)
	_shifta_timer = maxf(0.0, _shifta_timer - delta)
	_deband_timer = maxf(0.0, _deband_timer - delta)

	if _chain_timer > 0.0:
		_chain_timer = maxf(0.0, _chain_timer - delta)
		if _chain_timer <= 0.0:
			chain_count = 0

	if not _held_charge_btn.is_empty():
		_held_charge_time += delta

	# Active status tick (Burn / Poison -> strictly non-lethal, clamped >= 1 HP)
	if not status_effect.is_empty():
		_status_timer -= delta
		_status_tick_accum += delta
		if _status_tick_accum >= 2.0:
			_status_tick_accum = 0.0
			var before_hp := hp
			var nhp := PSZCombat.tick_status_non_lethal(hp, max_hp, status_effect, status_lv)
			if nhp != before_hp:
				hp = nhp
				if character != null:
					character.current_hp = hp
				PSZVFX.spawn_damage_number(get_parent() as Node3D, position, "-%d" % (before_hp - nhp), Color(0.95, 0.45, 0.95))
				stats_changed.emit()
		if _status_timer <= 0.0:
			status_effect = ""
			stats_changed.emit()

	# Hold-L Lock-On / Strafe state + 3D Target Reticle
	var l_held := controls_enabled and not (stage_ref is DaironCityStage) and (Input.is_action_pressed("ds_l") or Input.is_key_pressed(KEY_C))
	if l_held:
		if get_locked_target() == null:
			_cycle_lock_target(false)
	else:
		locked_target = null
	var lt := get_locked_target()
	var ret := _ensure_reticle()
	if ret != null:
		if lt != null:
			ret.visible = true
			ret.global_position = lt.global_position + Vector3(0.0, 0.15, 0.0)
			ret.rotation.y += delta * 4.5
		else:
			ret.visible = false
	if stage_ref != null and stage_ref.get("camera") is PSZCamera:
		(stage_ref.get("camera") as PSZCamera).lock_target = lt if l_held else null

	# Forward step-in during melee strike
	if _attack_step_vel.length() > 0.05 and _roll_timer <= 0.0:
		var next_step := position + _attack_step_vel * delta
		position = _resolve_world_move(position, next_step)
		_attack_step_vel = _attack_step_vel.lerp(Vector3.ZERO, minf(1.0, delta * 14.0))

	# Delayed strike impact frame synced to weapon hit window
	if not _pending_attack.is_empty():
		_attack_hit_timer -= delta
		if _attack_hit_timer <= 0.0:
			var pa_d := _pending_attack
			_pending_attack = {}
			if stage_ref != null and stage_ref.has_method("resolve_player_attack"):
				stage_ref.resolve_player_attack(
					self,
					float(pa_d["reach"]),
					int(pa_d["combo_step"]),
					bool(pa_d["is_heavy"]),
					bool(pa_d["is_pa"]),
					float(pa_d["shifta_m"]),
					bool(pa_d["is_ranged"]),
				)
			if mag_engine != null:
				mag_engine.add_photon_charge(12.0 if bool(pa_d["is_pa"]) else (8.0 if bool(pa_d["is_heavy"]) else 5.0))

	# Delayed technique release synced to retail effect_delay frame window
	if not _pending_tech.is_empty():
		_tech_cast_timer -= delta
		if _tech_cast_timer <= 0.0:
			var pt := _pending_tech
			_pending_tech = {}
			_tech_cast_timer = 0.0
			_execute_pending_tech(pt)

	if not _buffered_attack.is_empty() and _attack_cooldown <= 0.0 and _roll_timer <= 0.0 and _pending_tech.is_empty():
		var ba := _buffered_attack
		_buffered_attack = {}
		_execute_attack_now(bool(ba["is_heavy"]), bool(ba["is_pa"]))

	if _combo_timer > 0.0:
		_combo_timer = maxf(0.0, _combo_timer - delta)
		if _combo_timer <= 0.0:
			_combo_step = 0

	var unit_st := character.get_derived_stats(GameState.db) if character != null else {}
	var pp_rec := int(unit_st.get("pp_recovery", 0))
	var hp_rec := int(unit_st.get("hp_recovery", 0))
	_pp_regen_accum += delta
	if _pp_regen_accum >= 1.5:
		_pp_regen_accum = 0.0
		if pp < max_pp:
			pp = mini(max_pp, pp + 3 + pp_rec)
			if character != null:
				character.current_pp = pp
			stats_changed.emit()
	_hp_regen_accum += delta
	if _hp_regen_accum >= 2.0:
		_hp_regen_accum = 0.0
		if hp_rec > 0 and hp > 0 and hp < max_hp:
			hp = mini(max_hp, hp + hp_rec)
			if character != null:
				character.current_hp = hp
			stats_changed.emit()

	if not controls_enabled:
		_is_guarding = false
		if avatar != null:
			avatar.update_motion(delta, 0.0, false)
		return

	if is_restrained:
		position = _restraint_anchor
		_is_guarding = false
		if avatar != null:
			avatar.update_motion(delta, 0.0, false)
		return

	if status_effect in ["Freeze", "Paralyze", "Stun"] and _status_timer > 0.0:
		_is_guarding = false
		if avatar != null:
			avatar.update_motion(delta, 0.0, false)
		return

	# Dodge Roll: sample exact ROM pmsa_esc_f root-motion curve (4.475m peak, zero backwards drift on stand-up)
	if _roll_timer > 0.0:
		_roll_elapsed += delta
		_roll_timer = maxf(0.0, _roll_timer - delta)
		var cur_frame := _roll_elapsed * 30.0 * ROLL_ANIM_SPEED
		var cur_z := _sample_roll_root_z(cur_frame)
		var step_dist := maxf(0.0, cur_z - _roll_prev_z)
		_roll_prev_z = maxf(_roll_prev_z, cur_z)
		if step_dist > 0.0001:
			position = _resolve_world_move(position, position + _roll_dir * step_dist)
		if cur_frame >= ROLL_RUN_CANCEL_FRAME and _get_move_input_vector().length() > 0.05:
			_roll_timer = 0.0
		elif _roll_timer > 0.0:
			if avatar != null:
				avatar.update_motion(delta, step_dist / maxf(delta, 0.001), true, false, false)
			return

	var in_vec := _get_move_input_vector()
	if status_effect == "Confuse" and _status_timer > 0.0:
		in_vec = -in_vec
	var spd := 0.0
	var eff_move_spd := MOVE_SPEED * (0.55 if (status_effect == "Slow" and _status_timer > 0.0) else 1.0)
	var attack_locked := (_attack_phase_timer > 0.0) or (avatar != null and avatar.is_swinging())
	if in_vec.length() > 0.05 and not attack_locked and not _is_guarding:
		var move_dir := _input_to_world_dir(in_vec)
		if move_dir.length() > 0.01:
			if l_held and lt != null:
				# Strafe while facing locked target!
				var face := lt.global_position - position
				face.y = 0.0
				if face.length() > 0.05:
					rotation.y = lerp_angle(rotation.y, atan2(face.x, face.z) + PI, minf(1.0, delta * 18.0))
			else:
				rotation.y = lerp_angle(rotation.y, atan2(move_dir.x, move_dir.z) + PI, minf(1.0, delta * 14.0))
			var next_pos := position + move_dir * eff_move_spd * delta
			position = _resolve_world_move(position, next_pos)
			spd = eff_move_spd
	elif l_held and lt != null and not attack_locked:
		var face2 := lt.global_position - position
		face2.y = 0.0
		if face2.length() > 0.05:
			rotation.y = lerp_angle(rotation.y, atan2(face2.x, face2.z) + PI, minf(1.0, delta * 18.0))

	if avatar != null:
		avatar.update_motion(delta, spd, false, false, _is_guarding)


func _sample_roll_root_z(frame_f: float) -> float:
	var clamped := clampf(frame_f, 0.0, float(ROLL_ROOT_Z.size() - 1))
	var idx := mini(int(clamped), ROLL_ROOT_Z.size() - 2)
	var frac := clamped - float(idx)
	return lerpf(ROLL_ROOT_Z[idx], ROLL_ROOT_Z[idx + 1], frac)


func _get_move_input_vector() -> Vector2:
	var in_vec := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): in_vec.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): in_vec.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): in_vec.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): in_vec.x += 1.0
	for jid in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(jid, JOY_BUTTON_DPAD_UP): in_vec.y -= 1.0
		if Input.is_joy_button_pressed(jid, JOY_BUTTON_DPAD_DOWN): in_vec.y += 1.0
		if Input.is_joy_button_pressed(jid, JOY_BUTTON_DPAD_LEFT): in_vec.x -= 1.0
		if Input.is_joy_button_pressed(jid, JOY_BUTTON_DPAD_RIGHT): in_vec.x += 1.0
		if in_vec.length() < 0.05:
			var jx := Input.get_joy_axis(jid, JOY_AXIS_LEFT_X)
			var jy := Input.get_joy_axis(jid, JOY_AXIS_LEFT_Y)
			if Vector2(jx, jy).length() > 0.20:
				in_vec = Vector2(jx, jy)
				break
	return in_vec


func _input_to_world_dir(in_vec: Vector2) -> Vector3:
	if in_vec.length() <= 0.05:
		return Vector3.ZERO
	var norm := in_vec.normalized()
	var vp := get_viewport() if is_inside_tree() else null
	var cam := vp.get_camera_3d() if vp != null else null
	var cam_yaw := cam.global_rotation.y if cam != null else 0.0
	var move_dir := Vector3(norm.x, 0.0, norm.y).rotated(Vector3.UP, cam_yaw)
	move_dir.y = 0.0
	return move_dir.normalized() if move_dir.length() > 0.01 else Vector3.ZERO


func _resolve_world_move(from_pos: Vector3, to_pos: Vector3) -> Vector3:
	var p := collision.resolve_move(from_pos, to_pos) if collision != null else to_pos
	if stage_ref != null and stage_ref.get("stage_objects") is PSZStageObjects:
		p = (stage_ref.get("stage_objects") as PSZStageObjects).resolve_barrier_collision(from_pos, p)
	return p


func execute_palette_action(aid: String, in_city: bool = false, is_charged: bool = false) -> void:
	if aid.is_empty():
		return
	if status_effect in ["Freeze", "Paralyze", "Stun"] and _status_timer > 0.0 and not aid.begins_with("itm_"):
		return
	var in_boss: bool = stage_ref != null and (stage_ref.get("in_boss_room") == true)
	var live_st := PSZPaletteRules.get_live_action_state(aid, self, in_city, in_boss)
	if not bool(live_st.get("enabled", true)):
		var rmsg := str(live_st.get("msg", ""))
		if not rmsg.is_empty():
			status_message.emit(rmsg)
		return
	match aid:
		"attack":
			perform_attack(false, is_charged)
		"heavy":
			perform_attack(not is_charged, is_charged)
		"dodge":
			perform_dodge_roll()
		"photon_art":
			perform_attack(false, true)
		"photon_blast":
			trigger_photon_blast()
		_:
			if aid.begins_with("tech_"):
				cast_technique(aid, is_charged)
			elif aid.begins_with("itm_"):
				use_consumable(aid)


func _get_palette_slot(idx: int, fallback: String) -> String:
	if character != null and idx >= 0 and idx < character.action_palette.size():
		return str(character.action_palette[idx])
	return fallback


func _is_chargeable_action(aid: String) -> bool:
	return aid in ["attack", "heavy"] or aid.begins_with("tech_")


func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled or event.is_echo():
		return
	if is_restrained:
		if event.is_action_pressed("ds_a") or event.is_action_pressed("ds_b") or event.is_action_pressed("ds_y") or (event is InputEventKey and event.pressed and event.keycode in [KEY_J, KEY_F, KEY_K, KEY_SPACE]):
			restraint_struggle_hits += 1
			if avatar != null:
				avatar.trigger_damage_flinch()
			get_viewport().set_input_as_handled()
		return
	if status_effect in ["Freeze", "Paralyze", "Stun"] and _status_timer > 0.0:
		if event.is_action_pressed("ds_a") or event.is_action_pressed("ds_b") or event.is_action_pressed("ds_y") or (event is InputEventKey and event.pressed):
			_status_timer = maxf(0.0, _status_timer - 0.35)
			if _status_timer <= 0.0:
				status_effect = ""
			get_viewport().set_input_as_handled()
		return
	var in_city := stage_ref is DaironCityStage
	var r_held := Input.is_action_pressed("ds_r")
	var can_foie := character != null and GameState.db.get_class_max_tech_lv(character.class_id, "tech_foie") > 0
	var can_resta := character != null and GameState.db.get_class_max_tech_lv(character.class_id, "tech_resta") > 0

	if not in_city and event.is_action_pressed("ds_l"):
		_cycle_lock_target(true)
		return

	# Authentic DS Face Buttons: [0/3]=A, [1/4]=B, [2/5]=Y (+ Hold-to-Charge PA/Charged Tech & Shield Guard)
	var btn_map := {
		"ds_a": [0, 3, "attack", "tech_foie" if can_foie else "photon_art"],
		"ds_b": [1, 4, "dodge", "tech_resta" if can_resta else "itm_monomate"],
		"ds_y": [2, 5, "heavy", "itm_monomate"],
	}
	for bname in btn_map.keys():
		var spec: Array = btn_map[bname]
		if event.is_action_pressed(bname):
			if bname == "ds_a":
				if in_city and not r_held:
					return
				if not r_held and stage_ref != null and stage_ref.has_method("has_pending_interact") and stage_ref.has_pending_interact():
					return
			var slot_idx := int(spec[1]) if r_held else int(spec[0])
			var fb := str(spec[3]) if r_held else str(spec[2])
			var aid := _get_palette_slot(slot_idx, fb)
			if not in_city and _is_chargeable_action(aid):
				var wpn := GameState.db.get_weapon(character.equipped_weapon_id) if character != null else {}
				if str(wpn.get("category", "")) == "Shield" and aid == "heavy":
					_is_guarding = true
				_held_charge_btn = bname
				_held_charge_action = aid
				_held_charge_time = 0.0
			else:
				execute_palette_action(aid, in_city, false)
			return
		elif event.is_action_released(bname) and _held_charge_btn == bname:
			var act := _held_charge_action
			var charged := get_charge_progress() >= 1.0
			_held_charge_btn = ""
			_held_charge_action = ""
			_held_charge_time = 0.0
			if _is_guarding:
				_is_guarding = false
				if not charged:
					return
			execute_palette_action(act, in_city, charged)
			return

	if event.is_action_pressed("ds_x"):
		if not in_city and character != null and character.photon_gauge >= 100.0:
			trigger_photon_blast()
		elif not in_city and can_foie:
			cast_technique("tech_foie")
		return

	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_1:
				if not in_city: cast_technique("tech_foie")
			KEY_2:
				if not in_city: cast_technique("tech_barta")
			KEY_3:
				if not in_city: cast_technique("tech_zonde")
			KEY_4:
				cast_technique("tech_resta")
			KEY_5:
				cast_technique("tech_shifta")
			KEY_6:
				use_consumable("itm_monomate")
			KEY_7:
				use_consumable("itm_monofluid")


func trigger_photon_blast() -> void:
	if mag_engine == null or (character != null and not character.mag_equipped):
		return
	var res := mag_engine.try_unleash_photon_blast(atp, mst)
	if not bool(res.get("ok", false)):
		status_message.emit(str(res.get("msg", "PB Not Ready")))
		return
	var pb := str(res.get("pb", "Flozir"))
	var dmg := int(res.get("damage", 150))
	var heal := int(res.get("heal", 0))
	if heal > 0:
		hp = max_hp
		pp = max_pp
		if character != null:
			character.current_hp = hp
			character.current_pp = pp
	if stage_ref != null and stage_ref.has_method("resolve_photon_blast"):
		stage_ref.resolve_photon_blast(self, pb, dmg)
	status_message.emit("PHOTON BLAST: %s!! (%d AoE DMG)" % [pb.to_upper(), dmg])
	stats_changed.emit()


func perform_dodge_roll() -> void:
	if _roll_timer > 0.0:
		var cur_frame := _roll_elapsed * 30.0 * ROLL_ANIM_SPEED
		if cur_frame < ROLL_ACTION_CANCEL_FRAME:
			return
	_buffered_attack.clear()
	_pending_attack.clear()
	_held_charge_btn = ""
	_held_charge_action = ""
	_held_charge_time = 0.0
	_is_guarding = false
	_attack_step_vel = Vector3.ZERO
	_attack_cooldown = 0.0
	_attack_phase_timer = 0.0
	_combo_step = 0

	# Retail PSZ (FUN_0208f690 -> FUN_0206f1e0): snap facing to held movement input, else current facing
	var in_vec := _get_move_input_vector()
	var roll_dir := Vector3.ZERO
	if in_vec.length() > 0.05:
		roll_dir = _input_to_world_dir(in_vec)
	if roll_dir.length() > 0.01:
		_roll_dir = roll_dir.normalized()
		rotation.y = atan2(_roll_dir.x, _roll_dir.z) + PI
	else:
		var fwd := -(global_transform.basis.z if is_inside_tree() else transform.basis.z)
		fwd.y = 0.0
		_roll_dir = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD

	_roll_timer = ROLL_DURATION
	_roll_elapsed = 0.0
	_roll_prev_z = 0.0
	_invuln_timer = maxf(_invuln_timer, ROLL_IFRAME_DURATION)
	if avatar != null:
		avatar.trigger_dodge_roll(ROLL_ANIM_SPEED)
	PSZAudioFX.play_sfx(self, PSZAudioFX.SFX_DODGE, -8.0, 1.0)


func perform_attack(is_heavy: bool = false, is_pa: bool = false) -> void:
	if _roll_timer > 0.0:
		var cur_frame := _roll_elapsed * 30.0 * ROLL_ANIM_SPEED
		if cur_frame >= ROLL_ACTION_CANCEL_FRAME:
			_roll_timer = 0.0
		elif _roll_timer <= 0.18:
			_buffered_attack = {"is_heavy": is_heavy, "is_pa": is_pa}
			return
		else:
			return
	if _attack_cooldown > 0.0:
		if _attack_cooldown <= 0.34 and _combo_step < 3:
			_buffered_attack = {"is_heavy": is_heavy, "is_pa": is_pa}
		return
	_execute_attack_now(is_heavy, is_pa)


func _execute_attack_now(is_heavy: bool, is_pa: bool) -> void:
	var wpn := GameState.db.get_weapon(character.equipped_weapon_id) if character != null else {}
	var cat := str(wpn.get("category", "Saber"))
	var pa_variant := int(character.equipped_weapon_instance.get("pa_variant", wpn.get("pa_variant", 1))) if character != null else int(wpn.get("pa_variant", 1))
	var pa_data := GameState.db.get_photon_art(cat, maxi(1, pa_variant)) if is_pa else {}
	if is_pa:
		var base_pa_cost := maxi(1, int(pa_data.get("pp_cost", 15)))
		var pa_save := clampi(int(character.get_derived_stats(GameState.db).get("pa_save_pct", 0)), 0, 50) if character != null else 0
		var pa_cost := maxi(1, int(round(float(base_pa_cost) * float(100 - pa_save) / 100.0)))
		if pp < pa_cost:
			status_message.emit("Not enough PP for Photon Art!")
			return
		pp -= pa_cost
		if character != null:
			character.current_pp = pp
		stats_changed.emit()

	# Soft auto-face locked target OR nearest live enemy within reach cone
	var face_target := get_locked_target()
	if face_target == null and stage_ref != null and stage_ref.has_method("get_active_enemies"):
		var best_d := 5.8
		for raw_e in stage_ref.get_active_enemies():
			var e := raw_e as Node3D
			if e != null and is_instance_valid(e):
				var d := position.distance_to(e.position)
				if d < best_d:
					best_d = d
					face_target = e
	if face_target != null:
		var to_e := face_target.position - position
		to_e.y = 0.0
		if to_e.length() > 0.15:
			rotation.y = atan2(to_e.x, to_e.z) + PI

	var no_combo := cat in ["Bazooka", "Laser Cannon"]
	_combo_step = 1 if (is_pa or no_combo) else ((_combo_step % 3) + 1)
	var is_ranged := cat in ["Handgun", "Rifle", "Mech Gun", "Mechgun", "Bazooka", "Laser Cannon", "Slicer"] or (cat == "Gunblade" and (is_heavy or is_pa))
	var base_range := float(wpn.get("range_m", 2.5))
	var reach := maxf(base_range, 10.0) if is_ranged else maxf(base_range, 2.75)
	var shifta_m := 1.2 if _shifta_timer > 0.0 else 1.0

	# Read retail file_022 timing frame windows (@ 30Hz)
	var timing := GameState.db.get_weapon_timing(cat, pa_variant)
	var act_key := "pa" if is_pa else ("atk%d" % _combo_step)
	var act_t: Dictionary = timing.get(act_key, {})
	var raw_frames := int(act_t.get("duration_frames", 0))
	var raw_hit_f := int(act_t.get("hit_start", 255))
	var raw_cancel_f := int(act_t.get("cancel_start", 255))

	var swing_spd := 1.45 if is_heavy else (1.55 if _combo_step < 3 else 1.48)
	var anim_dur := avatar.trigger_attack_swing(_combo_step, is_pa, swing_spd, pa_variant) if avatar != null else 0.45
	if raw_frames > 8 and raw_frames < 90:
		anim_dur = clampf(float(raw_frames) / 30.0 / (swing_spd * 0.72), 0.34, 1.45)

	if is_pa:
		_attack_cooldown = anim_dur * 0.88
		_attack_phase_timer = anim_dur * 0.96
		_combo_timer = 0.0
	elif _combo_step == 3 or no_combo:
		_attack_cooldown = anim_dur * 0.86
		_attack_phase_timer = anim_dur * 0.96
		_combo_timer = 0.0
	else:
		var cancel_frac := 0.56
		if raw_cancel_f > 4 and raw_cancel_f < 60 and raw_frames > 0:
			cancel_frac = clampf(float(raw_cancel_f) / float(raw_frames), 0.42, 0.78)
		_attack_cooldown = anim_dur * cancel_frac
		_attack_phase_timer = anim_dur * 0.96
		_combo_timer = anim_dur + 0.42

	if not is_ranged:
		var fwd := -global_transform.basis.z
		fwd.y = 0.0
		_attack_step_vel = fwd.normalized() * (3.6 if _combo_step == 3 else 2.4)

	PSZAudioFX.play_weapon_swing(self, cat, is_heavy or is_pa)
	var hit_frac := 0.28
	if raw_hit_f > 2 and raw_hit_f < 40 and raw_frames > 0:
		hit_frac = clampf(float(raw_hit_f) / float(raw_frames), 0.16, 0.55)
	_attack_hit_timer = clampf(anim_dur * hit_frac, 0.10, 0.28)
	_pending_attack = {
		"reach": reach,
		"combo_step": _combo_step,
		"is_heavy": is_heavy,
		"is_pa": is_pa,
		"shifta_m": shifta_m,
		"is_ranged": is_ranged,
	}

	if is_pa:
		status_message.emit("PHOTON ART: %s!" % str(pa_data.get("name", wpn.get("pa", "Strike"))))


func cast_technique(tech_id: String, is_charged: bool = false) -> void:
	last_cast_accepted = false
	if is_restrained or hp <= 0:
		return
	if status_effect in ["Freeze", "Paralyze", "Stun"] and _status_timer > 0.0:
		return
	if _roll_timer > 0.0:
		if _roll_elapsed * 30.0 * ROLL_ANIM_SPEED < ROLL_ACTION_CANCEL_FRAME:
			return
		_roll_timer = 0.0
	if _attack_cooldown > 0.0 or _attack_phase_timer > 0.0 or not _pending_tech.is_empty():
		return
	if character == null:
		return
	var max_cap := GameState.db.get_class_max_tech_lv(character.class_id, tech_id)
	var cls := GameState.db.get_class_info(character.class_id)
	if max_cap <= 0 or not bool(cls.get("can_use_techs", true)):
		status_message.emit("%s cannot cast %s!" % [str(cls.get("name", "Unit")), tech_id.substr(5).capitalize()])
		return
	var tech := GameState.db.get_technique(tech_id)
	if tech.is_empty():
		return
	var u_st := character.get_derived_stats(GameState.db)
	var base_lv := character.get_tech_level(tech_id, GameState.db)
	if base_lv <= 0:
		status_message.emit("%s not learned yet!" % str(tech.get("name", tech_id)))
		return
	var lv := maxi(1, base_lv + int(u_st.get("tech_lv_bonus", 0)))
	var lvls: Array = tech.get("levels", [])
	var lv_entry: Dictionary = lvls[clampi(lv - 1, 0, lvls.size() - 1)] if not lvls.is_empty() else {}
	var mode_dict: Dictionary = lv_entry.get("charged" if is_charged else "normal", {})
	var raw_cost := int(mode_dict.get("pp_cost", tech.get("pp_cost", 10)))
	var tech_save := clampi(int(u_st.get("tech_save_pct", 0)), 0, 50)
	var cost := maxi(1 if raw_cost > 0 else 0, int(round(float(raw_cost) * float(100 - tech_save) / 100.0)))
	if pp < cost:
		status_message.emit("Insufficient PP for %s!" % str(tech.get("name", tech_id)))
		return

	pp -= cost
	character.current_pp = pp
	last_cast_accepted = true

	var wpn := GameState.db.get_weapon(character.equipped_weapon_id)
	var cat := str(wpn.get("category", "Saber"))
	var timing := GameState.db.get_weapon_timing(cat, 0)
	var tech_frames := int((timing.get("tech", {}) as Dictionary).get("duration_frames", 30))
	if tech_frames <= 0:
		tech_frames = 30
	var cast_speed := 1.55 if cat == "Wand" else (1.35 if cat == "Rod" else 1.40)
	var cast_lock := clampf(float(tech_frames) / (30.0 * cast_speed), 0.50, 0.90) + (0.12 if is_charged else 0.0)
	_attack_cooldown = cast_lock
	_attack_phase_timer = cast_lock * 0.78

	var delay_f := clampi(int(lv_entry.get("effect_delay", 5)), 3, 12)
	var release_delay := float(delay_f) / 30.0

	PSZAudioFX.play_technique(self, tech_id)
	if avatar != null:
		avatar.trigger_cast_tech()
	var ttype := str(tech.get("type", "projectile"))
	var is_sup := ttype in ["heal", "cure", "buff_atp", "buff_dfp"]
	if is_inside_tree() and get_parent() is Node3D:
		PSZVFX.spawn_glb_burst(get_parent() as Node3D, position + Vector3(0.0, 0.3, 0.0), PSZVFX.FX_TECH_L if is_sup else PSZVFX.FX_TECH, 0.30, 0.85)

	var pt := {
		"tech_id": tech_id,
		"tech": tech,
		"is_charged": is_charged,
		"lv": lv,
		"mode_dict": mode_dict,
	}
	if not is_inside_tree():
		_execute_pending_tech(pt)
	else:
		_tech_cast_timer = release_delay
		_pending_tech = pt
	stats_changed.emit()


func _execute_pending_tech(pt: Dictionary) -> void:
	if character == null or hp <= 0:
		return
	var tech_id := str(pt.get("tech_id", ""))
	var tech: Dictionary = pt.get("tech", {})
	var is_charged := bool(pt.get("is_charged", false))
	var lv := int(pt.get("lv", 1))
	var mode_dict: Dictionary = pt.get("mode_dict", {})
	var ttype := str(tech.get("type", "projectile"))
	var power := float(mode_dict.get("power", float(tech.get("power", 1.3)) * 100.0))
	var f_mult := GameState.db.get_force_tech_mult(character.class_id, tech_id)
	var vfx_parent := get_parent() as Node3D
	if ttype == "heal":
		var wpn := GameState.db.get_weapon(character.equipped_weapon_id)
		var w_boosts: Dictionary = wpn.get("tech_boosts", {})
		var st := character.get_derived_stats(GameState.db)
		var u_boost := int((st.get("tech_unit_boosts", {}) as Dictionary).get("tech_resta", 0))
		var w_mult := maxf(1.0, float(w_boosts.get("tech_resta", 100)) / 100.0) * (1.0 + float(u_boost) / 100.0)
		var heal := PSZCombat.calc_resta_heal(mst, power, f_mult, w_mult)
		hp = mini(max_hp, hp + heal)
		character.current_hp = hp
		# Resta also revives fallen APC allies if charged or close
		if stage_ref != null and stage_ref.get("_partners") is Array:
			for pnpc in stage_ref.get("_partners"):
				if pnpc != null and is_instance_valid(pnpc) and pnpc.has_method("revive"):
					pnpc.revive(0.45 if is_charged else 0.25)
		PSZVFX.spawn_technique_cast_fx(vfx_parent, tech_id, position, true, is_charged)
		status_message.emit("%sResta! +%d HP" % ["Charged " if is_charged else "", heal])
	elif ttype == "cure":
		status_effect = ""
		_status_timer = 0.0
		PSZVFX.spawn_technique_cast_fx(vfx_parent, tech_id, position, true, is_charged)
		status_message.emit("Anti! Status ailments cured!")
	elif ttype == "buff_atp":
		_shifta_timer = 45.0 + float(lv) * 3.0
		PSZVFX.spawn_technique_cast_fx(vfx_parent, tech_id, position, true, is_charged)
		status_message.emit("Shifta Lv.%d! ATP +20%%" % lv)
	elif ttype == "buff_dfp":
		_deband_timer = 45.0 + float(lv) * 3.0
		PSZVFX.spawn_technique_cast_fx(vfx_parent, tech_id, position, true, is_charged)
		status_message.emit("Deband Lv.%d! DFP +20%%" % lv)
	elif stage_ref != null and stage_ref.has_method("resolve_player_technique"):
		var dmg := PSZCombat.calc_tech_damage(mst, power, str(tech.get("element", "")), "", 0, f_mult, 1.0, get_chain_multiplier(), is_charged)
		stage_ref.resolve_player_technique(self, tech, dmg, is_charged, lv)
		status_message.emit("%s%s!" % ["Charged " if is_charged else "", str(tech.get("name", "Tech"))])
	stats_changed.emit()


func use_consumable(item_id: String) -> void:
	if character == null:
		return
	var item := GameState.db.get_consumable(item_id)
	if item.is_empty():
		return
	if str(item.get("effect", "")) == "material":
		var res := character.use_material(item_id, GameState.db)
		status_message.emit(str(res.get("msg", "")))
		if bool(res.get("ok", false)):
			sync_stats_from_record(true)
		return
	var eff := str(item.get("effect", ""))
	if eff == "trap" and character.get_race_index(GameState.db) != 2:
		status_message.emit("Only CASTs can deploy Traps!")
		return
	if eff == "trap" and stage_ref is DaironCityStage:
		status_message.emit("Cannot deploy Traps in Dairon City!")
		return
	if eff == "reveal_traps" and stage_ref is DaironCityStage:
		status_message.emit("No traps inside Dairon City!")
		return
	if eff == "telepipe" or eff == "return_city":
		if stage_ref is DaironCityStage:
			status_message.emit("Already in Dairon City!")
			return
		if stage_ref != null and (stage_ref.get("in_boss_room") == true):
			status_message.emit("Cannot use Telepipe inside a Boss Room!")
			return
	if not character.consume_item(item_id):
		status_message.emit("Out of %s!" % str(item.get("name", item_id)))
		return
	var pwr := int(item.get("power", 30))
	if eff == "heal_hp_pct":
		var heal_amt := maxi(25, int(round(float(max_hp) * float(pwr) / 100.0)))
		hp = mini(max_hp, hp + heal_amt)
		character.current_hp = hp
		PSZVFX.spawn_damage_number(get_parent() as Node3D, position, "+%d HP" % heal_amt, Color(0.3, 1.0, 0.5))
		PSZVFX.spawn_glb_burst(get_parent() as Node3D, position + Vector3(0, 0.4, 0), PSZVFX.FX_ITEM, 0.5)
		status_message.emit("Used %s! HP %d/%d" % [str(item.get("name", "")), hp, max_hp])
	elif eff == "heal_party_hp_pct":
		hp = max_hp
		character.current_hp = hp
		status_effect = ""
		_status_timer = 0.0
		if stage_ref != null and stage_ref.get("_partners") is Array:
			for pnpc in stage_ref.get("_partners"):
				if pnpc != null and is_instance_valid(pnpc) and pnpc.has_method("revive"):
					pnpc.revive(0.75)
		PSZVFX.spawn_glb_burst(get_parent() as Node3D, position + Vector3(0, 0.4, 0), PSZVFX.FX_ITEM, 0.5)
		status_message.emit("Star Atomizer! Party HP & Status Restored!")
	elif eff == "heal_pp_pct":
		var pp_amt := maxi(20, int(round(float(max_pp) * float(pwr) / 100.0)))
		pp = mini(max_pp, pp + pp_amt)
		character.current_pp = pp
		PSZVFX.spawn_damage_number(get_parent() as Node3D, position, "+%d PP" % pp_amt, Color(0.35, 0.78, 1.0))
		PSZVFX.spawn_glb_burst(get_parent() as Node3D, position + Vector3(0, 0.4, 0), PSZVFX.FX_ITEM, 0.5)
		status_message.emit("Used %s! PP %d/%d" % [str(item.get("name", "")), pp, max_pp])
	elif eff == "cure_status":
		status_effect = ""
		_status_timer = 0.0
		PSZVFX.spawn_technique_cast_fx(get_parent() as Node3D, "tech_anti", position, true)
		status_message.emit("Sol Atomizer! Status Cleared!")
	elif eff == "reveal_traps":
		if stage_ref != null and stage_ref.has_method("activate_trap_vision"):
			stage_ref.activate_trap_vision(30.0)
		PSZVFX.spawn_glb_burst(get_parent() as Node3D, position + Vector3(0, 0.4, 0), PSZVFX.FX_ITEM, 0.5)
		status_message.emit("Trap Vision! Concealed traps revealed!")
	elif eff == "trap":
		var sub_id := int(item.get("sub_id", 0))
		var trap_elem_idx := 0
		match sub_id:
			0: trap_elem_idx = 1  # Heat -> Burn
			1: trap_elem_idx = 3  # Ice -> Freeze
			2: trap_elem_idx = 2  # Light -> Confuse
			3: trap_elem_idx = 0  # Heal -> Heal
		if stage_ref != null and stage_ref.has_method("deploy_player_trap"):
			stage_ref.deploy_player_trap(trap_elem_idx, self)
		status_message.emit("Deployed %s!" % str(item.get("name", "Trap")))
	elif eff == "revive_ally":
		if stage_ref != null and stage_ref.get("_partners") is Array:
			for pnpc in stage_ref.get("_partners"):
				if pnpc != null and is_instance_valid(pnpc) and pnpc.has_method("revive"):
					pnpc.revive(1.0)
		status_message.emit("Moon Atomizer! Allies Revived!")
	elif eff == "telepipe" or eff == "return_city":
		PSZVFX.spawn_telepipe_fx(get_parent() as Node3D, position)
		status_message.emit("Telepipe -> Returning to Dairon City!")
		QuestManager.reset_deployed_to_accepted()
		GameState.save_characters()
		GameState.enter_area("00")
		return
	stats_changed.emit()


func take_damage(enemy_atp: int, elem: String = "", enemy_ata: int = 200, status_inflict: String = "") -> int:
	if _invuln_timer > 0.0 or hp <= 0 or not controls_enabled:
		return 0
	var deb_m := 1.2 if _deband_timer > 0.0 else 1.0
	var st := character.get_derived_stats(GameState.db) if character != null else {"evp": 20, "resists": {}}
	var evp := int(st.get("evp", 20))
	var res_dict: Dictionary = st.get("resists", {})
	var arm_res := int(res_dict.get(elem.to_lower(), 0)) if not elem.is_empty() else 0
	var dmg := PSZCombat.calc_enemy_damage(enemy_atp, dfp, deb_m, enemy_ata, evp, arm_res, 1.0, true)
	if dmg <= 0:
		PSZVFX.spawn_damage_number(get_parent() as Node3D, position, "DODGE", Color(0.8, 0.92, 1.0))
		return 0
	if _is_guarding:
		dmg = maxi(1, int(round(float(dmg) * 0.35)))
		if avatar != null:
			avatar.trigger_guard_hit()
	elif avatar != null:
		avatar.trigger_damage_flinch()

	last_damage_amount = dmg
	hp = maxi(0, hp - dmg)
	_invuln_timer = 0.55
	if not status_inflict.is_empty():
		apply_status_effect(status_inflict, 8.0)

	if character != null:
		character.current_hp = hp
	stats_changed.emit()
	if hp <= 0:
		if character != null and character.consume_item("itm_scape_doll"):
			hp = max_hp
			pp = max_pp
			_invuln_timer = 2.0
			character.current_hp = hp
			character.current_pp = pp
			PSZVFX.spawn_technique_cast_fx(get_parent() as Node3D, "tech_resta", position, true)
			status_message.emit("Scape Doll activated! Revived at Full HP!")
			stats_changed.emit()
			return dmg
		if stage_ref != null and stage_ref.has_method("try_partner_revive_player") and stage_ref.try_partner_revive_player(self):
			return dmg
		controls_enabled = false
		hp = 0
		if character != null:
			character.current_hp = 0
		stats_changed.emit()
		status_message.emit("INCAPACITATED! (-%d HP)" % dmg)
		player_defeated.emit()
	return dmg
