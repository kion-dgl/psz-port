class_name PSZBoss
extends PSZEnemy
## 1:1 Retail Phantasy Star Zero Boss AI Controllers (ov019..ov023, ov031).
##   - boss_dragon    (ov020 Reyburn): Horn break disables Bite, 60 deg rear Tail Spin, Rage Sky Dive + Center Breath + Wind Push
##   - boss_octopus   (ov021 Octo Diablo): 7 channels, Mode-0 clamp -> dive -> Mode-1 orbit, Spout Kaeru Frog / Big Canon, Suction / Swallow / EatCancel / Vomit, Tear CD 60->40->20s
##   - boss_robot     (ov022 Chaos & Mobius): Single shared HP pool driving twin Chaos (z_003n) & Mobius (z_003u), 60f stillness warp-dive, 299f burrow + dual o0c_bsef01 Slow-Holes
##   - boss_robot_cmb (ov022 Humilias): Freeze/Slow guns, Sword Sweep, Drill Charge, 75/50/25% splits, <66/<33% knockdowns, 3x3 Floor Hazard Modes 0..3 (NO fake Aegis Shield)
##   - boss_mother    (ov031 Mother Trinity): Barrier tied to 3 isolated pieces + break enrage, 3 north-row cover pillars (keys 1,2,3), Phase 2 kao_a->kao_b Judgment Laser
##   - boss_darkfalz  (ov019 Dark Falz): <50% Swim toggle, 4 Targetable Orbiting Bits (Player Cage + Hit-Recall), 42m laser, Diffusion Black Hole + 12 bombs, 2 Grants Pillars, 8 Outer Orbs
##   - mother*        (ov023 Tower Mothers): Hover/teleport, 20%-HP-lost Dash Counter, Type-4 Tracking Orbital Strike, Heaven's Triple Burst

signal boss_announcement(text: String)
signal minion_spawn_requested(enemy_id: String, pos: Vector3)

const REYBURN_HORN_GLB := "res://assets/enemies/boss_dragon_horn.glb"
const REYBURN_DMG_GLB := "res://assets/effects/boss/o0b_dradmg.glb"
const ROBOT_CHAOS_GLB := "res://assets/enemies/boss_robot_chaos.glb"
const ROBOT_MOBIUS_GLB := "res://assets/enemies/boss_robot_mobius.glb"
const ROBOT_CHAOS_ANIM := "res://data/animations/enemies/boss_robot_chaos.tres"
const ROBOT_MOBIUS_ANIM := "res://data/animations/enemies/boss_robot_mobius.tres"
const BSEF_GLB := "res://assets/effects/boss/o0c_bsef01.glb"
const FLOOR_GLB_FMT := "res://assets/effects/boss/floor_%s.glb"
const MOTHER_KAO_A_GLB := "res://assets/enemies/boss_mother_kao_a.glb"
const MOTHER_KAO_B_GLB := "res://assets/enemies/boss_mother_kao_b.glb"
const MOTHER_BR_GLB := "res://assets/effects/boss/ef_e_m_br.glb"
const MOTHER_KAZE_GLB := "res://assets/effects/boss/ef_e_m_kaze.glb"
const SHRINE_COVER_GLB := "res://assets/effects/boss/s07z_obj.glb"
const FALZ_BIT_GLB := "res://assets/effects/boss/ef_e_d_bit.glb"
const FALZ_BHOLE_GLB := "res://assets/effects/boss/ef_e_d_bhole.glb"
const FALZ_EMIT_GLB := "res://assets/effects/boss/ef_e_d_emit.glb"
const FALZ_SPREAD_GLB := "res://assets/effects/boss/ef_e_d_spread.glb"

var _special_cd: float = 2.4
var _phase: int = 1
var _telegraph_timer: float = 0.0
var _pending_move: String = ""
var _shield_timer: float = 0.0  # Retained strictly for legacy test property access; never raised by Humilias
var _airborne_timer: float = 0.0
var _vfx_root: Node3D
var intro_active: bool = false
var _intro_timer: float = 0.0
var _close_camp_timer: float = 0.0
var _rear_camp_timer: float = 0.0
var _in_damage_commit: bool = false

# ov021 Octo Diablo controller + mirrored state for clean inspection/testing
var octo_ctrl: PSZOctoDiabloController = null
var octo_torn_tentacles: int = 0

# ov020 Reyburn state (+0x9C cumulative damage taken -> 20% threshold, +0xEC behaviour bitfield)
var reyburn_horn_broken: bool = false
var _reyburn_horn_node: Node3D = null
var _reyburn_horn_dmg: int = 0
var reyburn_rage: bool = false
var reyburn_cum_dmg: int = 0
var reyburn_state_flags: int = 0

# ov022 Chaos & Mobius state (single shared HP driving two visual sub-actors)
var _chaos_actor: Node3D = null
var _mobius_actor: Node3D = null
var _player_last_pos: Vector3 = Vector3.ZERO
var _stillness_timer: float = 0.0
var _stillness_dive_target: Vector3 = Vector3.ZERO
var _stillness_grace: float = 0.0
var _burrow_timer: float = 0.0
var _burrow_target: Vector3 = Vector3.ZERO
var chaos_stillness_dives: int = 0
var _bsef_holes: Array[Dictionary] = []
var _twin_orbit_phase: float = 0.0
var _stillness_ring_node: Node3D = null

# ov022 Humilias state
var humilias_floor_mode: int = 0
var _humilias_split_flags: int = 0   # bit0<=75%, bit1<=50%, bit2<=25%
var _humilias_kd_flags: int = 0      # bit0<66%, bit1<33%
var humilias_knockdowns: int = 0
var _humilias_kd_timer: float = 0.0
var _floor_tiles_root: Node3D = null
var _floor_hazard_timer: float = 0.0
var _floor_warn_timer: float = 0.0
var _floor_active_panels: Array[Dictionary] = []

# ov031 Mother Trinity & Mother Piece state
var mother_pieces: Array[PSZEnemy] = []
var mother_cover_pillars: Array[Node3D] = []
var _mother_cover_visual: Node3D = null
var mother_awakened: bool = false
var _mother_kao_a: Node3D = null
var _mother_kao_b: Node3D = null

# ov019 Dark Falz state
var falz_swimming: bool = false
var _falz_swim_timer: float = 0.0
var _falz_swim_dir: Vector3 = Vector3.FORWARD
var falz_bits: Array[PSZEnemy] = []
var falz_cage_active: bool = false
var _falz_cage_timer: float = 0.0

# ov023 Tower Mothers state
var mother_dash_count: int = 0
var _mother_last_dash_pct: float = 1.0


func setup(p_info: Dictionary, p_col: PSZCollision, p_player: PSZPlayer, diff_mult: float = 1.0, boosted: bool = false) -> void:
	super.setup(p_info, p_col, p_player, diff_mult, boosted)
	is_boss = bool(p_info.get("is_boss", true))
	var qscale := QuestManager.get_active_quest_stat_scale(is_boss)
	var hp_s := float(qscale.get("hp", 1.0))
	var atp_s := float(qscale.get("atp", 1.0))
	var dfp_s := float(qscale.get("dfp", 1.0))
	if not is_equal_approx(hp_s, 1.0) or not is_equal_approx(atp_s, 1.0) or not is_equal_approx(dfp_s, 1.0):
		# Exact Retail ROM Story-Mode single-player scaling (FUN_020320c8 / quest_0030*.rel)
		atp = maxi(10, int(round(float(atp) * atp_s)))
		atp_min = maxi(8, int(round(float(atp_min) * atp_s)))
		dfp = maxi(1, int(round(float(dfp) * dfp_s)))
		max_hp = maxi(100, int(round(float(max_hp) * hp_s)))
		hp = max_hp
		_refresh_label()
	_vfx_root = Node3D.new()
	add_child(_vfx_root)
	if p_player != null:
		_player_last_pos = p_player.position
	_init_boss_variant_rig()


func start_intro(duration: float = 1.65) -> void:
	intro_active = true
	_intro_timer = maxf(0.1, duration)


func end_intro() -> void:
	intro_active = false
	_intro_timer = 0.0


func is_invulnerable() -> bool:
	if _in_damage_commit:
		return false
	if intro_active and (target_player == null or not target_player.controls_enabled):
		return true
	if _airborne_timer > 0.0 or _burrow_timer > 0.0 or falz_swimming:
		return true
	if octo_ctrl != null and octo_ctrl.dive_state != 0:
		return true
	return super.is_invulnerable()


