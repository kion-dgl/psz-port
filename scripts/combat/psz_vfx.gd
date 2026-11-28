class_name PSZVFX
extends Node
## Real 3D PSZ Combat VFX, Floating Damage Numbers, Traveling Projectiles & 3D Photon Blast Summons.
## 100% Retail ROM Effect Catalog (94/94 GLBs in res://assets/models/effects/):
##   - 20 Common / Combat / Item Effects (ef_com_*)
##   - 24 Elemental & Support Technique Effects (ef_tec_*)
##   - 50 Weapon-Category Photon Art Effects (ef_pa_*)

const FX_DIR := "res://assets/models/effects/"

# --- Common / Combat / Item Effects (20/20) ---
const FX_HIT := "res://assets/models/effects/ef_com_hit.glb"
const FX_EXHIT := "res://assets/models/effects/ef_com_exhit.glb"
const FX_GUARD := "res://assets/models/effects/ef_com_guard.glb"
const FX_EXPLOSION := "res://assets/models/effects/ef_com_explosion.glb"
const FX_EXP := "res://assets/models/effects/ef_com_exp.glb"
const FX_BULLET := "res://assets/models/effects/ef_com_bulet.glb"
const FX_BULLET_RF := "res://assets/models/effects/ef_com_bulet_rf.glb"
const FX_TECH := "res://assets/models/effects/ef_com_tec_e.glb"
const FX_TECH_L := "res://assets/models/effects/ef_com_tec_l.glb"
const FX_TECH_PA := "res://assets/models/effects/ef_com_tec_pa.glb"
const FX_TECH_PA1 := "res://assets/models/effects/ef_com_tec_pa1.glb"
const FX_LVUP := "res://assets/models/effects/ef_com_lvup.glb"
const FX_ITEM := "res://assets/models/effects/ef_com_itm_use.glb"
const FX_ITEM_GET := "res://assets/models/effects/ef_com_itm_get.glb"
const FX_ATK_SH := "res://assets/models/effects/ef_com_atk_sh.glb"
const FX_ATK_SP := "res://assets/models/effects/ef_com_atk_sp.glb"
const FX_ATK_ST := "res://assets/models/effects/ef_com_atk_st.glb"
const FX_PA_SWR := "res://assets/models/effects/ef_com_pa_swr.glb"
const FX_TAME_ST := "res://assets/models/effects/ef_com_tame_st.glb"
const FX_TAME_PA := "res://assets/models/effects/ef_com_tame_pa.glb"

# --- Global Effects (item_global: 11/11 GLBs) ---
const FX_GLOBAL_CHANGE := "res://assets/models/effects/global/ef_com_change.glb"
const FX_GLOBAL_ITM_USE := "res://assets/models/effects/global/ef_com_itm_use.glb"
const FX_GLOBAL_LVUP := "res://assets/models/effects/global/ef_com_lvup.glb"
const FX_GLOBAL_ROCKON := "res://assets/models/effects/global/ef_com_rockon.glb"
const FX_GLOBAL_ROCKON_S := "res://assets/models/effects/global/ef_com_rockon_s.glb"
const FX_GLOBAL_TLP := "res://assets/models/effects/global/ef_com_tlp.glb"
const FX_GLOBAL_FUKI01 := "res://assets/models/effects/global/fuki01.glb"
const FX_GLOBAL_FUKI02 := "res://assets/models/effects/global/fuki02.glb"
const FX_GLOBAL_FUKI03 := "res://assets/models/effects/global/fuki03.glb"
const FX_GLOBAL_SHADOW := "res://assets/models/effects/global/shadow.glb"
const FX_GLOBAL_SHADOW_E := "res://assets/models/effects/global/shadow_e.glb"

# --- Middle Effects (item_middle: 3/3 GLBs) ---
const FX_MIDDLE_JLR := "res://assets/models/effects/middle/ef_tec_c_jlr.glb"
const FX_MIDDLE_SFR := "res://assets/models/effects/middle/ef_tec_c_sfr.glb"
const FX_MIDDLE_LESTA := "res://assets/models/effects/middle/ef_tec_l_lesta.glb"

# --- Technique Effects (matched 1:1 to retail 0x0206F2CC dispatch + secondary/middle VFX) ---
const TECH_EFFECTS: Dictionary = {
	"tech_foie": ["ef_tec_f_tra", "ef_tec_f_ral", "ef_tec_f_rae"],
	"tech_foie_charged": ["ef_tec_f_ral", "ef_tec_f_rae"],
	"tech_gifoie": ["ef_tec_f_ral", "ef_tec_f_rae"],
	"tech_rafoie": ["ef_tec_f_ral", "ef_tec_f_rae"],
	"tech_barta": ["ef_tec_i_bar", "ef_tec_i_fog", "ef_tec_i_bgr"],
	"tech_barta_charged": ["ef_tec_i_bar", "ef_tec_i_bgr", "ef_tec_i_fog"],
	"tech_gibarta": ["ef_tec_i_bar", "ef_tec_i_bgr", "ef_tec_i_fog"],
	"tech_rabarta": ["ef_tec_i_bar", "ef_tec_i_bgr", "ef_tec_i_fog"],
	"tech_zonde": ["ef_tec_t_zonde", "ef_tec_t_zoex", "ef_tec_t_zoko"],
	"tech_zonde_charged": ["ef_tec_t_zonde", "ef_tec_t_zoex", "ef_tec_t_zoko"],
	"tech_gizonde": ["ef_tec_t_zoex", "ef_tec_t_zoko"],
	"tech_razonde": ["ef_tec_t_zonde", "ef_tec_t_zoex"],
	"tech_grants": ["ef_tec_l_grnz1", "ef_tec_l_grnz2", "ef_tec_l_grnz2_2", "ef_tec_l_grnz2_3"],
	"tech_grants_charged": ["ef_tec_l_reg", "ef_tec_l_reg2", "ef_tec_l_reg3"],
	"tech_megid": ["ef_tec_d_meg", "ef_tec_d_tam"],
	"tech_megid_charged": ["ef_tec_d_tam", "ef_tec_d_tam2", "ef_tec_d_tam3"],
	"tech_gimegid": ["ef_tec_d_tam", "ef_tec_d_tam2", "ef_tec_d_tam3"],
	"tech_resta": ["ef_tec_l_lesta", "ef_tec_c_sfr"],
	"tech_resta_charged": ["ef_tec_c_sfr", "ef_tec_l_lesta"],
	"tech_anti": ["ef_tec_l_anti", "ef_tec_c_sfr"],
	"tech_anti_charged": ["ef_tec_c_sfr", "ef_tec_l_anti"],
	"tech_reverser": ["ef_tec_l_revrs"],
	"tech_shifta": ["ef_tec_c_sft", "ef_tec_c_sfr"],
	"tech_shifta_charged": ["ef_tec_c_sfr", "ef_tec_c_sft"],
	"tech_deband": ["ef_tec_c_sft", "ef_tec_c_sfr"],
	"tech_deband_charged": ["ef_tec_c_sfr", "ef_tec_c_sft"],
	"tech_jellen": ["ef_tec_c_jll", "ef_tec_c_jlr"],
	"tech_jellen_charged": ["ef_tec_c_jlr", "ef_tec_c_jll"],
	"tech_zalure": ["ef_tec_c_jll", "ef_tec_c_jlr"],
	"tech_zalure_charged": ["ef_tec_c_jlr", "ef_tec_c_jll"],
}

