class_name PSZCharacterAvatar
extends Node3D
## True 3D rigged Player Character builder with authentic PSZ weapons (ws*/wr*/ww* GLBs) & NSBCA skeletal animations.

const CHARA_CREATE_ANIMS := "res://data/animations/chara_create_anims.tres"
const PLAYER_COMMON_ANIMS := "res://data/animations/player_common_anims.tres"
const CHARA_CREATE_PREFIXES := {
	0: "01hum_m", 1: "02hum_w", 2: "07han_m", 3: "08han_w",
	4: "11huc_m", 5: "12huc_w", 6: "03ram_m", 7: "04ram_w",
	8: "13rac_m", 9: "14rac_w", 10: "05fom_m", 11: "06fom_w",
	12: "09fon_m", 13: "10fon_w",
}

const BODY_MODELS := {
	"HUm": "res://assets/players/pc_000_000.glb",
	"HUf": "res://assets/players/pc_010_000.glb",
	"HN_m": "res://assets/players/pc_060_000.glb",
	"HN_f": "res://assets/players/pc_070_000.glb",
	"HC_m": "res://assets/players/pc_100_000.glb",
	"HC_f": "res://assets/players/pc_110_000.glb",
	"RAm": "res://assets/players/pc_020_000.glb",
	"RAf": "res://assets/players/pc_030_000.glb",
	"RC_m": "res://assets/players/pc_120_000.glb",
	"RC_f": "res://assets/players/pc_130_000.glb",
	"FOm": "res://assets/players/pc_040_000.glb",
	"FOf": "res://assets/players/pc_050_000.glb",
	"FN_m": "res://assets/players/pc_080_000.glb",
	"FN_f": "res://assets/players/pc_090_000.glb",
}

var model_root: Node3D
var skeleton: Skeleton3D
var anim_player: AnimationPlayer
var weapon_mount: Node3D
var loaded_model_path: String = ""
var loaded_texture_path: String = ""

var _bob_phase: float = 0.0
var _swing_timer: float = 0.0
var _swing_dir: float = 1.0
var _has_real_anims: bool = false
var _current_anim: String = ""
var _weapon_lib_loaded: String = ""
var _weapon_hidden: bool = false
var _body_group: String = "m"
var _is_charcreate_pose: bool = false
var _is_rolling_anim: bool = false


func set_weapon_visible(show_weapon: bool) -> void:
	_weapon_hidden = not show_weapon
	if weapon_mount != null:
		weapon_mount.visible = show_weapon