func _init_boss_variant_rig() -> void:
	match enemy_id:
		"boss_octopus":
			_special_cd = 1.6
			octo_ctrl = PSZOctoDiabloController.new()
			octo_ctrl.attach(self)
		"boss_dragon":
			_special_cd = 1.5
			hit_radius = maxf(hit_radius, 2.8)
			if _model_root != null:
				var horn_inst := PSZAssetLoader.instantiate_model(REYBURN_HORN_GLB)
				if horn_inst != null:
					_reyburn_horn_node = horn_inst
					_reyburn_horn_node.name = "ReyburnHorn"
					_model_root.add_child(_reyburn_horn_node)
		"boss_robot":
			_special_cd = 2.4
			hit_radius = maxf(hit_radius, 2.6)
			_init_chaos_mobius_twins()
		"boss_robot_cmb":
			_special_cd = 1.6
			hit_radius = maxf(hit_radius, 2.8)
			_floor_tiles_root = Node3D.new()
			_floor_tiles_root.name = "HumiliasFloorGrid"
			if get_parent() != null:
				get_parent().add_child(_floor_tiles_root)
		"boss_mother":
			_special_cd = 1.6
			hit_radius = maxf(hit_radius, 3.2)
			_init_mother_trinity_rig()
		"boss_mother_piece":
			_special_cd = 2.2
			hit_radius = maxf(hit_radius, 1.4)
			_swap_mother_piece_model()
		"boss_darkfalz":
			_special_cd = 1.5
			hit_radius = maxf(hit_radius, 2.8)
		"mother", "mother_sword", "mother_gun", "mother_tech":
			_special_cd = 1.8
			hit_radius = maxf(hit_radius, 2.0)
		_:
			pass


func _init_chaos_mobius_twins() -> void:
	# Hide generic merged mesh container & mount twin Chaos (z_003n) + Mobius (z_003u) controlled by ONE shared HP pool
	if _model_root == null:
		return
	for ch in _model_root.get_children():
		if ch is Node3D:
			(ch as Node3D).visible = false
	var chaos_inst := PSZAssetLoader.instantiate_model(ROBOT_CHAOS_GLB)
	if chaos_inst != null:
		_chaos_actor = chaos_inst
		_chaos_actor.name = "ChaosSubActor"
		_chaos_actor.position = Vector3(-2.1, 0.0, 0.0)
		_model_root.add_child(_chaos_actor)
		_play_subactor_anim(_chaos_actor, ROBOT_CHAOS_ANIM, "_wat")
	var mobius_inst := PSZAssetLoader.instantiate_model(ROBOT_MOBIUS_GLB)
	if mobius_inst != null:
		_mobius_actor = mobius_inst
		_mobius_actor.name = "MobiusSubActor"
		_mobius_actor.position = Vector3(2.1, 0.0, 0.0)
		_model_root.add_child(_mobius_actor)
		_play_subactor_anim(_mobius_actor, ROBOT_MOBIUS_ANIM, "_wat")


func _play_subactor_anim(node: Node, lib_path: String, hint: String) -> void:
	var lib := PSZAssetLoader.load_animation_library(lib_path)
	if lib == null or lib.get_animation_list().is_empty():
		return
	var sk := _find_skel(node)
	if sk == null or sk.get_parent() == null:
		return
	var ap := AnimationPlayer.new()
	sk.get_parent().add_child(ap)
	ap.add_animation_library("s", lib)
	var chosen := String(lib.get_animation_list()[0])
	for a in lib.get_animation_list():
		if String(a).to_lower().contains(hint):
			chosen = String(a)
			break
	var anim := lib.get_animation(chosen)
	if anim != null:
		anim.loop_mode = Animation.LOOP_LINEAR
	ap.play("s/" + chosen)


func _swap_mother_piece_model() -> void:
	var variant := int(info_dict.get("piece_variant", 0))
	var paths: Array[String] = [
		"res://assets/enemies/boss_mother_piece_a.glb",
		"res://assets/enemies/boss_mother_piece_b.glb",
		"res://assets/enemies/boss_mother_piece_c.glb",
	]
	var p: String = paths[clampi(variant, 0, paths.size() - 1)]
	if _model_root != null and variant > 0 and PSZAssetLoader.exists(p):
		for c in _model_root.get_children():
			c.queue_free()
		var inst := PSZAssetLoader.instantiate_model(p)
		if inst != null:
			_model_root.add_child(inst)


func _init_mother_trinity_rig() -> void:
	if _model_root == null:
		return
	var ka_inst := PSZAssetLoader.instantiate_model(MOTHER_KAO_A_GLB)
	if ka_inst != null:
		_mother_kao_a = ka_inst
		_mother_kao_a.position = Vector3(0.0, 2.2, 0.3)
		_model_root.add_child(_mother_kao_a)
	var kb_inst := PSZAssetLoader.instantiate_model(MOTHER_KAO_B_GLB)
	if kb_inst != null:
		_mother_kao_b = kb_inst
		_mother_kao_b.position = Vector3(0.0, 2.2, 0.3)
		_mother_kao_b.visible = false
		_model_root.add_child(_mother_kao_b)


func register_mother_pieces_and_pillars(pieces: Array[PSZEnemy], par_node: Node3D) -> void:
	mother_pieces = pieces
	for idx in range(pieces.size()):
		var pc: PSZEnemy = pieces[idx]
		if pc != null and is_instance_valid(pc):
			pc.defeated.connect(_on_mother_piece_destroyed)
	# Spawn 3 North-row cover pillar anchors inside walkable s07z_na1 + centered visual s07z_obj.glb!
	# (s07z_obj.glb baked bounds: X=[-6.5,6.5], Y=[-1.5,0.2], Z=[-10.8,-6.0] -> offset (0, 1.5, 4.4) lands at Y=[0.0,1.7], Z=[-6.4,-1.6])
	mother_cover_pillars.clear()
	if _mother_cover_visual != null and is_instance_valid(_mother_cover_visual):
		_mother_cover_visual.queue_free()
		_mother_cover_visual = null
	if par_node != null:
		var cov_inst := PSZAssetLoader.instantiate_model(SHRINE_COVER_GLB)
		if cov_inst != null:
			_mother_cover_visual = cov_inst
			_mother_cover_visual.name = "TrinityCoverBarrierVisual"
			_mother_cover_visual.position = Vector3(0.0, 1.5, 4.4)
			par_node.add_child(_mother_cover_visual)
		for x_pos in [-4.5, 0.0, 4.5]:
			var pil := Node3D.new()
			pil.name = "TrinityCoverPillar"
			pil.position = Vector3(x_pos, 0.0, -4.0)
			var ring := MeshInstance3D.new()
			var tor := TorusMesh.new()
			tor.inner_radius = 0.85
			tor.outer_radius = 1.08
			var rmat := StandardMaterial3D.new()
			rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			rmat.albedo_color = Color(0.32, 0.92, 1.0, 0.55)
			rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			tor.material = rmat
			ring.mesh = tor
			ring.position = Vector3(0.0, 0.08, 0.0)
			pil.add_child(ring)
			par_node.add_child(pil)
			mother_cover_pillars.append(pil)


func _on_mother_piece_destroyed(_piece: PSZEnemy) -> void:
	var alive := _count_live_mother_pieces()
	# Barrier Break Enrage pulse when any Trinity Piece falls
	_spawn_shockwave_vfx(6.5, Color(0.95, 0.35, 0.95))
	if get_parent() != null and PSZAssetLoader.exists(MOTHER_BR_GLB):
		PSZVFX.spawn_glb_burst(get_parent() as Node3D, position + Vector3(0.0, 1.2, 0.0), MOTHER_BR_GLB, 1.2, 1.6)
	boss_announcement.emit("Trinity Piece Shattered! Barrier Enrage! (%d pieces left)" % alive)
	if target_player != null and is_instance_valid(target_player) and position.distance_to(target_player.position) <= 6.5:
		target_player.take_damage(int(round(float(get_effective_atp()) * 1.15)), "Dark", ata)
	if alive <= 1 and not mother_awakened:
		_awaken_mother_trinity()


func _count_live_mother_pieces() -> int:
	var n := 0
	for pc in mother_pieces:
		if pc != null and is_instance_valid(pc) and not pc._dead and pc.hp > 0:
			n += 1
	return n


func _awaken_mother_trinity() -> void:
	mother_awakened = true
	_phase = 2
	if _mother_kao_a != null and is_instance_valid(_mother_kao_a):
		_mother_kao_a.visible = false
	if _mother_kao_b != null and is_instance_valid(_mother_kao_b):
		_mother_kao_b.visible = true
	if get_parent() != null and PSZAssetLoader.exists(MOTHER_BR_GLB):
		PSZVFX.spawn_glb_burst(get_parent() as Node3D, position + Vector3(0.0, 1.4, 0.0), MOTHER_BR_GLB, 1.4, 1.8)
	boss_announcement.emit("Mother Trinity AWAKENS! Phase 2 Barrier Dissolved!")


func get_octo_edge_suction_cd() -> float:
	return octo_ctrl.get_edge_suction_cd() if octo_ctrl != null else 60.0