## Looping / charge aura effects whose default animation spans a longer hold cycle;
## short cast-pulse calls may request a shorter timeout on these.
const LOOPING_AURA_EFFECTS: Dictionary = {
	"ef_com_tec_e": true,
	"ef_com_tame_pa": true,
	"ef_com_tlp": true,
	"ef_com_quest": true,
}

# --- Weapon Category Photon Art Effects (50/50 ef_pa_*) ---
const PA_EFFECTS: Dictionary = {
	"Saber": ["ef_pa_sa_w", "ef_pa_sa_w2", "ef_pa_sa_etc", "ef_pa_sa_etc2", "ef_pa_sa_etc3"],
	"Sword": ["ef_pa_sw_st", "ef_pa_sw_etc", "ef_pa_sw_etc2"],
	"Dagger": ["ef_pa_da_st", "ef_pa_da_tate", "ef_pa_da_yoko", "ef_pa_da_jump"],
	"Claw": ["ef_pa_cl_w", "ef_pa_cl_w1", "ef_pa_cl_etc"],
	"Shield": ["ef_pa_sh_st", "ef_pa_sh_hbn", "ef_pa_sh_hbn2", "ef_pa_sh_etc", "ef_pa_sh_etc2"],
	"Double Saber": ["ef_pa_ds_st", "ef_pa_ds_w", "ef_pa_ds_etc"],
	"Spear": ["ef_pa_sp_st1", "ef_pa_sp_st2", "ef_pa_sp_st3", "ef_pa_sp_etc", "ef_pa_sp_etc2"],
	"Handgun": ["ef_pa_hg_st", "ef_pa_hg_etc"],
	"Rifle": ["ef_pa_bn_w", "ef_pa_hg_st"],
	"Gunblade": ["ef_pa_gb_st", "ef_pa_gb_etc"],
	"Mech Gun": ["ef_pa_mg_st"],
	"Bazooka": ["ef_pa_ba_st", "ef_pa_ba_w"],
	"Laser Cannon": ["ef_pa_lc_st", "ef_pa_lc_w", "ef_pa_lc_etc"],
	"Slicer": ["ef_pa_sl_st", "ef_pa_sl_etc", "ef_pa_sl_etc2"],
	"Rod": ["ef_pa_ro_st1", "ef_pa_ro_st2", "ef_pa_ro_star"],
	"Wand": ["ef_pa_wa_st1", "ef_pa_wa_st2", "ef_pa_wa_st3", "ef_pa_wa_etc", "ef_pa_wa_star"],
}

const PB_MODELS := {
	"Granir": ["res://assets/models/pb/pb_centaur.glb", "res://data/animations/pb/pb_centaur.tres"],
	"Midgul": ["res://assets/models/pb/pb_bird.glb", "res://data/animations/pb/pb_bird.tres"],
	"Pacifal": ["res://assets/models/pb/pb_dragon.glb", "res://data/animations/pb/pb_dragon.tres"],
	"Flozir": ["res://assets/models/pb/pb_rabbit.glb", "res://data/animations/pb/pb_rabbit.tres"],
}

const MAX_ACTIVE_BURSTS := 10