func build_for_character(rec: PSZCharacterRecord, db: PSZDataDB, use_charcreate_pose: bool = false) -> void:
	for c in get_children():
		c.queue_free()

	model_root = Node3D.new()
	model_root.name = "ModelRoot"
	add_child(model_root)
	_current_anim = ""
	_weapon_lib_loaded = ""
	_is_rolling_anim = false

	var cls := db.get_class_info(rec.class_id)
	var variants: Array = cls.get("model_variants", [])
	var raw_model: String = ""
	if not variants.is_empty():
		raw_model = str(variants[posmod(rec.variant_index, variants.size())])
	else:
		raw_model = str(cls.get("default_model", "res://assets/players/pc_000_000.glb"))
	var mpath: String = raw_model
	if not mpath.begins_with("res://"):
		mpath = "res://assets/players/%s.glb" % raw_model.trim_suffix(".glb")
	if not PSZAssetLoader.exists(mpath):
		mpath = "res://assets/players/pc_000_000.glb"

	loaded_model_path = mpath
	loaded_texture_path = ""

	var inst: Node3D = PSZAssetLoader.instantiate_model(mpath)
	if inst == null:
		inst = Node3D.new()
	model_root.add_child(inst)

	var fname_parts := mpath.get_file().split("_")
	var tex_key: String = fname_parts[1] if fname_parts.size() >= 2 else "000"
	_apply_texture_variant(inst, tex_key, rec.texture_index, db)
	skeleton = _find_skeleton(inst)
	_setup_animations(inst, rec.class_id, use_charcreate_pose, db)

	if not use_charcreate_pose:
		if skeleton != null:
			var ba := BoneAttachment3D.new()
			ba.name = "RightHandAttachment"
			var hand_idx := skeleton.find_bone("080_RWeapon")
			if hand_idx < 0:
				hand_idx = skeleton.find_bone("loc_hand_r")
			if hand_idx < 0:
				hand_idx = skeleton.find_bone("jnt_hand_r")
			if hand_idx >= 0:
				ba.bone_idx = hand_idx
				ba.bone_name = skeleton.get_bone_name(hand_idx)
				skeleton.add_child(ba)
				weapon_mount = ba
		if weapon_mount == null:
			weapon_mount = Node3D.new()
			weapon_mount.name = "WeaponMountFallback"
			weapon_mount.position = Vector3(-0.32, 0.9, 0.2)
			model_root.add_child(weapon_mount)
		weapon_mount.visible = not _weapon_hidden
		refresh_weapon(rec.equipped_weapon_id, db)

	if use_charcreate_pose and _has_real_anims:
		var cc_pref: String = str(CHARA_CREATE_PREFIXES.get(rec.class_id, "01hum_m"))
		_play_anim("cc/" + cc_pref + "_w")
		if _current_anim.is_empty():
			_play_anim("cc/" + cc_pref + "_wa")
		if _current_anim.is_empty():
			_play_anim("city/wait")


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var f := _find_skeleton(c)
		if f != null:
			return f
	return null


func _apply_texture_variant(root_node: Node, tex_key: String, tex_idx: int, db: PSZDataDB) -> void:
	var variants := db.get_player_texture_variants(tex_key)
	if variants.is_empty():
		return
	var safe_idx := posmod(tex_idx, variants.size())
	var tpath := str(variants[safe_idx])
	var tex := PSZModManager.load_texture(tpath)
	if tex == null:
		return
	loaded_texture_path = tpath
	root_node.set_meta("_psz_variant_tex_path", tpath)
	_replace_mesh_textures(root_node, tex, PSZModManager.has_override(tpath))


func _replace_mesh_textures(node: Node, tex: Texture2D, is_hd: bool = false) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var mat := mi.mesh.surface_get_material(s)
				var new_mat := (mat.duplicate() as StandardMaterial3D) if (mat is StandardMaterial3D) else StandardMaterial3D.new()
				new_mat.albedo_texture = tex
				new_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC if is_hd else BaseMaterial3D.TEXTURE_FILTER_NEAREST
				new_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
				new_mat.roughness = 0.85
				mi.set_surface_override_material(s, new_mat)
	for c in node.get_children():
		_replace_mesh_textures(c, tex, is_hd)


func _setup_animations(_inst: Node, class_id: int, use_charcreate_pose: bool, db: PSZDataDB) -> void:
	_is_charcreate_pose = use_charcreate_pose
	_body_group = db.get_body_anim_group(class_id)
	var parent_node := skeleton.get_parent() if skeleton != null else model_root
	anim_player = AnimationPlayer.new()
	anim_player.name = "AnimationPlayer"
	parent_node.add_child(anim_player)

	_has_real_anims = false
	var com_lib := PSZAssetLoader.load_animation_library(PLAYER_COMMON_ANIMS)
	if com_lib != null:
		anim_player.add_animation_library("common", com_lib)
		_has_real_anims = true

	var city_path := db.get_city_anim_lib_path(class_id)
	var c_lib := PSZAssetLoader.load_animation_library(city_path)
	if c_lib != null and not c_lib.get_animation_list().is_empty():
		anim_player.add_animation_library("city", c_lib)
		_has_real_anims = true

	if use_charcreate_pose:
		var cc_lib := PSZAssetLoader.load_animation_library(CHARA_CREATE_ANIMS)
		if cc_lib != null and not cc_lib.get_animation_list().is_empty():
			anim_player.add_animation_library("cc", cc_lib)
			_has_real_anims = true

	if not use_charcreate_pose and _has_real_anims and anim_player.has_animation("city/wait"):
		_play_anim("city/wait")