func spawn_darkfalz_bits() -> void:
	var par := get_parent()
	if par == null:
		return
	for b in falz_bits:
		if b != null and is_instance_valid(b):
			b.queue_free()
	falz_bits.clear()
	var bit_info := info_dict.duplicate()
	bit_info["id"] = "falz_bit"
	bit_info["name"] = "Falz Orbiting Bit"
	bit_info["is_boss"] = false
	bit_info["hp"] = maxi(40, max_hp / 10)
	bit_info["atp"] = maxi(10, atp / 2)
	bit_info["model_path"] = FALZ_BIT_GLB if PSZAssetLoader.exists(FALZ_BIT_GLB) else ""
	for i in range(4):
		var ang := float(i) * TAU / 4.0
		var bit := PSZEnemy.new()
		bit.name = "FalzOrbitBit_%d" % i
		bit.position = position + Vector3(cos(ang) * 4.2, 0.0, sin(ang) * 4.2)
		par.add_child(bit)
		bit.setup(bit_info, collision, target_player, 1.0)
		bit.set_meta("falz_bit", true)
		bit.damaged.connect(Callable(self, "on_falz_bit_hit").unbind(4))
		falz_bits.append(bit)


func on_falz_bit_hit() -> void:
	# Hit-Recall: striking any orbiting bit immediately releases Player Cage!
	if falz_cage_active:
		falz_cage_active = false
		_falz_cage_timer = 0.0
		if target_player != null and is_instance_valid(target_player):
			target_player.set_restrained(false)
		boss_announcement.emit("Dark Falz Orbiting Bit Hit-Recall! Player Cage Shattered!")


func _cleanup_falz_bits() -> void:
	falz_cage_active = false
	if target_player != null and is_instance_valid(target_player) and target_player.is_restrained:
		target_player.set_restrained(false)
	for b in falz_bits:
		if b != null and is_instance_valid(b) and not b._dead:
			b.apply_damage(999999, Vector3.ZERO)
	falz_bits.clear()


func _physics_process(delta: float) -> void:
	if _dead:
		_dying_timer -= delta
		if _dying_timer <= 0.0:
			queue_free()
		return
	if target_player == null:
		return
	if intro_active:
		if target_player.controls_enabled:
			# Test harnesses sometimes restore player.controls_enabled directly instead of awaiting the SceneTree tween
			end_intro()
		else:
			_intro_timer = maxf(0.0, _intro_timer - delta)
			if _intro_timer <= 0.0:
				end_intro()
			return
	if not target_player.controls_enabled:
		_stillness_timer = 0.0
		_player_last_pos = target_player.position
		_stillness_grace = 1.5
		return

	if _shield_timer > 0.0:
		_shield_timer = maxf(0.0, _shield_timer - delta)

	# 1. Octo Diablo bespoke tick (Mode-0 pit, dive 0->2->14->18->0, Suction, Swallow/EatCancel/Vomit)
	if octo_ctrl != null:
		octo_torn_tentacles = octo_ctrl.torn_count
		if not octo_ctrl.suction_mode.is_empty() or octo_ctrl.swallow_active or octo_ctrl.dive_state != 0 or octo_ctrl.stun_ticks > 0 or octo_ctrl.grab_timer > 0.0:
			octo_ctrl.tick(delta)
			return

	# 2. Reyburn Aerial Flight -> Claw Dive Bomb
	if _airborne_timer > 0.0:
		_airborne_timer = maxf(0.0, _airborne_timer - delta)
		_model_root.position.y = lerpf(_model_root.position.y, 4.4, minf(1.0, delta * 5.0))
		if _airborne_timer <= 0.0:
			_model_root.position.y = 0.0
			var tgt := target_player.position
			var wp := collision.find_nearest_walkable(Vector2(tgt.x, tgt.z)) if collision != null and collision.valid else Vector2(tgt.x, tgt.z)
			position = Vector3(wp.x, 0.0, wp.y)
			_spawn_shockwave_vfx(5.8, Color(1.0, 0.4, 0.1))
			if get_parent() != null and PSZAssetLoader.exists(REYBURN_DMG_GLB):
				PSZVFX.spawn_glb_burst(get_parent() as Node3D, position + Vector3(0.0, 0.1, 0.0), REYBURN_DMG_GLB, 1.8, 0.85)
			if position.distance_to(target_player.position) <= 5.8:
				target_player.take_damage(int(round(float(get_effective_atp()) * 1.55)), "Fire", ata)
			boss_announcement.emit("%s CLAW DIVE IMPACT!" % display_name)
		return

	# 3. Chaos & Mobius: Twin Orbit + Persistent o0c_bsef01 Slow-Holes + 299f Burrow + 60f Telegraphed Stillness Warp-Dive
	if enemy_id == "boss_robot":
		_tick_chaos_mobius_twins(delta)
		_tick_bsef_slow_holes(delta)
		if _burrow_timer > 0.0:
			_burrow_timer = maxf(0.0, _burrow_timer - delta)
			_model_root.visible = false
			if _burrow_timer <= 0.0:
				_model_root.visible = true
				var bp := collision.find_nearest_walkable(Vector2(_burrow_target.x, _burrow_target.z)) if collision != null and collision.valid else Vector2(_burrow_target.x, _burrow_target.z)
				position = Vector3(bp.x, 0.0, bp.y)
				_spawn_shockwave_vfx(5.4, Color(0.25, 0.95, 0.70))
				if position.distance_to(target_player.position) <= 5.4:
					target_player.take_damage(int(round(float(get_effective_atp()) * 0.85)), "", ata, "Slow")
				boss_announcement.emit("%s EMERGES WITH DUAL SLOW-HOLE!" % display_name)
			return
		# Stillness tracker: swinging weapons in place must NOT reset stillness! Only actual relocation or dodge-rolling resets it.
		var player_relocated := target_player.position.distance_to(_player_last_pos) >= 0.75 or target_player._roll_timer > 0.0
		if _stillness_grace > 0.0:
			_stillness_grace = maxf(0.0, _stillness_grace - delta)
			_player_last_pos = target_player.position
			_stillness_timer = 0.0
		elif player_relocated:
			_player_last_pos = target_player.position
			_stillness_timer = 0.0
		else:
			_stillness_timer += delta
			if _stillness_timer >= 1.8 and _telegraph_timer <= 0.0:
				_stillness_timer = 0.0
				chaos_stillness_dives += 1
				_stillness_dive_target = target_player.position
				_pending_move = "Stillness Warp-Dive"
				_telegraph_timer = 0.85
				_play_clip("clip_attack")
				_spawn_stillness_warning_ring(_stillness_dive_target)
				boss_announcement.emit("Stillness Punish! Chaos & Mobius locks on — MOVE!")
				return

	# 4. Humilias Knockdown Recovery + Active Floor Hazard Ticks
	if enemy_id == "boss_robot_cmb":
		if _floor_hazard_timer > 0.0:
			_floor_hazard_timer = maxf(0.0, _floor_hazard_timer - delta)
			_floor_warn_timer = maxf(0.0, _floor_warn_timer - delta)
			_tick_humilias_floor_panels(delta)
			if _floor_hazard_timer <= 0.0:
				humilias_floor_mode = 0
				_clear_humilias_floor_tiles()
		if _humilias_kd_timer > 0.0:
			_humilias_kd_timer = maxf(0.0, _humilias_kd_timer - delta)
			_model_root.rotation.x = lerpf(_model_root.rotation.x, 0.45, minf(1.0, delta * 10.0))
			if _humilias_kd_timer <= 0.0:
				_model_root.rotation.x = 0.0
			return

	# 5. Dark Falz <50% Swim Toggle + Bit Cage & Orbiting Bits
	if enemy_id == "boss_darkfalz":
		if _falz_swim_timer > 0.0:
			_falz_swim_timer = maxf(0.0, _falz_swim_timer - delta)
			_model_root.position.y = lerpf(_model_root.position.y, -2.2, minf(1.0, delta * 10.0))
			var np := position + _falz_swim_dir * (move_speed * 2.2) * delta
			position = collision.resolve_move(position, np) if collision != null else np
			if _falz_swim_timer <= 0.0:
				falz_swimming = false
				_model_root.position.y = 0.0
				_spawn_shockwave_vfx(5.8, Color(0.7, 0.25, 1.0))
				if get_parent() != null and PSZAssetLoader.exists(FALZ_SPREAD_GLB):
					PSZVFX.spawn_glb_burst(get_parent() as Node3D, position + Vector3(0.0, 0.6, 0.0), FALZ_SPREAD_GLB, 1.2, 1.5)
				if position.distance_to(target_player.position) <= 5.8:
					target_player.take_damage(int(round(float(get_effective_atp()) * 1.40)), "Dark", ata)
			return
		_tick_falz_bits(delta)

	# 6. Phase transitions & Boss-specific camping pressure
	if enemy_id == "boss_dragon":
		if reyburn_cum_dmg >= int(round(float(max_hp) * 0.20)):
			reyburn_state_flags |= 0x40
			if not reyburn_rage:
				reyburn_rage = true
	if _phase == 1 and hp <= max_hp / 2:
		_phase = 2
		move_speed *= 1.25
		boss_announcement.emit("%s ENRAGED! (Phase 2)" % display_name.to_upper())
		if enemy_id == "boss_mother" and not mother_awakened:
			_awaken_mother_trinity()
		elif enemy_id == "boss_darkfalz" and falz_bits.is_empty():
			spawn_darkfalz_bits()

	if _telegraph_timer > 0.0:
		_telegraph_timer = maxf(0.0, _telegraph_timer - delta)
		_model_root.scale = Vector3.ONE * (1.0 + sin(_telegraph_timer * 24.0) * 0.09)
		if _telegraph_timer <= 0.0:
			_model_root.scale = Vector3.ONE
			if _stillness_ring_node != null and is_instance_valid(_stillness_ring_node):
				_stillness_ring_node.queue_free()
				_stillness_ring_node = null
			_execute_special_move(_pending_move)
			_pending_move = ""
		return

	# Retail anti-camping reaction counters: punish stationary melee whacking!
	var camp_move := _check_anti_camp_trigger(delta)
	if not camp_move.is_empty():
		_pending_move = camp_move
		_telegraph_timer = 0.70
		_special_cd = _next_special_cooldown()
		_play_clip("clip_attack")
		boss_announcement.emit("%s counters: %s!" % [display_name, _pending_move])
		return

	_special_cd = maxf(0.0, _special_cd - delta)
	if _special_cd <= 0.0:
		_special_cd = _next_special_cooldown()
		_pending_move = _pick_boss_move()
		_telegraph_timer = 1.05 if (_pending_move == "Judgment Laser") else 0.75
		_play_clip("clip_attack")
		boss_announcement.emit("%s prepares %s!" % [display_name, _pending_move])
		return

	if octo_ctrl != null:
		octo_ctrl.tick(delta)
	else:
		super._physics_process(delta)