## Exact 1:1 Retail ARM9 EffectMetaEntry billboard flags (effect_param.rel + flat XY plane / NSBMD SBC):
##   - "full": matches camera view orientation every frame (0x00030000 or flat XY sprite quad)
##   - "y": upright camera Y-billboard every frame (0x00010000 without 0x00020000)
##   - "none": 3D spatial / directional / ground-decal effect
const EFFECT_BILLBOARD_MODES: Dictionary = {
	"ef_com_hit": "full",
	"ef_com_exhit": "full",
	"ef_com_explosion": "full",
	"ef_com_lvup": "full",
	"ef_com_tec_e": "full",
	"ef_com_rockon": "full",
	"ef_com_rockon_s": "full",
	"ef_com_flt_d": "full",
	"ef_com_guard": "full",
	"ef_tec_l_lesta": "full",
	"ef_tec_f_ral": "full",
	"ef_tec_f_rae": "full",
	"ef_tec_f_tra": "full",
	"ef_tec_d_meg": "full",
	"ef_tec_d_tam": "full",
	"ef_tec_d_tam2": "full",
	"ef_tec_d_tam3": "full",
	"ef_tec_t_zoko": "full",
	"ef_stc_poisn": "full",
	"ef_stc_para": "full",
	"ef_pa_ba_w": "full",
	"ef_pa_hg_st": "full",
	"ef_pa_sl_st": "full",
	"ef_pa_lc_w": "full",
	"ef_pa_ds_etc": "full",
	"ef_pa_sp_st1": "full",
	"ef_pa_sp_st2": "full",
	"ef_pa_sp_st3": "full",
	"fuki01": "full",
	"fuki02": "full",
	"fuki03": "full",
	"ef_pb_zo_kona": "full",
	"ef_com_atk_st": "y",
	"ef_com_itm_get": "y",
	"ef_com_tame_st": "y",
	"ef_com_chain": "y",
	"ef_com_rod": "y",
	"ef_com_treb": "y",
	"ef_tec_l_grnz1": "y",
	"ef_tec_l_grnz2": "y",
	"ef_tec_l_grnz2_2": "y",
	"ef_tec_l_grnz2_3": "y",
	"ef_tec_l_reg": "y",
	"ef_tec_l_reg2": "y",
	"ef_tec_l_reg3": "y",
	"ef_tec_l_revrs": "y",
	"ef_tec_l_anti": "y",
	"ef_tec_t_zoex": "y",
	"ef_tec_t_zonde": "y",
	"ef_tec_i_fog": "y",
	"ef_stc_slow": "y",
	"ef_stc_freeze": "y",
	"ef_pb_warp_ap": "y",
	"ef_pb_warp_dis": "y",
	"ef_pb_zo_ex": "y",
	"ef_pb_kona": "y",
	"ef_com_bulet": "none",
	"ef_com_bulet_rf": "none",
	"ef_com_tlp": "none",
	"ef_com_atk_sh": "none",
	"ef_com_atk_sp": "none",
	"ef_com_pa_swr": "none",
	"ef_com_exp": "none",
	"ef_com_itm_use": "none",
	"ef_com_change": "none",
	"ef_com_tame_pa": "none",
	"ef_com_tec_l": "none",
	"ef_com_tec_pa": "none",
	"ef_com_tec_pa1": "none",
	"ef_tec_i_bar": "none",
	"ef_tec_i_bgr": "none",
	"ef_tec_c_sft": "none",
	"ef_tec_c_jll": "none",
	"ef_tec_c_sfr": "none",
	"ef_tec_c_jlr": "none",
	"shadow": "none",
	"shadow_e": "none",
	"ef_pa_sa_w": "none",
	"ef_pa_sa_w2": "none",
	"ef_pa_sa_etc": "none",
	"ef_pa_sa_etc2": "none",
	"ef_pa_sa_etc3": "none",
	"ef_pa_sw_st": "none",
	"ef_pa_sw_etc": "none",
	"ef_pa_sw_etc2": "none",
	"ef_pa_da_st": "none",
	"ef_pa_da_tate": "none",
	"ef_pa_da_yoko": "none",
	"ef_pa_da_jump": "none",
	"ef_pa_cl_w": "none",
	"ef_pa_cl_w1": "none",
	"ef_pa_cl_etc": "none",
	"ef_pa_sh_st": "none",
	"ef_pa_sh_hbn": "none",
	"ef_pa_sh_hbn2": "none",
	"ef_pa_sh_etc": "none",
	"ef_pa_sh_etc2": "none",
	"ef_pa_ds_st": "none",
	"ef_pa_ds_w": "none",
	"ef_pa_sp_etc": "none",
	"ef_pa_sp_etc2": "none",
	"ef_pa_hg_etc": "none",
	"ef_pa_bn_w": "none",
	"ef_pa_gb_st": "none",
	"ef_pa_gb_etc": "none",
	"ef_pa_mg_st": "none",
	"ef_pa_ba_st": "none",
	"ef_pa_lc_st": "none",
	"ef_pa_lc_etc": "none",
	"ef_pa_sl_etc": "none",
	"ef_pa_sl_etc2": "none",
	"ef_pa_ro_st1": "none",
	"ef_pa_ro_st2": "none",
	"ef_pa_ro_star": "none",
	"ef_pa_wa_st1": "none",
	"ef_pa_wa_st2": "none",
	"ef_pa_wa_st3": "none",
	"ef_pa_wa_etc": "none",
	"ef_pa_wa_star": "none",
}

const EFFECT_RANDOM_Z_ROLL: Dictionary = {
	"ef_com_hit": true,
	"ef_com_exhit": true,
	"ef_com_explosion": true,
	"ef_com_atk_st": true,
	"ef_com_itm_get": true,
	"ef_com_tame_st": true,
	"ef_com_tec_e": true,
	"ef_tec_f_ral": true,
	"ef_tec_f_rae": true,
	"ef_tec_f_tra": true,
	"ef_tec_t_zoko": true,
	"ef_tec_t_zoex": true,
	"ef_tec_i_fog": true,
}

const EFFECT_MAT_BILLBOARDS: Dictionary = {
	"ef_com_change": {"02___Default": "full"},
	"ef_com_tec_l": {"light": "full"},
	"ef_com_tame_pa": {"center1": "full"},
	"ef_com_tec_pa": {"*": "full"},
	"ef_com_ba_st": {"03___Default": "full"},
	"ef_com_mzl_l": {"*": "full"},
	"ef_com_quest": {"light_cent": "full"},
	"ef_pa_ba_st": {"Material__0": "y", "Material__0_1": "y"},
	"ef_pa_wa_st1": {"left": "y", "light": "y", "center": "y"},
	"ef_pa_wa_star": {"left": "y", "light": "y", "center": "y"},
	"ef_stc_burn": {"*": "full"},
	"ef_stc_elect": {"*": "full"},
	"ef_e_c_sdd": {"*": "y"},
}


class BillboardPivot extends Node3D:
	var billboard_mode: String = "full"
	var z_roll: float = 0.0

	func _ready() -> void:
		align_to_camera()

	func _process(_delta: float) -> void:
		align_to_camera()

	func align_to_camera() -> void:
		var vp := get_viewport()
		if vp == null:
			return
		var cam := vp.get_camera_3d()
		if cam == null:
			return
		var target_rot: Basis
		if billboard_mode == "y":
			var to_cam := cam.global_position - global_position
			to_cam.y = 0.0
			var yaw := atan2(to_cam.x, to_cam.z) if to_cam.length_squared() > 0.0001 else cam.global_rotation.y
			target_rot = Basis(Vector3.UP, yaw)
		else:
			target_rot = cam.global_basis.orthonormalized()
		if absf(z_roll) > 0.0001:
			target_rot = target_rot * Basis(Vector3.BACK, z_roll)
		var par := get_parent() as Node3D
		if par != null:
			var p_rot_inv := par.global_basis.orthonormalized().inverse()
			basis = p_rot_inv * target_rot
		else:
			basis = target_rot