func _play_anim(anim_name: String, force_restart: bool = false) -> void:
	if not _has_real_anims or anim_player == null:
		return
	if not force_restart and _current_anim == anim_name:
		return
	if anim_player.has_animation(anim_name):
		_current_anim = anim_name
		anim_player.play(anim_name, 0.10)


func play_emote(emote_name: String = "emote_hello") -> void:
	if not _has_real_anims or anim_player == null:
		return
	var full := "city/" + emote_name
	if not anim_player.has_animation(full):
		full = "city/emote_yes"
	if not anim_player.has_animation(full):
		return
	var a := anim_player.get_animation(full)
	if a != null:
		a.loop_mode = Animation.LOOP_NONE
	anim_player.speed_scale = 1.0
	_current_anim = full
	anim_player.stop()
	anim_player.play(full, 0.08)
	if anim_player.has_animation("city/wait"):
		anim_player.queue("city/wait")


func refresh_weapon(weapon_id: String, db: PSZDataDB) -> void:
	if weapon_mount == null:
		return
	weapon_mount.visible = not _weapon_hidden
	for c in weapon_mount.get_children():
		c.queue_free()
	var w := db.get_weapon(weapon_id)
	var wpath := str(w.get("model", ""))
	if not wpath.is_empty():
		var winst := PSZAssetLoader.instantiate_model(wpath)
		if winst != null:
			if not (weapon_mount is BoneAttachment3D):
				winst.rotation_degrees = Vector3(-75.0, 0.0, 0.0)
			weapon_mount.add_child(winst)
			PSZModManager.apply_3d_overrides(winst, wpath)
	if anim_player != null and not _is_charcreate_pose:
		var cat := str(w.get("category", "Saber"))
		var wlib_path := db.get_weapon_anim_lib_path(cat, _body_group)
		if wlib_path != _weapon_lib_loaded:
			var wlib := PSZAssetLoader.load_animation_library(wlib_path)
			if wlib != null and not wlib.get_animation_list().is_empty():
				if anim_player.has_animation_library("wpn"):
					anim_player.remove_animation_library("wpn")
				anim_player.add_animation_library("wpn", wlib)
				_weapon_lib_loaded = wlib_path
				_has_real_anims = true
				if not _weapon_hidden and anim_player.has_animation("wpn/wait"):
					_play_anim("wpn/wait", true)


func trigger_attack_swing(step: int, is_pa: bool = false, speed_scale: float = 1.55, pa_variant: int = 1) -> float:
	_swing_dir = -1.0 if (step % 2 == 0) else 1.0
	var dur := 0.72 if is_pa else 0.46
	if _has_real_anims and anim_player != null and anim_player.has_animation_library("wpn"):
		var clip := ("wpn/pa%d" % clampi(pa_variant, 1, 3)) if is_pa else ("wpn/atk%d" % clampi(step, 1, 3))
		if is_pa and not anim_player.has_animation(clip):
			clip = "wpn/pa1"
		if not anim_player.has_animation(clip):
			clip = "wpn/atk1"
		if anim_player.has_animation(clip):
			var anim := anim_player.get_animation(clip)
			if anim != null:
				anim.loop_mode = Animation.LOOP_NONE
				var raw_len := maxf(0.35, anim.length)
				var spd := speed_scale * (0.92 if is_pa else 1.0)
				anim_player.speed_scale = spd
				dur = clampf(raw_len / spd, 0.34, 1.55)
			_current_anim = clip
			anim_player.stop()
			anim_player.play(clip, 0.05)
	_swing_timer = dur
	return dur