func _next_special_cooldown() -> float:
	var high_phase := (_phase >= 2) or (enemy_id == "boss_dragon" and (reyburn_state_flags & 0x40) != 0)
	match enemy_id:
		"boss_dragon":
			return 2.0 if high_phase else 2.6
		"boss_octopus":
			return 2.0 if high_phase else 2.5
		"boss_robot":
			return 2.2 if high_phase else 2.8
		"boss_robot_cmb":
			return 2.0 if high_phase else 2.5
		"boss_mother":
			return 2.0 if high_phase else 2.5
		"boss_mother_piece":
			return 3.0
		"boss_darkfalz":
			return 1.9 if high_phase else 2.4
		_:
			return 2.6 if high_phase else 3.2


func _check_anti_camp_trigger(delta: float) -> String:
	if target_player == null or not target_player.controls_enabled or enemy_id == "boss_octopus":
		_close_camp_timer = 0.0
		_rear_camp_timer = 0.0
		return ""
	var dist := Vector2(target_player.position.x - position.x, target_player.position.z - position.z).length()
	if enemy_id == "boss_dragon":
		if dist <= 6.2 and _is_player_in_rear_60deg():
			_rear_camp_timer += delta
			if _rear_camp_timer >= 0.85:
				_rear_camp_timer = 0.0
				reyburn_state_flags |= 0x04
				return "Tail Spin"
		else:
			_rear_camp_timer = maxf(0.0, _rear_camp_timer - delta)
		if dist <= hit_radius + 2.4:
			_close_camp_timer += delta
			if _close_camp_timer >= 1.50:
				_close_camp_timer = 0.0
				if not reyburn_horn_broken and randf() < 0.5:
					reyburn_state_flags |= 0x01
					return "Dragon Bite"
				return "Wing Wind Push" if (reyburn_state_flags & 0x40) != 0 else "Tail Spin"
		else:
			_close_camp_timer = maxf(0.0, _close_camp_timer - delta)
		return ""
	# Chaos & Mobius already has _stillness_timer Warp-Dive; don't preempt it during stillness tests!
	if enemy_id == "boss_robot":
		return ""
	var camp_r := hit_radius + 2.4
	if dist <= camp_r:
		_close_camp_timer += delta
		var thresh := 1.55
		if _close_camp_timer >= thresh:
			_close_camp_timer = 0.0
			match enemy_id:
				"boss_robot_cmb":
					return "Sword Sweep" if randf() < 0.65 else "Drill Charge"
				"boss_mother":
					return "Dark Pulse"
				"boss_darkfalz":
					return "Diffusion Black Hole" if randf() < 0.5 else "Dark Laser Sweep"
	else:
		_close_camp_timer = maxf(0.0, _close_camp_timer - delta)
	return ""


func _tick_humilias_floor_panels(_delta: float) -> void:
	if target_player == null or _floor_active_panels.is_empty() or _floor_warn_timer > 0.0:
		return
	for fp in _floor_active_panels:
		var pos: Vector3 = fp["pos"]
		if Vector2(target_player.position.x - pos.x, target_player.position.z - pos.z).length() <= 4.6 and not bool(fp.get("triggered", false)):
			fp["triggered"] = true
			var kind := str(fp.get("kind", "red"))
			match kind:
				"red", "lazer":
					target_player.take_damage(int(round(float(get_effective_atp()) * 0.90)), "Fire", ata)
				"orange":
					target_player.apply_status_effect("Confuse", 4.5)
				"yellow":
					target_player.apply_status_effect("Paralyze", 2.0)
				"blue":
					target_player.apply_status_effect("Freeze", 2.0)


func _clear_humilias_floor_tiles() -> void:
	_floor_active_panels.clear()
	_floor_warn_timer = 0.0
	if _floor_tiles_root != null and is_instance_valid(_floor_tiles_root):
		for c in _floor_tiles_root.get_children():
			c.queue_free()


func _tick_chaos_mobius_twins(delta: float) -> void:
	_twin_orbit_phase += delta * (1.65 if _phase >= 2 else 1.15)
	var sep := 2.45 + sin(_twin_orbit_phase * 0.7) * 0.45
	if _chaos_actor != null and is_instance_valid(_chaos_actor):
		_chaos_actor.position = Vector3(-cos(_twin_orbit_phase) * sep, 0.25 + sin(_twin_orbit_phase * 2.0) * 0.22, -sin(_twin_orbit_phase) * 0.9)
		_chaos_actor.rotation.y = sin(_twin_orbit_phase) * 0.28
	if _mobius_actor != null and is_instance_valid(_mobius_actor):
		_mobius_actor.position = Vector3(cos(_twin_orbit_phase) * sep, 0.25 + cos(_twin_orbit_phase * 2.0) * 0.22, sin(_twin_orbit_phase) * 0.9)
		_mobius_actor.rotation.y = -sin(_twin_orbit_phase) * 0.28


func _tick_bsef_slow_holes(delta: float) -> void:
	for h in _bsef_holes.duplicate():
		h["life"] = float(h.get("life", 0.0)) - delta
		var pos: Vector3 = h.get("pos", Vector3.ZERO)
		if float(h["life"]) <= 0.0:
			var nd = h.get("node", null)
			if nd is Node3D and is_instance_valid(nd):
				(nd as Node3D).queue_free()
			_bsef_holes.erase(h)
			continue
		if target_player != null and is_instance_valid(target_player) and target_player.controls_enabled and not bool(h.get("hit", false)):
			if Vector2(target_player.position.x - pos.x, target_player.position.z - pos.z).length() <= 2.6:
				h["hit"] = true
				target_player.take_damage(int(round(float(get_effective_atp()) * 0.30)), "Dark", ata, "Slow")


func _clear_bsef_slow_holes() -> void:
	for h in _bsef_holes:
		var nd = h.get("node", null)
		if nd is Node3D and is_instance_valid(nd):
			(nd as Node3D).queue_free()
	_bsef_holes.clear()
	if _stillness_ring_node != null and is_instance_valid(_stillness_ring_node):
		_stillness_ring_node.queue_free()
		_stillness_ring_node = null


func _spawn_stillness_warning_ring(tgt_pos: Vector3) -> void:
	_spawn_shockwave_vfx(3.8, Color(0.95, 0.85, 0.25))
	var par := get_parent() as Node3D
	if par == null:
		return
	if _stillness_ring_node != null and is_instance_valid(_stillness_ring_node):
		_stillness_ring_node.queue_free()
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 2.8
	tor.outer_radius = 3.6
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.85, 0.22, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tor.material = mat
	ring.mesh = tor
	ring.position = Vector3(tgt_pos.x, 0.14, tgt_pos.z)
	par.add_child(ring)
	_stillness_ring_node = ring


func _tick_falz_bits(delta: float) -> void:
	if falz_cage_active:
		_falz_cage_timer = maxf(0.0, _falz_cage_timer - delta)
		if target_player.restraint_struggle_hits >= 4 or _falz_cage_timer <= 0.0:
			falz_cage_active = false
			target_player.set_restrained(false)
			return
	var live_idx := 0
	for i in range(falz_bits.size()):
		var bit: PSZEnemy = falz_bits[i]
		if bit == null or not is_instance_valid(bit) or bit._dead:
			continue
		var t := float(Time.get_ticks_msec()) * 0.002 + float(live_idx) * TAU / 4.0
		if falz_cage_active and target_player != null:
			bit.position = target_player.position + Vector3(cos(t) * 1.4, 0.8, sin(t) * 1.4)
		else:
			bit.position = position + Vector3(cos(t) * 4.5, 0.8, sin(t) * 4.5)
		live_idx += 1