class _EffectAnimDriver extends Node:
	var fps: float = 30.0
	var frames: int = 1
	var skel: Skeleton3D = null
	var node_map: Dictionary = {}  # bone_name -> Node3D
	var bca_tracks: Dictionary = {}  # bone_name -> {pos, rot, scale}
	var bma_mats: Array[Dictionary] = []  # [{mat, base_col, alpha, color}]
	var btp_mats: Array[Dictionary] = []  # [{mat, seq, texs, last_idx}]
	var _time: float = 0.0
	var loop: bool = false

	func _ready() -> void:
		_apply_frame(0.0)

	func _process(delta: float) -> void:
		_time += delta
		var f := _time * fps
		if loop and frames > 0:
			f = fmod(f, float(frames))
		elif frames > 1:
			f = minf(f, float(frames - 1))
		_apply_frame(f)

	func _apply_frame(f_pos: float) -> void:
		if not bca_tracks.is_empty():
			for bname_raw in bca_tracks.keys():
				var bname := str(bname_raw)
				var tr: Dictionary = bca_tracks[bname_raw]
				var p_arr: Array = tr.get("pos", [])
				var r_arr: Array = tr.get("rot", [])
				var s_arr: Array = tr.get("scale", [])
				if skel != null:
					var bid := skel.find_bone(bname)
					if bid >= 0:
						if not p_arr.is_empty():
							skel.set_bone_pose_position(bid, _sample_vec3(p_arr, f_pos))
						if not r_arr.is_empty():
							skel.set_bone_pose_rotation(bid, _sample_quat(r_arr, f_pos))
						if not s_arr.is_empty():
							skel.set_bone_pose_scale(bid, _sample_vec3(s_arr, f_pos))
				if node_map.has(bname):
					var nd: Node3D = node_map[bname] as Node3D
					if nd != null and is_instance_valid(nd):
						if not p_arr.is_empty():
							nd.position = _sample_vec3(p_arr, f_pos)
						if not r_arr.is_empty():
							nd.quaternion = _sample_quat(r_arr, f_pos)
						if not s_arr.is_empty():
							nd.scale = _sample_vec3(s_arr, f_pos)

		for bm in bma_mats:
			var mat := bm["mat"] as StandardMaterial3D
			if mat == null:
				continue
			var col: Color = bm["base_col"]
			var c_arr: Array = bm.get("color", [])
			if not c_arr.is_empty():
				var cv := _sample_vec3(c_arr, f_pos)
				col = Color(cv.x * col.r, cv.y * col.g, cv.z * col.b, col.a)
			var a_arr: Array = bm.get("alpha", [])
			if not a_arr.is_empty():
				col.a = _sample_float(a_arr, f_pos)
			mat.albedo_color = col

		for bp in btp_mats:
			var seq: Array = bp.get("seq", [])
			var texs: Array = bp.get("texs", [])
			if seq.is_empty() or texs.is_empty():
				continue
			var idx := clampi(int(floor((f_pos / maxf(1.0, float(frames))) * float(seq.size()))), 0, texs.size() - 1)
			if idx != int(bp.get("last_idx", -1)):
				bp["last_idx"] = idx
				var tex := texs[idx] as Texture2D
				var mat := bp["mat"] as StandardMaterial3D
				if tex != null and mat != null:
					mat.albedo_texture = tex

	static func _sample_float(arr: Array, f_pos: float) -> float:
		var n := arr.size()
		if n == 1:
			return float(arr[0])
		var i0 := clampi(int(floor(f_pos)), 0, n - 1)
		var i1 := mini(i0 + 1, n - 1)
		var t := clampf(f_pos - float(i0), 0.0, 1.0)
		return lerpf(float(arr[i0]), float(arr[i1]), t)

	static func _sample_vec3(arr: Array, f_pos: float) -> Vector3:
		var n := arr.size()
		var i0 := clampi(int(floor(f_pos)), 0, n - 1)
		var i1 := mini(i0 + 1, n - 1)
		var t := clampf(f_pos - float(i0), 0.0, 1.0)
		var a: Array = arr[i0]
		var b: Array = arr[i1]
		return Vector3(float(a[0]), float(a[1]), float(a[2])).lerp(Vector3(float(b[0]), float(b[1]), float(b[2])), t)

	static func _sample_quat(arr: Array, f_pos: float) -> Quaternion:
		var n := arr.size()
		var i0 := clampi(int(floor(f_pos)), 0, n - 1)
		var i1 := mini(i0 + 1, n - 1)
		var t := clampf(f_pos - float(i0), 0.0, 1.0)
		var a: Array = arr[i0]
		var b: Array = arr[i1]
		var qa := Quaternion(float(a[0]), float(a[1]), float(a[2]), float(a[3])).normalized()
		var qb := Quaternion(float(b[0]), float(b[1]), float(b[2]), float(b[3])).normalized()
		return qa.slerp(qb, t)


static var _scene_cache: Dictionary = {}
static var _aabb_cache: Dictionary = {}
static var _btp_tex_cache: Dictionary = {}
static var _active_bursts: Array[Node3D] = []
static var _effect_anims: Dictionary = {}
static var _effect_anims_loaded: bool = false


static func get_effect_anim_meta(stem: String) -> Dictionary:
	if not _effect_anims_loaded:
		_effect_anims_loaded = true
		var parsed: Variant = PSZAssetLoader.load_json("res://data/animations/effect_anims.json")
		if parsed is Dictionary:
			_effect_anims = parsed as Dictionary
	return _effect_anims.get(stem, {}) as Dictionary


static func get_fx_glb_path(stem: String) -> String:
	for candidate in [
		FX_DIR + stem + ".glb",
		FX_DIR + "middle/" + stem + ".glb",
		FX_DIR + "global/" + stem + ".glb",
		FX_DIR + "fse/" + stem + ".glb",
	]:
		if PSZAssetLoader.exists(candidate):
			return candidate
	return FX_DIR + stem + ".glb"


static func get_retail_effect_duration(stem: String, fallback: float = 0.45, caller_duration: float = -1.0) -> float:
	var meta := get_effect_anim_meta(stem)
	var meta_dur := float(meta.get("duration", 0.0))
	if meta_dur > 0.0:
		if LOOPING_AURA_EFFECTS.has(stem) and caller_duration > 0.0 and caller_duration < meta_dur:
			return caller_duration
		return meta_dur
	return caller_duration if caller_duration > 0.0 else fallback


static func _compute_node_aabb(node: Node) -> AABB:
	var result := AABB()
	var has_any := false
	var queue: Array[Node] = [node]
	while not queue.is_empty():
		var cur: Node = queue.pop_front()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				var b := mi.mesh.get_aabb()
				if b.size.length() > 0.0001:
					if not has_any:
						result = b
						has_any = true
					else:
						result = result.merge(b)
		for ch in cur.get_children():
			queue.append(ch)
	return result