func trigger_guard_hit() -> void:
	_swing_timer = 0.25
	if _has_real_anims and anim_player != null:
		for c in ["wpn/guard_hit", "wpn/guard", "wpn/dam_h"]:
			if anim_player.has_animation(c):
				anim_player.speed_scale = 1.2
				_play_anim(c, true)
				return


func trigger_damage_flinch() -> void:
	_swing_timer = 0.28
	if _has_real_anims and anim_player != null and anim_player.has_animation("wpn/dam_h"):
		anim_player.speed_scale = 1.3
		_play_anim("wpn/dam_h", true)


func is_swinging() -> bool:
	return _swing_timer > 0.0


func trigger_cast_tech() -> void:
	_swing_timer = 0.48
	if _has_real_anims and anim_player != null and anim_player.has_animation("wpn/tec"):
		anim_player.speed_scale = 1.4
		_play_anim("wpn/tec", true)


func trigger_dodge_roll(speed_scale: float = 1.75) -> void:
	_swing_timer = 0.0
	_is_rolling_anim = true
	if _has_real_anims and anim_player != null:
		var pref := "city" if (_weapon_hidden or not anim_player.has_animation_library("wpn")) else "wpn"
		var roll_clip := "%s/esc_f" % pref
		if not anim_player.has_animation(roll_clip):
			roll_clip = "city/esc_f"
		if anim_player.has_animation(roll_clip):
			var anim := anim_player.get_animation(roll_clip)
			if anim != null:
				anim.loop_mode = Animation.LOOP_NONE
			anim_player.speed_scale = speed_scale
			_current_anim = roll_clip
			anim_player.stop()
			anim_player.play(roll_clip, 0.04)


func update_motion(delta: float, move_speed: float, rolling: bool, _back_dodge: bool = false, guarding: bool = false) -> void:
	if model_root == null or _is_charcreate_pose:
		return
	if rolling:
		_swing_timer = 0.0
		if _has_real_anims and anim_player != null:
			if not _is_rolling_anim:
				trigger_dodge_roll()
			return
		model_root.rotation.x += delta * 14.0
		model_root.position.y = 0.28
		return
	_is_rolling_anim = false
	model_root.rotation.x = lerp_angle(model_root.rotation.x, 0.0, minf(1.0, delta * 14.0))
	model_root.position.y = lerpf(model_root.position.y, 0.0, minf(1.0, delta * 14.0))

	if guarding and _has_real_anims and anim_player != null and anim_player.has_animation("wpn/guard"):
		anim_player.speed_scale = 1.0
		_play_anim("wpn/guard")
		return

	if _swing_timer > 0.0:
		_swing_timer = maxf(0.0, _swing_timer - delta)
		if not _has_real_anims and weapon_mount != null:
			var t := 1.0 - clampf(_swing_timer / 0.42, 0.0, 1.0)
			weapon_mount.rotation.y = lerpf(-1.2 * _swing_dir, 1.35 * _swing_dir, t)
	else:
		if _has_real_anims and anim_player != null:
			anim_player.speed_scale = 1.15 if move_speed > 0.25 else 1.0
			var pref := "city" if (_weapon_hidden or not anim_player.has_animation_library("wpn")) else "wpn"
			if move_speed > 0.25:
				if anim_player.has_animation(pref + "/run"):
					_play_anim(pref + "/run")
				elif anim_player.has_animation("city/run"):
					_play_anim("city/run")
			else:
				if anim_player.has_animation(pref + "/wait"):
					_play_anim(pref + "/wait")
				elif anim_player.has_animation("city/wait"):
					_play_anim("city/wait")
		else:
			if move_speed > 0.25:
				_bob_phase += delta * 11.5
				model_root.position.y = absf(sin(_bob_phase)) * 0.08
			else:
				_bob_phase += delta * 2.2
				model_root.position.y = sin(_bob_phase) * 0.02