func _is_player_in_rear_60deg() -> bool:
	if target_player == null:
		return false
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	var to_p := target_player.position - position
	to_p.y = 0.0
	if fwd.length() < 0.05 or to_p.length() < 0.05:
		return false
	# Cosine of 150 deg (rear 60 deg cone = within 30 deg of -fwd) is -cos(30 deg) = -0.866
	return fwd.normalized().dot(to_p.normalized()) <= -0.866


func _pick_boss_move() -> String:
	var kit: Array[String]
	match enemy_id:
		"boss_dragon":
			if _is_player_in_rear_60deg():
				reyburn_state_flags |= 0x04
				return "Tail Spin"
			kit = ["Flame Breath", "Tail Spin"]
			if not reyburn_horn_broken:
				kit.append("Dragon Bite")
			if reyburn_rage or (reyburn_state_flags & 0x40) != 0 or _phase >= 2:
				reyburn_state_flags |= 0x40
				kit.append_array(["Sky Dive Bomb", "Center Flame Breath", "Wing Wind Push"])
		"boss_octopus":
			if octo_ctrl != null:
				return octo_ctrl.pick_move()
			kit = ["Ink Spout", "Center Suction", "Long Tentacle Grab", "Tentacle Spin"]
		"boss_robot":
			kit = ["Dual Boost Charge", "Slow-Hole Burrow", "Homing Missile Volley", "Spin Cyclone"]
		"boss_robot_cmb":
			kit = ["Freeze Gun", "Slow Gun", "Sword Sweep", "Drill Charge", "Floor Hazard Protocol"]
		"boss_mother":
			kit = ["Trinity Satellite Volley", "Dark Pulse", "Astral Nova"]
			if mother_awakened or _phase >= 2:
				kit.append("Judgment Laser")
		"boss_mother_piece":
			kit = ["Piece Orbit Slash", "Resonance Bolt"]
		"boss_darkfalz":
			kit = ["Dark Laser Sweep", "Diffusion Black Hole", "Grants Pillars", "Outer Orb Ring", "Orbiting Bit Cage"]
			if _phase >= 2:
				kit.append("Abyssal Swim")
		"mother":
			kit = ["Tracking Orbital Strike", "Sword Sweep", "Suppressing Fire", "Heaven's Triple Burst"]
		"mother_sword":
			kit = ["Blade Rush", "Over End Slash", "Tracking Orbital Strike"]
		"mother_gun":
			kit = ["Homing Missile Volley", "Piercing Laser", "Tracking Orbital Strike"]
		"mother_tech":
			kit = ["Grants Pillars", "Megid Wave", "Tracking Orbital Strike"]
		_:
			kit = ["Boss Cleave", "Shockwave Nova"]
	return kit[randi() % kit.size()]


static func _point_to_segment_dist_xz(p: Vector3, a: Vector3, b: Vector3) -> float:
	var pa := Vector2(p.x - a.x, p.z - a.z)
	var ba := Vector2(b.x - a.x, b.z - a.z)
	var len2 := ba.length_squared()
	if len2 < 0.0001:
		return pa.length()
	var t := clampf(pa.dot(ba) / len2, 0.0, 1.0)
	return (pa - ba * t).length()