static func _get_effect_aabb(glb_path: String, inst: Node3D) -> AABB:
	if _aabb_cache.has(glb_path):
		return _aabb_cache[glb_path] as AABB
	var b := _compute_node_aabb(inst)
	_aabb_cache[glb_path] = b
	return b


static func _compute_normalized_scale(aabb: AABB, desired_scale: float, min_extent: float, max_extent: float) -> float:
	var max_dim := maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
	if max_dim < 0.05:
		return desired_scale
	var target_dim := clampf(max_dim * desired_scale, min_extent, max_extent)
	return target_dim / max_dim


static func get_effect_billboard_mode(stem: String, aabb: AABB = AABB()) -> String:
	if EFFECT_BILLBOARD_MODES.has(stem):
		return str(EFFECT_BILLBOARD_MODES[stem])
	if aabb.size.x > 0.05 and aabb.size.y > 0.05 and aabb.size.z < maxf(aabb.size.x, aabb.size.y) * 0.15:
		return "full"
	return "none"


static func _prepare_fx_materials(root_node: Node, stem: String = "") -> Array[StandardMaterial3D]:
	## Configure authentic DS VFX material flags: unshaded, double-sided, depth-write off
	## (prevents harsh Z-clipping against floors/walls/enemies), and return duplicated
	## materials so bursts can smoothly alpha-fade out.
	var mats: Array[StandardMaterial3D] = []
	var seen: Dictionary = {}
	var mat_bbs: Dictionary = EFFECT_MAT_BILLBOARDS.get(stem, {}) as Dictionary
	var queue: Array[Node] = [root_node]
	while not queue.is_empty():
		var cur: Node = queue.pop_front()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if mi.mesh != null:
				for s in range(mi.mesh.get_surface_count()):
					var mat := mi.get_active_material(s)
					if mat is StandardMaterial3D:
						var key := mat.get_instance_id()
						var dup: StandardMaterial3D
						if seen.has(key):
							dup = seen[key] as StandardMaterial3D
						else:
							dup = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
							dup.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
							dup.cull_mode = BaseMaterial3D.CULL_DISABLED
							dup.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
							if dup.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED or dup.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
								dup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
							var bb_mode := ""
							if mat_bbs.has(mat.resource_name):
								bb_mode = str(mat_bbs[mat.resource_name])
							elif mat_bbs.has("*"):
								bb_mode = str(mat_bbs["*"])
							if bb_mode == "full":
								dup.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
								dup.billboard_keep_scale = true
							elif bb_mode == "y":
								dup.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
								dup.billboard_keep_scale = true
							seen[key] = dup
							mats.append(dup)
						mi.set_surface_override_material(s, dup)
		for ch in cur.get_children():
			queue.append(ch)
	return mats


static func _attach_effect_uv(inst: Node3D, glb_path: String) -> void:
	var stem := glb_path.get_file().get_basename()
	if not stem.is_empty():
		PSZStageUVAnimator.attach_effect(inst, stem)


static func _get_packed_scene(glb_path: String) -> PackedScene:
	if glb_path.is_empty():
		return null
	if _scene_cache.has(glb_path):
		return _scene_cache[glb_path] as PackedScene
	var ps := PSZAssetLoader.load_model_packed(glb_path)
	if ps != null:
		_scene_cache[glb_path] = ps
	return ps


static func prewarm_combat_fx() -> void:
	for p in [FX_HIT, FX_EXHIT, FX_ATK_ST, FX_BULLET, FX_EXPLOSION, FX_TECH, FX_ITEM_GET]:
		_get_packed_scene(p)


static func get_all_registered_effect_paths() -> Array[String]:
	var seen: Dictionary = {}
	var out: Array[String] = []
	for p in [
		FX_HIT, FX_EXHIT, FX_GUARD, FX_EXPLOSION, FX_EXP, FX_BULLET, FX_BULLET_RF,
		FX_TECH, FX_TECH_L, FX_TECH_PA, FX_TECH_PA1, FX_LVUP, FX_ITEM, FX_ITEM_GET,
		FX_ATK_SH, FX_ATK_SP, FX_ATK_ST, FX_PA_SWR, FX_TAME_ST, FX_TAME_PA,
		FX_GLOBAL_CHANGE, FX_GLOBAL_ITM_USE, FX_GLOBAL_LVUP, FX_GLOBAL_ROCKON, FX_GLOBAL_ROCKON_S,
		FX_GLOBAL_TLP, FX_GLOBAL_FUKI01, FX_GLOBAL_FUKI02, FX_GLOBAL_FUKI03, FX_GLOBAL_SHADOW, FX_GLOBAL_SHADOW_E,
		FX_MIDDLE_JLR, FX_MIDDLE_SFR, FX_MIDDLE_LESTA,
	]:
		if not seen.has(p):
			seen[p] = true
			out.append(p)
	for arr in TECH_EFFECTS.values():
		for nm in arr:
			var p := FX_DIR + str(nm) + ".glb"
			if not seen.has(p):
				seen[p] = true
				out.append(p)
	for arr in PA_EFFECTS.values():
		for nm in arr:
			var p := FX_DIR + str(nm) + ".glb"
			if not seen.has(p):
				seen[p] = true
				out.append(p)
	return out


static func get_attack_start_fx(weapon_category: String) -> String:
	match weapon_category:
		"Shield": return FX_ATK_SH
		"Spear": return FX_ATK_SP
		_: return FX_ATK_ST


static func get_bullet_fx(weapon_category: String) -> String:
	if weapon_category in ["Rifle", "Laser Cannon", "Bazooka"]:
		return FX_BULLET_RF
	return FX_BULLET


static func get_tech_primary_fx(tech_id: String, element: String = "", is_charged: bool = false) -> String:
	var key := (tech_id + "_charged") if is_charged and TECH_EFFECTS.has(tech_id + "_charged") else tech_id
	if TECH_EFFECTS.has(key):
		var arr: Array = TECH_EFFECTS[key]
		if not arr.is_empty():
			return get_fx_glb_path(str(arr[0]))
	match element.to_lower():
		"fire": return get_fx_glb_path("ef_tec_f_ral" if is_charged else "ef_tec_f_tra")
		"ice": return get_fx_glb_path("ef_tec_i_bar")
		"lightning": return get_fx_glb_path("ef_tec_t_zoex" if is_charged else "ef_tec_t_zonde")
		"light": return get_fx_glb_path("ef_tec_l_reg" if is_charged else "ef_tec_l_grnz1")
		"dark": return get_fx_glb_path("ef_tec_d_tam" if is_charged else "ef_tec_d_meg")
		_: return FX_TECH