func _execute_special_move(move_name: String) -> void:
	if target_player == null:
		return
	if octo_ctrl != null:
		octo_ctrl.execute_move(move_name)
		return

	var par := get_parent() as Node3D
	var eff_atp := get_effective_atp()
	var boss_wr: WeakRef = weakref(self)
	var p_ref := target_player
	var b_ata := ata

	match move_name:
		"Sky Dive Bomb":
			reyburn_state_flags |= 0x80
			play_named_clip("z_001_fly", true, 1.15)
			_airborne_timer = 1.60
			boss_announcement.emit("%s takes flight! Keep moving!" % display_name)
		"Wing Wind Push":
			play_named_clip("z_001_atkwg", true, 1.15)
			var away := (target_player.position - position)
			away.y = 0.0
			var wpush := away.normalized() if away.length() > 0.1 else Vector3.BACK
			target_player.apply_external_pull(wpush * 5.8)
			_spawn_shockwave_vfx(8.0, Color(0.85, 0.92, 1.0))
			if away.length() <= 8.0:
				target_player.take_damage(int(round(float(eff_atp) * 0.95)), "", ata)
			boss_announcement.emit("%s unleashes Wing Wind Push!" % display_name)
		"Dragon Bite":
			reyburn_state_flags |= 0x01
			play_named_clip("z_001_atkh1", true, 1.15)
			if position.distance_to(target_player.position) <= hit_radius + 3.8:
				var bite_away := target_player.position - position
				bite_away.y = 0.0
				target_player.apply_external_pull((bite_away.normalized() if bite_away.length() > 0.1 else Vector3.FORWARD) * 3.2)
				target_player.take_damage(int(round(float(eff_atp) * 1.35)), "", ata)
			_spawn_shockwave_vfx(4.4, Color(1.0, 0.35, 0.15))
		"Tail Spin":
			reyburn_state_flags |= 0x04
			play_named_clip("z_001_atkrl", true, 1.15)
			_spawn_shockwave_vfx(6.2, Color(1.0, 0.50, 0.18))
			if position.distance_to(target_player.position) <= 6.2:
				var tail_away := target_player.position - position
				tail_away.y = 0.0
				target_player.apply_external_pull((tail_away.normalized() if tail_away.length() > 0.1 else Vector3.BACK) * 4.2)
				target_player.take_damage(int(round(float(eff_atp) * 1.30)), "", ata)
		"Stillness Warp-Dive":
			play_named_clip("z003_atk_dl_lp", true, 1.15)
			var dp := collision.find_nearest_walkable(Vector2(_stillness_dive_target.x, _stillness_dive_target.z)) if collision != null and collision.valid else Vector2(_stillness_dive_target.x, _stillness_dive_target.z)
			position = Vector3(dp.x, 0.0, dp.y)
			_spawn_shockwave_vfx(4.2, Color(0.95, 0.85, 0.25))
			if position.distance_to(target_player.position) <= 4.0:
				var dp_away := target_player.position - position
				dp_away.y = 0.0
				target_player.apply_external_pull((dp_away.normalized() if dp_away.length() > 0.1 else Vector3.BACK) * 3.0)
				target_player.take_damage(int(round(float(eff_atp) * 0.85)), "", ata)
		"Dual Boost Charge", "Spin Cyclone":
			play_named_clip("z003_atk_dl_lp", true, 1.15)
			var cdir := target_player.position - position
			cdir.y = 0.0
			if cdir.length() > 1.2:
				var cstep := position + cdir.normalized() * minf(7.0, cdir.length())
				var cwp := collision.find_nearest_walkable(Vector2(cstep.x, cstep.z)) if collision != null and collision.valid else Vector2(cstep.x, cstep.z)
				position = Vector3(cwp.x, 0.0, cwp.y)
			_spawn_shockwave_vfx(4.8, Color(0.35, 0.82, 1.0))
			if position.distance_to(target_player.position) <= 4.8:
				var ca := target_player.position - position
				ca.y = 0.0
				target_player.apply_external_pull((ca.normalized() if ca.length() > 0.1 else Vector3.BACK) * 3.5)
				target_player.take_damage(int(round(float(eff_atp) * (0.95 if _phase == 2 else 0.80))), "", ata)
		"Slow-Hole Burrow":
			_burrow_timer = 1.85
			_burrow_target = target_player.position
			_spawn_bsef_slow_holes()
			boss_announcement.emit("%s BURROWS! Dual o0c_bsef01 Slow-Holes active!" % display_name)
		"Freeze Gun":
			play_named_clip("z003_atk_gl_at", true, 1.15)
			_fire_gun_spread(Color(0.35, 0.85, 1.0), "Ice", "Freeze", 0.95)
		"Slow Gun":
			play_named_clip("z003_atk_gr_at", true, 1.15)
			_fire_gun_spread(Color(0.85, 0.55, 1.0), "Dark", "Slow", 0.95)
		"Drill Charge":
			play_named_clip("z003_atk_dl_at", true, 1.15)
			var dir := (target_player.position - position)
			dir.y = 0.0
			if dir.length() > 0.1:
				var end_p := position + dir.normalized() * 7.5
				var wp := collision.find_nearest_walkable(Vector2(end_p.x, end_p.z)) if collision != null and collision.valid else Vector2(end_p.x, end_p.z)
				position = Vector3(wp.x, 0.0, wp.y)
			_spawn_shockwave_vfx(4.8, Color(0.95, 0.65, 0.25))
			if position.distance_to(target_player.position) <= 4.8:
				target_player.take_damage(int(round(float(eff_atp) * 1.45)), "", ata)
		"Floor Hazard Protocol":
			play_named_clip("z003_atk_dr_at", true, 1.15)
			_activate_humilias_floor_protocol()
		"Sword Sweep":
			play_named_clip("z003_atk_sw_at" if enemy_id == "boss_robot_cmb" else "b072_atk_sa_a", true, 1.15)
			var to_p := target_player.position - position
			to_p.y = 0.0
			var d_sw := to_p.length()
			var fwd := -global_transform.basis.z
			fwd.y = 0.0
			var fdir := fwd.normalized() if fwd.length() > 0.05 else Vector3.FORWARD
			_spawn_shockwave_vfx(5.4, Color(0.45, 0.82, 1.0) if enemy_id == "boss_robot_cmb" else Color(1.0, 0.82, 0.35))
			if par != null:
				PSZVFX.spawn_glb_burst(par, position + fdir * 2.0 + Vector3(0.0, 0.9, 0.0), PSZVFX.FX_PA_SWR, 0.45, 1.5, 2.8, true, rotation.y)
			if d_sw <= 5.4 and (d_sw < 1.2 or fdir.dot(to_p.normalized()) >= 0.15):
				target_player.apply_external_pull((to_p.normalized() if d_sw > 0.1 else fdir) * 3.0)
				target_player.take_damage(int(round(float(eff_atp) * 1.35)), "Ice" if enemy_id == "boss_robot_cmb" else "", ata)
		"Piece Orbit Slash":
			play_named_clip("z_004_kmatkcs", true, 1.2)
			var dvec := target_player.position - position
			dvec.y = 0.0
			if dvec.length() > 1.8:
				var rush_p := position + dvec.normalized() * minf(4.2, dvec.length() - 1.2)
				var rwp := collision.find_nearest_walkable(Vector2(rush_p.x, rush_p.z)) if collision != null and collision.valid else Vector2(rush_p.x, rush_p.z)
				position = Vector3(rwp.x, 0.0, rwp.y)
			_spawn_shockwave_vfx(3.8, Color(0.75, 0.25, 0.95))
			if par != null and PSZAssetLoader.exists(MOTHER_BR_GLB):
				PSZVFX.spawn_glb_burst(par, position + Vector3(0.0, 0.9, 0.0), MOTHER_BR_GLB, 0.55, 1.2)
			if position.distance_to(target_player.position) <= hit_radius + 3.2:
				target_player.take_damage(int(round(float(eff_atp) * 1.20)), "Dark", ata)
		"Resonance Bolt":
			play_named_clip("z_004_kmatkhm1", true, 1.15)
			for off_x in [-0.9, 0.9]:
				var aim := p_ref.position + Vector3(off_x, 0.0, 0.0)
				PSZVFX.spawn_projectile(par, position + Vector3(0.0, 1.1, 0.0), aim, Color(0.85, 0.35, 1.0), func():
					var b: PSZBoss = boss_wr.get_ref() as PSZBoss
					if b != null and not b._dead and is_instance_valid(p_ref) and p_ref.position.distance_to(aim) < 2.2:
						p_ref.take_damage(int(round(float(eff_atp) * 1.05)), "Dark", b_ata, "Slow")
				)
		"Dark Pulse":
			play_named_clip("z_004_cmbst", true, 1.15)
			_spawn_shockwave_vfx(6.8, Color(0.68, 0.22, 0.95))
			if par != null and PSZAssetLoader.exists(MOTHER_BR_GLB):
				PSZVFX.spawn_glb_burst(par, position + Vector3(0.0, 1.0, 0.0), MOTHER_BR_GLB, 0.95, 1.8)
			var away_m := target_player.position - position
			away_m.y = 0.0
			if away_m.length() <= 6.8:
				target_player.apply_external_pull((away_m.normalized() if away_m.length() > 0.1 else Vector3.BACK) * 3.8)
				target_player.take_damage(int(round(float(eff_atp) * 1.25)), "Dark", ata)
		"Astral Nova":
			play_named_clip("z_004_hedb", true, 1.15)
			if par != null and PSZAssetLoader.exists(MOTHER_KAZE_GLB):
				PSZVFX.spawn_glb_burst(par, position + Vector3(0.0, 1.2, 0.0), MOTHER_KAZE_GLB, 0.85, 1.6)
			for k in range(8):
				var ang := float(k) * TAU / 8.0
				var aim := position + Vector3(cos(ang) * 9.5, 0.0, sin(ang) * 9.5)
				PSZVFX.spawn_projectile(par, position + Vector3(0.0, 1.2, 0.0), aim, Color(1.0, 0.85, 0.35), func():
					var b: PSZBoss = boss_wr.get_ref() as PSZBoss
					if b != null and not b._dead and is_instance_valid(p_ref) and p_ref.position.distance_to(aim) < 2.2:
						p_ref.take_damage(int(round(float(eff_atp) * 1.10)), "Light", b_ata)
				)
			var aim_offsets: Array[Vector3] = [Vector3.ZERO, Vector3(1.8, 0.0, -1.2)]
			for aim_off in aim_offsets:
				var p_aim: Vector3 = p_ref.position + aim_off
				PSZVFX.spawn_projectile(par, position + Vector3(0.0, 1.2, 0.0), p_aim, Color(1.0, 0.85, 0.35), func():
					var b: PSZBoss = boss_wr.get_ref() as PSZBoss
					if b != null and not b._dead and is_instance_valid(p_ref) and p_ref.position.distance_to(p_aim) < 2.2:
						p_ref.take_damage(int(round(float(eff_atp) * 1.05)), "Light", b_ata)
				)
		"Judgment Laser":
			play_named_clip("z_004_laser", true, 1.1)
			if _is_player_behind_cover_pillar():
				boss_announcement.emit("North Cover Pillar shielded you from Judgment Laser!")
				PSZVFX.spawn_damage_number(par, target_player.position, "GUARDED", Color(0.45, 0.95, 1.0))
			else:
				_spawn_shockwave_vfx(16.0, Color(1.0, 0.92, 0.35))
				if par != null and PSZAssetLoader.exists(MOTHER_KAZE_GLB):
					PSZVFX.spawn_glb_burst(par, position + Vector3(0.0, 1.4, 0.0), MOTHER_KAZE_GLB, 1.2, 2.0)
				target_player.take_damage(int(round(float(eff_atp) * 1.75)), "Light", ata)
		"Abyssal Swim":
			play_named_clip("z_005_swm", true, 1.15)
			falz_swimming = true
			_falz_swim_timer = 1.40
			var sd := (target_player.position - position)
			sd.y = 0.0
			_falz_swim_dir = sd.normalized() if sd.length() > 0.1 else Vector3.FORWARD
			boss_announcement.emit("%s SWIMS beneath the arena!" % display_name)
		"Dark Laser Sweep":
			play_named_clip("z_005_nagi", true, 1.15)
			var beam_dir := target_player.position - position
			beam_dir.y = 0.0
			var bdn := beam_dir.normalized() if beam_dir.length() > 0.1 else Vector3.FORWARD
			var beam_end := position + bdn * 16.0
			if par != null and PSZAssetLoader.exists(FALZ_EMIT_GLB):
				PSZVFX.spawn_glb_burst(par, position + Vector3(0.0, 1.1, 0.0), FALZ_EMIT_GLB, 1.1, 1.7)
			if par != null and PSZAssetLoader.exists(FALZ_SPREAD_GLB):
				PSZVFX.spawn_glb_burst(par, position + bdn * 4.5 + Vector3(0.0, 0.8, 0.0), FALZ_SPREAD_GLB, 0.95, 1.5)
			_spawn_shockwave_vfx(6.5, Color(0.72, 0.25, 1.0))
			if _point_to_segment_dist_xz(target_player.position, position, beam_end) <= 2.8:
				target_player.apply_external_pull(bdn * 3.4)
				target_player.take_damage(int(round(float(eff_atp) * 1.50)), "Dark", ata)
		"Diffusion Black Hole":
			play_named_clip("z_005_diffusn", true, 1.1)
			var pull := (position - target_player.position)
			pull.y = 0.0
			target_player.apply_external_pull((pull.normalized() if pull.length() > 0.1 else Vector3.FORWARD) * 4.6)
			if PSZAssetLoader.exists(FALZ_BHOLE_GLB):
				PSZVFX.spawn_glb_burst(par, position + Vector3(0.0, 0.5, 0.0), FALZ_BHOLE_GLB, 1.4, 2.2)
			for k in range(12):
				var ang := float(k) * TAU / 12.0
				var aim := position + Vector3(cos(ang) * 9.0, 0.0, sin(ang) * 9.0) if k > 1 else (p_ref.position + Vector3(float(k) * 1.4 - 0.7, 0.0, 0.0))
				PSZVFX.spawn_projectile(par, position + Vector3(0.0, 1.2, 0.0), aim, Color(0.75, 0.25, 1.0), func():
					var b: PSZBoss = boss_wr.get_ref() as PSZBoss
					if b != null and not b._dead and is_instance_valid(p_ref) and p_ref.position.distance_to(aim) < 2.4:
						p_ref.take_damage(int(round(float(eff_atp) * 0.95)), "Dark", b_ata)
				)
		"Grants Pillars":
			play_named_clip("z_005_radiate" if enemy_id == "boss_darkfalz" else "b072_tec_a", true, 1.15)
			for aim in [target_player.position, target_player.position + Vector3(2.8, 0.0, -1.8)]:
				if par != null:
					PSZVFX.spawn_grants_pillar(par, aim, false)
				_spawn_shockwave_vfx(3.4, Color(1.0, 0.92, 0.35))
				if target_player.position.distance_to(aim) < 3.2:
					target_player.take_damage(int(round(float(eff_atp) * 1.20)), "Light", ata)
		"Outer Orb Ring":
			play_named_clip("z_005_radlp", true, 1.15)
			if par != null and PSZAssetLoader.exists(FALZ_EMIT_GLB):
				PSZVFX.spawn_glb_burst(par, position + Vector3(0.0, 1.0, 0.0), FALZ_EMIT_GLB, 1.0, 1.5)
			for k in range(8):
				var ang := float(k) * TAU / 8.0
				var aim := position + Vector3(cos(ang) * 10.5, 0.0, sin(ang) * 10.5)
				PSZVFX.spawn_projectile(par, position + Vector3(0.0, 1.0, 0.0), aim, Color(0.85, 0.30, 1.0), func():
					var b: PSZBoss = boss_wr.get_ref() as PSZBoss
					if b != null and not b._dead and is_instance_valid(p_ref) and p_ref.position.distance_to(aim) < 2.2:
						p_ref.take_damage(int(round(float(eff_atp) * 0.90)), "Dark", b_ata)
				)
		"Orbiting Bit Cage":
			play_named_clip("z_005_bhsht", true, 1.15)
			if falz_bits.is_empty():
				spawn_darkfalz_bits()
			falz_cage_active = true
			_falz_cage_timer = 2.4
			target_player.set_restrained(true, target_player.position)
			boss_announcement.emit("Dark Falz ORBITING BIT CAGE! Strike a Bit for Hit-Recall!")
		"Tracking Orbital Strike":
			play_named_clip("b072_tec_t_st", true, 1.15)
			var lock_p := target_player.position
			_spawn_shockwave_vfx(4.0, Color(0.45, 0.90, 1.0))
			if target_player.position.distance_to(lock_p) < 3.6:
				target_player.take_damage(int(round(float(eff_atp) * 1.35)), "Light", ata)
		"Suppressing Fire":
			play_named_clip("b072_atk_gu_a_lp", true, 1.2)
			for k in range(-2, 3):
				var spr := (p_ref.position - position).rotated(Vector3.UP, float(k) * 0.18)
				var aim := position + spr
				PSZVFX.spawn_projectile(par, position + Vector3(0.0, 1.2, 0.0), aim, Color(1.0, 0.72, 0.25), func():
					var b: PSZBoss = boss_wr.get_ref() as PSZBoss
					if b != null and not b._dead and is_instance_valid(p_ref) and p_ref.position.distance_to(aim) < 2.2:
						p_ref.take_damage(int(round(float(eff_atp) * 0.80)), "", b_ata)
				)
		"Blade Rush":
			play_named_clip("b072_atk_sa_s", true, 1.2)
			var bdir := target_player.position - position
			bdir.y = 0.0
			if bdir.length() > 0.1:
				var end_p := position + bdir.normalized() * 6.5
				var wp := collision.find_nearest_walkable(Vector2(end_p.x, end_p.z)) if collision != null and collision.valid else Vector2(end_p.x, end_p.z)
				position = Vector3(wp.x, 0.0, wp.y)
			_spawn_shockwave_vfx(4.4, Color(0.55, 0.85, 1.0))
			if position.distance_to(target_player.position) <= 4.4:
				target_player.take_damage(int(round(float(eff_atp) * 1.35)), "", ata)
		"Over End Slash":
			play_named_clip("b072_atk_sb_s", true, 1.15)
			var to_p := target_player.position - position
			to_p.y = 0.0
			var d_oe := to_p.length()
			var fwd := -global_transform.basis.z
			fwd.y = 0.0
			var fdir := fwd.normalized() if fwd.length() > 0.05 else Vector3.FORWARD
			_spawn_shockwave_vfx(5.8, Color(1.0, 0.88, 0.35))
			if d_oe <= 5.8 and (d_oe < 1.2 or fdir.dot(to_p.normalized()) >= 0.0):
				target_player.take_damage(int(round(float(eff_atp) * 1.55)), "Light", ata)
		"Piercing Laser":
			play_named_clip("b072_atk_gu_g_lp", true, 1.15)
			var ldir := p_ref.position - position
			ldir.y = 0.0
			var ldn := ldir.normalized() if ldir.length() > 0.1 else Vector3.FORWARD
			var beam_end := position + ldn * 14.0
			PSZVFX.spawn_projectile(par, position + Vector3(0.0, 1.2, 0.0), beam_end, Color(0.35, 0.92, 1.0), Callable())
			if _point_to_segment_dist_xz(p_ref.position, position, beam_end) <= 2.0:
				p_ref.take_damage(int(round(float(eff_atp) * 1.40)), "Light", ata)
		"Megid Wave":
			play_named_clip("b072_tec_a", true, 1.15)
			for k in range(-1, 2):
				var spr := (p_ref.position - position).rotated(Vector3.UP, float(k) * 0.24)
				var aim := position + spr
				PSZVFX.spawn_projectile(par, position + Vector3(0.0, 1.1, 0.0), aim, Color(0.68, 0.25, 0.98), func():
					var b: PSZBoss = boss_wr.get_ref() as PSZBoss
					if b != null and not b._dead and is_instance_valid(p_ref) and p_ref.position.distance_to(aim) < 2.3:
						p_ref.take_damage(int(round(float(eff_atp) * 1.20)), "Dark", b_ata, "Poison")
				, PSZVFX.get_tech_primary_fx("tech_megid", "Dark"))
		"Heaven's Triple Burst":
			play_named_clip("b072_tec_t_lp", true, 1.15)
			_fire_gun_spread(Color(1.0, 0.85, 0.35), "Light", "", 1.30)
		"Flame Breath", "Center Flame Breath", "Homing Missile Volley", "Trinity Satellite Volley", "Dark Orb Barrage":
			if "Flame" in move_name:
				play_named_clip("z_001_brs1", true, 1.15)
			elif move_name == "Homing Missile Volley" and enemy_id == "mother_gun":
				play_named_clip("b072_atk_gu_g_st", true, 1.15)
			elif move_name == "Trinity Satellite Volley":
				play_named_clip("z_004_cmblp", true, 1.15)
			var col := Color(1.0, 0.4, 0.15) if "Flame" in move_name else (Color(0.7, 0.25, 1.0) if "Dark" in move_name else Color(0.3, 0.8, 1.0))
			_fire_gun_spread(col, "Fire" if "Flame" in move_name else "", "", 0.90)
		_:
			var dist := position.distance_to(target_player.position)
			var aoe_radius := 5.6 if _phase == 2 else 4.6
			_spawn_shockwave_vfx(aoe_radius, Color(1.0, 0.35, 0.2))
			if dist <= aoe_radius:
				target_player.take_damage(int(round(float(eff_atp) * (1.45 if _phase == 2 else 1.25))), "", ata)


func _fire_gun_spread(col: Color, elem: String, status_eff: String, mult: float) -> void:
	var par := get_parent() as Node3D
	var dmg_v := int(round(float(get_effective_atp()) * mult))
	var boss_wr: WeakRef = weakref(self)
	var p_ref := target_player
	var b_ata := ata
	for k in range(-1, 2):
		var aim_pos := p_ref.position + Vector3(float(k) * 1.5, 0.0, 0.0)
		PSZVFX.spawn_projectile(par, position + Vector3(0.0, 1.2, 0.0), aim_pos, col, func():
			var b: PSZBoss = boss_wr.get_ref() as PSZBoss
			if b != null and not b._dead and is_instance_valid(p_ref) and p_ref.position.distance_to(aim_pos) < 2.2:
				p_ref.take_damage(dmg_v, elem, b_ata, status_eff)
		)


func _spawn_bsef_slow_holes() -> void:
	var par := get_parent() as Node3D
	if par == null:
		return
	for off in [Vector3.ZERO, Vector3(4.2, 0.08, 0.0)]:
		var wp := collision.find_nearest_walkable(Vector2(target_player.position.x + off.x, target_player.position.z)) if collision != null and collision.valid else Vector2(target_player.position.x + off.x, target_player.position.z)
		var pos := Vector3(wp.x, 0.08, wp.y)
		var h_node := PSZAssetLoader.instantiate_model(BSEF_GLB)
		if h_node != null:
			h_node.name = "SlowHole"
			h_node.position = pos
			par.add_child(h_node)
		var hit_now := false
		if target_player.position.distance_to(pos) <= 2.8:
			hit_now = true
			target_player.take_damage(int(round(float(get_effective_atp()) * 0.30)), "Dark", ata, "Slow")
		_bsef_holes.append({"pos": pos, "node": h_node, "life": 3.2, "hit": hit_now})