static func get_tech_secondary_fx(tech_id: String, is_charged: bool = false) -> String:
	var key := (tech_id + "_charged") if is_charged and TECH_EFFECTS.has(tech_id + "_charged") else tech_id
	if TECH_EFFECTS.has(key):
		var arr: Array = TECH_EFFECTS[key]
		if arr.size() >= 2:
			return get_fx_glb_path(str(arr[1]))
	return ""


static func spawn_technique_cast_fx(parent: Node3D, tech_id: String, pos: Vector3, is_support: bool = false, is_charged: bool = false) -> void:
	if parent == null:
		return
	spawn_glb_burst(parent, pos + Vector3(0.0, 0.15, 0.0), FX_TECH_L if is_support else FX_TECH, 0.35, 1.0)
	if tech_id == "tech_resta":
		spawn_glb_burst(parent, pos + Vector3(0.0, 0.10, 0.0), FX_MIDDLE_SFR if is_charged else FX_MIDDLE_LESTA, -1.0, 1.0)
		return
	elif tech_id == "tech_anti":
		spawn_glb_burst(parent, pos + Vector3(0.0, 0.10, 0.0), FX_MIDDLE_SFR if is_charged else get_fx_glb_path("ef_tec_l_anti"), -1.0, 1.0)
		return
	elif tech_id == "tech_shifta" or tech_id == "tech_deband":
		spawn_glb_burst(parent, pos + Vector3(0.0, 0.10, 0.0), FX_MIDDLE_SFR if is_charged else get_fx_glb_path("ef_tec_c_sft"), -1.0, 1.0)
		return
	elif tech_id == "tech_jellen" or tech_id == "tech_zalure":
		spawn_glb_burst(parent, pos + Vector3(0.0, 0.10, 0.0), FX_MIDDLE_JLR if is_charged else get_fx_glb_path("ef_tec_c_jll"), -1.0, 1.0)
		return
	var pfx := get_tech_primary_fx(tech_id, "", is_charged)
	spawn_glb_burst(parent, pos + Vector3(0.0, 0.45, 0.0), pfx, -1.0, 1.0)


static func spawn_telepipe_fx(parent: Node3D, pos: Vector3) -> void:
	spawn_glb_burst(parent, pos, FX_GLOBAL_TLP, 0.85, 1.1)


static func spawn_barta_wave(parent: Node3D, start_pos: Vector3, dir: Vector3, length_m: float = 9.5, is_charged: bool = false, duration: float = 0.72) -> Node3D:
	## Authentic Barta / Gibarta ground-traveling piercing ice spike wave (ef_tec_i_bar + ef_tec_i_fog/bgr).
	## ef_tec_i_bar is an opaque static 3D ice spike (ext ~1.78m Y); keep opaque depth draw while holding so it is clearly visible above floor.
	if parent == null:
		return null
	var d := Vector3(dir.x, 0.0, dir.z)
	if d.length_squared() < 0.0001:
		d = Vector3.FORWARD
	d = d.normalized()

	var wave := Node3D.new()
	wave.name = "BartaWave"
	wave.position = start_pos
	wave.set_meta("vfx_type", "barta_wave")
	wave.set_meta("is_charged", is_charged)
	parent.add_child(wave)

	var angles: Array = [-0.34, 0.0, 0.34] if is_charged else [0.0]
	var per_lane := 5 if is_charged else 6
	var lane_len := clampf(length_m, 3.0, 12.0)
	var bar_glb := get_fx_glb_path("ef_tec_i_bar")
	var ps := _get_packed_scene(bar_glb)
	var spike_count := 0

	spawn_glb_burst(parent, start_pos + d * 0.9 + Vector3(0.0, 0.12, 0.0), get_fx_glb_path("ef_tec_i_fog"), 0.50, 1.0)

	var all_mats: Array[StandardMaterial3D] = []
	for ang in angles:
		var lane_dir := d.rotated(Vector3.UP, ang)
		for idx in range(per_lane):
			var frac := float(idx + 1) / float(per_lane)
			var dist := 1.0 + frac * maxf(2.0, lane_len - 1.0)
			var delay := frac * 0.28
			var sp_holder := Node3D.new()
			sp_holder.name = "BartaSpike_%d_%d" % [spike_count, idx]
			sp_holder.position = lane_dir * dist + Vector3(0.0, 0.02, 0.0)
			sp_holder.rotation.y = atan2(lane_dir.x, lane_dir.z) + randf_range(-0.18, 0.18)
			var target_sc := Vector3(1.05, 0.85 + 0.35 * sin(frac * PI), 1.05)
			sp_holder.scale = Vector3(target_sc.x, 0.05, target_sc.z)
			if ps != null:
				var inst := ps.instantiate() as Node3D
				if inst != null:
					var mats := _prepare_fx_materials(inst, "ef_tec_i_bar")
					for m in mats:
						m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
						m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
						m.albedo_color = Color(0.88, 0.97, 1.0, 1.0)
						all_mats.append(m)
					_attach_effect_uv(inst, bar_glb)
					sp_holder.add_child(inst)
			else:
				var mi := MeshInstance3D.new()
				var cyl := CylinderMesh.new()
				cyl.top_radius = 0.04
				cyl.bottom_radius = 0.32
				cyl.height = 1.6
				mi.mesh = cyl
				mi.position.y = 0.8
				sp_holder.add_child(mi)
			wave.add_child(sp_holder)
			spike_count += 1
			var rise_tw := sp_holder.create_tween()
			rise_tw.tween_interval(delay)
			rise_tw.tween_property(sp_holder, "scale", target_sc, 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			if idx % 2 == 1:
				var fog_pos := start_pos + lane_dir * dist + Vector3(0.0, 0.15, 0.0)
				spawn_glb_burst(parent, fog_pos, get_fx_glb_path("ef_tec_i_bgr" if is_charged else "ef_tec_i_fog"), 0.45, 0.95)

	wave.set_meta("spike_count", spike_count)
	var life := maxf(0.55, duration)
	var cleanup_tw := wave.create_tween()
	cleanup_tw.tween_interval(life * 0.70)
	cleanup_tw.tween_callback(func():
		for m in all_mats:
			if is_instance_valid(m):
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	)
	var fade_tw := wave.create_tween()
	fade_tw.tween_interval(life * 0.72)
	for m in all_mats:
		fade_tw.parallel().tween_property(m, "albedo_color", Color(0.75, 0.92, 1.0, 0.0), maxf(0.12, life * 0.28))
	fade_tw.tween_callback(func():
		if is_instance_valid(wave):
			wave.queue_free()
	)
	return wave


static func spawn_lightning_strike(parent: Node3D, target_pos: Vector3, is_charged: bool = false) -> Node3D:
	if parent == null:
		return null
	var primary := get_fx_glb_path("ef_tec_t_zoex" if is_charged else "ef_tec_t_zonde")
	var bolt := spawn_glb_burst(parent, target_pos + Vector3(0.0, 0.15, 0.0), primary, -1.0, 1.1 if is_charged else 1.0)
	spawn_glb_burst(parent, target_pos + Vector3(0.0, 0.25, 0.0), get_fx_glb_path("ef_tec_t_zoko"), -1.0, 1.0)
	return bolt


static func spawn_grants_pillar(parent: Node3D, target_pos: Vector3, is_charged: bool = false) -> Node3D:
	if parent == null:
		return null
	var primary := get_fx_glb_path("ef_tec_l_reg" if is_charged else "ef_tec_l_grnz1")
	var pillar := spawn_glb_burst(parent, target_pos + Vector3(0.0, 0.10, 0.0), primary, -1.0, 1.1 if is_charged else 1.0)
	var sec := get_fx_glb_path("ef_tec_l_reg2" if is_charged else "ef_tec_l_grnz2")
	if not sec.is_empty():
		spawn_glb_burst(parent, target_pos + Vector3(0.0, 0.15, 0.0), sec, -1.0, 1.0)
	return pillar


static func spawn_equip_change_fx(parent: Node3D, pos: Vector3) -> void:
	spawn_glb_burst(parent, pos + Vector3(0.0, 0.7, 0.0), FX_GLOBAL_CHANGE, 0.45, 1.0)


static func spawn_weapon_pa_fx(parent: Node3D, weapon_category: String, pos: Vector3, yaw: float, step_idx: int = 0) -> void:
	if parent == null:
		return
	var cat_key := "Mech Gun" if weapon_category == "Mechgun" else weapon_category
	var arr: Array = PA_EFFECTS.get(cat_key, PA_EFFECTS["Saber"])
	var fx_name := str(arr[posmod(step_idx, arr.size())])
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	spawn_glb_burst(parent, pos + fwd * 1.1 + Vector3(0.0, 0.85, 0.0), FX_DIR + fx_name + ".glb", 0.36, 1.05, 2.4, true, yaw)


static func spawn_damage_number(parent: Node3D, pos: Vector3, text: String, color: Color = Color.WHITE) -> void:
	if parent == null:
		return
	var lbl := Label3D.new()
	lbl.text = text
	lbl.position = pos + Vector3(randf_range(-0.25, 0.25), 1.45, randf_range(-0.25, 0.25))
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 30
	lbl.outline_size = 6
	lbl.modulate = color
	parent.add_child(lbl)
	var tw := parent.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y + 1.1, 0.65)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.65)
	tw.chain().tween_callback(func():
		if is_instance_valid(lbl):
			lbl.queue_free()
	)