func _activate_humilias_floor_protocol() -> void:
	_clear_humilias_floor_tiles()
	var is_low := (hp * 2 < max_hp)
	humilias_floor_mode = 1 if is_low else 2
	_floor_hazard_timer = 4.6
	_floor_warn_timer = 0.85
	var kinds := ["red", "lazer", "red"] if is_low else ["red", "orange", "yellow", "blue"]
	var near_gx := clampi(int(round(target_player.position.x / 10.0)), -1, 1) if target_player != null else 0
	var near_gz := clampi(int(round(target_player.position.z / 10.0)), -1, 1) if target_player != null else 0
	for gx in range(-1, 2):
		for gz in range(-1, 2):
			if randf() < 0.45 and not (gx == 0 and gz == 0) and not (gx == near_gx and gz == near_gz):
				continue
			# Exact retail 3x3 centers {-10, 0, +10} and Y=0.18 above y=0 floor (GLB verts sit at Y=-0.1)
			var pos := Vector3(float(gx) * 10.0, 0.18, float(gz) * 10.0)
			var k: String = kinds[(gx + 1 + gz + 2) % kinds.size()]
			_floor_active_panels.append({"pos": pos, "kind": k, "triggered": false})
			var fpath := FLOOR_GLB_FMT % k
			if _floor_tiles_root != null:
				var tile := PSZAssetLoader.instantiate_model(fpath)
				if tile != null:
					tile.position = pos
					_floor_tiles_root.add_child(tile)
	boss_announcement.emit("%s activates Floor Hazard Mode %d!" % [display_name, humilias_floor_mode])


func _is_player_behind_cover_pillar() -> bool:
	if target_player == null:
		return false
	for pil in mother_cover_pillars:
		if pil == null or not is_instance_valid(pil) or not pil.visible:
			continue
		if target_player.position.distance_to(pil.position) <= 2.4 and target_player.position.z >= pil.position.z - 0.5:
			return true
	return false


func apply_damage(amount: int, knock_dir: Vector3 = Vector3.ZERO, is_crit: bool = false, num_color: Color = Color.WHITE, from_remote: bool = false) -> bool:
	if intro_active and target_player != null and target_player.controls_enabled:
		end_intro()
	if amount < max_hp * 2 and is_invulnerable():
		if not intro_active and get_parent() != null:
			PSZVFX.spawn_damage_number(get_parent() as Node3D, position + Vector3(0.0, 0.9, 0.0), "NO EFFECT", Color(0.75, 0.85, 1.0))
		return false
	var final_amt := amount
	var min_floor := 0

	# Octo Diablo (ov021): Mode-0 half-HP clamp + dive trigger + Center Suction cancel + EatCancel + Tentacle Tear
	if octo_ctrl != null:
		var octo_res := octo_ctrl.on_before_damage(final_amt)
		final_amt = int(octo_res.get("amount", final_amt))
		min_floor = int(octo_res.get("clamp_min", 0))
		octo_torn_tentacles = octo_ctrl.torn_count

	# Reyburn (ov020): +0x9C cumulative damage counter -> 20% threshold (bit 0x40) & horn break
	if enemy_id == "boss_dragon" and amount < max_hp * 2:
		reyburn_cum_dmg += final_amt
		if reyburn_cum_dmg >= int(round(float(max_hp) * 0.20)):
			reyburn_state_flags |= 0x40
			if not reyburn_rage:
				reyburn_rage = true
		if not reyburn_horn_broken:
			_reyburn_horn_dmg += final_amt
			if _reyburn_horn_dmg >= int(round(float(max_hp) * 0.20)):
				reyburn_horn_broken = true
				if _reyburn_horn_node != null and is_instance_valid(_reyburn_horn_node):
					_reyburn_horn_node.visible = false
				boss_announcement.emit("Reyburn's HORN SHATTERED! Bite Disabled!")

	# Humilias (ov022): Split thresholds (75/50/25%) & Knockdown thresholds (<66/<33%)
	if enemy_id == "boss_robot_cmb" and amount < max_hp * 2:
		var next_hp := maxi(0, hp - final_amt)
		var pct := float(next_hp) / float(maxi(1, max_hp))
		if pct <= 0.75 and (_humilias_split_flags & 1) == 0:
			_humilias_split_flags |= 1
			_humilias_kd_timer = maxf(_humilias_kd_timer, 0.65)
			_spawn_shockwave_vfx(4.8, Color(0.35, 0.95, 1.0))
			boss_announcement.emit("Humilias 75% Split Assault: Chaos & Mobius Pincer!")
		if pct <= 0.50 and (_humilias_split_flags & 2) == 0:
			_humilias_split_flags |= 2
			_humilias_kd_timer = maxf(_humilias_kd_timer, 0.65)
			_spawn_shockwave_vfx(4.8, Color(0.95, 0.75, 0.25))
			boss_announcement.emit("Humilias 50% Split Assault!")
		if pct <= 0.25 and (_humilias_split_flags & 4) == 0:
			_humilias_split_flags |= 4
			_humilias_kd_timer = maxf(_humilias_kd_timer, 0.65)
			_spawn_shockwave_vfx(5.4, Color(1.0, 0.35, 0.25))
			boss_announcement.emit("Humilias 25% Final Split Assault!")
		if pct < 0.66 and (_humilias_kd_flags & 1) == 0:
			_humilias_kd_flags |= 1
			humilias_knockdowns += 1
			_humilias_kd_timer = 2.0
			boss_announcement.emit("Humilias KNOCKED DOWN (<66%)!")
		if pct < 0.33 and (_humilias_kd_flags & 2) == 0:
			_humilias_kd_flags |= 2
			humilias_knockdowns += 1
			_humilias_kd_timer = 2.0
			boss_announcement.emit("Humilias KNOCKED DOWN (<33%)!")

	# Mother Trinity (ov031): barrier DR while >=2 live linked Pieces remain (bypassed by lethal test kill)
	if enemy_id == "boss_mother" and amount < max_hp * 2 and _count_live_mother_pieces() >= 2:
		final_amt = maxi(1, int(round(float(final_amt) * 0.35)))

	# Tower Mothers (ov023): every 20% HP lost triggers evasive dash counter
	if enemy_id in ["mother", "mother_sword", "mother_gun", "mother_tech"] and amount < max_hp * 2:
		var new_pct := float(maxi(0, hp - final_amt)) / float(maxi(1, max_hp))
		if _mother_last_dash_pct - new_pct >= 0.20:
			_mother_last_dash_pct = new_pct
			mother_dash_count += 1
			var dash_p := position + Vector3(randf_range(-4.5, 4.5), 0.0, randf_range(-4.5, 4.5))
			var wp := collision.find_nearest_walkable(Vector2(dash_p.x, dash_p.z)) if collision != null and collision.valid else Vector2(dash_p.x, dash_p.z)
			position = Vector3(wp.x, 0.0, wp.y)
			boss_announcement.emit("%s Tele-Dash Counter!" % display_name)

	if _shield_timer > 0.0 and amount < max_hp * 2:
		final_amt = maxi(1, int(round(float(final_amt) * 0.4)))

	if min_floor > 0 and hp <= min_floor:
		return false
	if min_floor > 0 and hp > min_floor and hp - final_amt < min_floor:
		final_amt = maxi(1, hp - min_floor)

	_in_damage_commit = true
	var killed := super.apply_damage(final_amt, knock_dir, is_crit, num_color, from_remote)
	_in_damage_commit = false
	# Retail bosses do NOT get stun-locked in hurt animations by regular player combos
	if not killed:
		_hurt_timer = 0.0
	if killed and octo_ctrl != null:
		octo_ctrl.on_boss_defeated()
	if killed and enemy_id == "boss_darkfalz":
		_cleanup_falz_bits()
	if killed and enemy_id == "boss_robot_cmb":
		_clear_humilias_floor_tiles()
	if killed and enemy_id == "boss_robot":
		_clear_bsef_slow_holes()
	if killed and enemy_id == "boss_mother" and _mother_cover_visual != null and is_instance_valid(_mother_cover_visual):
		_mother_cover_visual.queue_free()
		_mother_cover_visual = null
	if killed and _stillness_ring_node != null and is_instance_valid(_stillness_ring_node):
		_stillness_ring_node.queue_free()
		_stillness_ring_node = null
	return killed


func _spawn_shockwave_vfx(radius: float, col: Color) -> void:
	if _vfx_root == null or not is_instance_valid(_vfx_root):
		return
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = maxf(0.5, radius - 0.35)
	torus.outer_radius = radius
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(col.r, col.g, col.b, 0.85)
	mat.emission_enabled = true
	mat.emission = col
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	torus.material = mat
	ring.mesh = torus
	ring.position = Vector3(0.0, 0.35, 0.0)
	_vfx_root.add_child(ring)
	var tw := ring.create_tween()
	tw.tween_interval(0.45)
	tw.tween_callback(ring.queue_free)