static func _attach_effect_driver(inst: Node3D, stem: String, fx_mats: Array[StandardMaterial3D], loop_anim: bool = false) -> Dictionary:
	var meta := get_effect_anim_meta(stem)
	if meta.is_empty():
		return {"has_bma_alpha": false}
	var bca_info: Dictionary = meta.get("bca", {})
	var bma_info: Dictionary = meta.get("bma", {})
	var btp_info: Dictionary = meta.get("btp", {})
	var bca_tracks: Dictionary = bca_info.get("tracks", {})
	var bma_spec: Dictionary = bma_info.get("materials", {})
	var btp_spec: Dictionary = btp_info.get("materials", {})
	if bca_tracks.is_empty() and bma_spec.is_empty() and btp_spec.is_empty():
		return {"has_bma_alpha": false}

	var drv := _EffectAnimDriver.new()
	drv.name = "EffectAnimDriver"
	drv.fps = float(meta.get("fps", 30.0))
	drv.frames = maxi(1, int(meta.get("frames", 1)))
	drv.loop = loop_anim
	drv.skel = _find_skel(inst)
	drv.bca_tracks = bca_tracks
	var queue: Array[Node] = [inst]
	while not queue.is_empty():
		var cur: Node = queue.pop_front()
		if cur is Node3D:
			drv.node_map[cur.name] = cur
		for ch in cur.get_children():
			queue.append(ch)

	var has_bma_alpha := false
	for mat in fx_mats:
		var mname := mat.resource_name
		if bma_spec.has(mname):
			var ms: Dictionary = bma_spec[mname]
			var a_arr: Array = ms.get("alpha", [])
			if not a_arr.is_empty():
				has_bma_alpha = true
			drv.bma_mats.append({
				"mat": mat,
				"base_col": mat.albedo_color,
				"alpha": a_arr,
				"color": ms.get("color", []),
			})
		if btp_spec.has(mname):
			var seq: Array = btp_spec[mname]
			var texs: Array = []
			for tp in seq:
				var p := str(tp)
				if not _btp_tex_cache.has(p):
					var btex := PSZAssetLoader.load_texture(p)
					if btex != null:
						_btp_tex_cache[p] = btex
				texs.append(_btp_tex_cache.get(p, null))
			if not texs.is_empty():
				drv.btp_mats.append({"mat": mat, "seq": seq, "texs": texs, "last_idx": -1})

	inst.add_child(drv)
	return {"has_bma_alpha": has_bma_alpha}


static func spawn_glb_burst(parent: Node3D, pos: Vector3, glb_path: String, duration: float = -1.0, scale_f: float = 1.0, _max_extent: float = 0.0, use_yaw: bool = false, yaw: float = 0.0) -> Node3D:
	if parent == null:
		return null
	# Prune dead bursts & cap active 3D VFX bursts so WebGL 2.0 / headless stays smooth
	var i := _active_bursts.size() - 1
	while i >= 0:
		if not is_instance_valid(_active_bursts[i]):
			_active_bursts.remove_at(i)
		i -= 1
	while _active_bursts.size() >= MAX_ACTIVE_BURSTS:
		var old: Node3D = _active_bursts.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var n := Node3D.new()
	n.position = pos
	var stem := glb_path.get_file().get_basename()
	var eff_dur := get_retail_effect_duration(stem, 0.45, duration)
	n.set_meta("fx_stem", stem)
	n.set_meta("fx_duration", eff_dur)
	var final_scale := maxf(0.05, scale_f)
	n.set_meta("fx_scale", final_scale)
	var fx_mats: Array[StandardMaterial3D] = []
	var pivot: BillboardPivot = null
	var has_bma_alpha := false
	var ps := _get_packed_scene(glb_path)
	if ps != null:
		var inst := ps.instantiate() as Node3D
		if inst != null:
			var aabb := _get_effect_aabb(glb_path, inst)
			var bottom_y := n.position.y + aabb.position.y * final_scale
			if bottom_y < 0.04 and absf(aabb.position.y) < 3.0:
				n.position.y += (0.04 - bottom_y)
			var bb_mode := get_effect_billboard_mode(stem, aabb)
			if bb_mode != "none":
				pivot = BillboardPivot.new()
				pivot.name = "BillboardPivot"
				pivot.billboard_mode = bb_mode
				pivot.z_roll = randf() * TAU if EFFECT_RANDOM_Z_ROLL.has(stem) else 0.0
				pivot.add_child(inst)
				n.add_child(pivot)
			else:
				n.add_child(inst)
				if use_yaw:
					n.rotation.y = yaw
			fx_mats = _prepare_fx_materials(inst, stem)
			_attach_effect_uv(inst, glb_path)
			var drv_info := _attach_effect_driver(inst, stem, fx_mats, LOOPING_AURA_EFFECTS.has(stem))
			has_bma_alpha = bool(drv_info.get("has_bma_alpha", false))
	n.scale = Vector3.ONE * final_scale
	parent.add_child(n)
	if pivot != null:
		pivot.align_to_camera()
	_active_bursts.append(n)
	var tw := n.create_tween()
	if not has_bma_alpha and not fx_mats.is_empty():
		tw.set_parallel(true)
		var fade_delay := eff_dur * 0.65
		var fade_dur := maxf(0.06, eff_dur - fade_delay)
		for m in fx_mats:
			var target_col := Color(m.albedo_color.r, m.albedo_color.g, m.albedo_color.b, 0.0)
			tw.tween_property(m, "albedo_color", target_col, fade_dur).set_delay(fade_delay)
	else:
		tw.tween_interval(eff_dur)
	tw.chain().tween_callback(func():
		_active_bursts.erase(n)
		if is_instance_valid(n):
			n.queue_free()
	)
	return n


static func spawn_projectile(
	parent: Node3D,
	start_pos: Vector3,
	target_pos: Vector3,
	color: Color,
	on_arrive: Callable,
	glb_path: String = FX_BULLET,
	duration: float = 0.26,
	impact_glb: String = FX_EXPLOSION,
) -> void:
	if parent == null:
		if on_arrive.is_valid():
			on_arrive.call()
		return
	var n := Node3D.new()
	n.position = start_pos + Vector3(0.0, 1.0, 0.0)
	var dest := target_pos + Vector3(0.0, 0.9, 0.0)
	var proj_stem := glb_path.get_file().get_basename()
	var bb_mode := "none"
	var pivot: BillboardPivot = null
	var ps := _get_packed_scene(glb_path)
	if ps != null:
		var inst := ps.instantiate() as Node3D
		if inst != null:
			var aabb := _get_effect_aabb(glb_path, inst)
			n.scale = Vector3.ONE
			bb_mode = get_effect_billboard_mode(proj_stem, aabb)
			if bb_mode != "none":
				pivot = BillboardPivot.new()
				pivot.name = "BillboardPivot"
				pivot.billboard_mode = bb_mode
				pivot.add_child(inst)
				n.add_child(pivot)
			else:
				n.add_child(inst)
			var pmats := _prepare_fx_materials(inst, proj_stem)
			_attach_effect_uv(inst, glb_path)
			_attach_effect_driver(inst, proj_stem, pmats, true)
	else:
		var mi := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.22
		sp.height = 0.44
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sp.material = mat
		mi.mesh = sp
		n.add_child(mi)
	parent.add_child(n)
	if pivot != null:
		pivot.align_to_camera()
	var dir := dest - n.position
	if bb_mode == "none" and Vector2(dir.x, dir.z).length_squared() > 0.001:
		n.rotation.y = atan2(dir.x, dir.z)
	var tw := n.create_tween()
	tw.tween_property(n, "position", dest, duration)
	tw.tween_callback(func():
		if is_instance_valid(parent):
			spawn_glb_burst(parent, dest, impact_glb, -1.0, 1.0)
		if on_arrive.is_valid():
			on_arrive.call()
		if is_instance_valid(n):
			n.queue_free()
	)


static func spawn_photon_blast_summon(parent: Node3D, pos: Vector3, pb_name: String) -> void:
	if parent == null:
		return
	var pair: Array = PB_MODELS.get(pb_name, PB_MODELS["Flozir"])
	var glb_path := str(pair[0])
	var anim_path := str(pair[1])
	var root := Node3D.new()
	root.position = pos + Vector3(0.0, 0.5, 0.0)
	root.scale = Vector3.ONE * 1.45
	var inst := PSZAssetLoader.instantiate_model(glb_path)
	if inst != null:
		root.add_child(inst)
		var skel := _find_skel(inst)
		if skel != null and skel.get_parent() != null:
			var lib := PSZAssetLoader.load_animation_library(anim_path)
			if lib != null and not lib.get_animation_list().is_empty():
					var ap := AnimationPlayer.new()
					skel.get_parent().add_child(ap)
					ap.add_animation_library("pb", lib)
					ap.play("pb/" + str(lib.get_animation_list()[0]))
	parent.add_child(root)
	var tw := parent.create_tween()
	tw.tween_property(root, "rotation:y", TAU, 1.4)
	tw.tween_callback(func():
		if is_instance_valid(root):
			root.queue_free()
	)


static func _find_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var f := _find_skel(c)
		if f != null:
			return f
	return null
