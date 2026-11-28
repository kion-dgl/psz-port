class_name PSZStageUVAnimator
extends Node
## Authentic 1:1 Retail PSZ Stage Texture UV Animator (Nitro BTA0 / NSBTA SRT0).
## Driven by res://data/animations/stage_uv_anims.json (157 animated rooms, 224 materials:
## Gurhacia Valley B waterfalls, Dairon City Plaza waves & holosigns, Teleporter water, Makara lava, etc.).

const UV_DATA_PATH := "res://data/animations/stage_uv_anims.json"
const EFFECT_UV_DATA_PATH := "res://data/animations/effect_uv_anims.json"

static var _cache: Dictionary = {}
static var _loaded: bool = false
static var _effect_cache: Dictionary = {}
static var _effect_loaded: bool = false

var _room_id: String = ""
var _frames: float = 60.0
var _fps: float = 60.0
var _time: float = 0.0
var _tracks: Array[Dictionary] = []  # [{ "mat": BaseMaterial3D, "chans": Dictionary, "base_uv": Vector3 }]


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var parsed: Variant = PSZAssetLoader.load_json(UV_DATA_PATH)
	if parsed is Dictionary:
		_cache = parsed as Dictionary


static func _ensure_room_zone(room_id: String) -> void:
	_ensure_loaded()
	if not _cache.has(room_id) and not PSZAssetLoader.is_bundled_mode() and room_id.length() >= 3 and room_id.begins_with("s"):
		var zc := room_id.substr(1, 2)
		PSZAssetLoader.ensure_stage_uv_zone(zc)
		var parsed: Variant = PSZAssetLoader.load_json(UV_DATA_PATH)
		if parsed is Dictionary:
			_cache = parsed as Dictionary


static func has_room_anim(room_id: String) -> bool:
	_ensure_room_zone(room_id)
	return _cache.has(room_id)


static func get_animated_room_count() -> int:
	_ensure_loaded()
	return _cache.size()


static func _ensure_effect_loaded() -> void:
	if _effect_loaded:
		return
	_effect_loaded = true
	var parsed: Variant = PSZAssetLoader.load_json(EFFECT_UV_DATA_PATH)
	if parsed is Dictionary:
		_effect_cache = parsed as Dictionary


static func attach_effect(fx_root: Node3D, effect_stem: String) -> PSZStageUVAnimator:
	_ensure_effect_loaded()
	if fx_root == null or not _effect_cache.has(effect_stem):
		return null
	var spec: Dictionary = _effect_cache[effect_stem]
	var mats_spec: Dictionary = spec.get("materials", {})
	if mats_spec.is_empty():
		return null
	return attach_custom(fx_root, mats_spec, float(spec.get("frames", 30.0)), float(spec.get("fps", 30.0)), effect_stem)


static func attach_to_room(room_root: Node3D, room_id: String) -> PSZStageUVAnimator:
	_ensure_room_zone(room_id)
	if room_root == null or not _cache.has(room_id):
		return null
	var spec: Dictionary = _cache[room_id]
	var mats_spec: Dictionary = spec.get("materials", {})
	if mats_spec.is_empty():
		return null
	return attach_custom(room_root, mats_spec, float(spec.get("frames", 60.0)), float(spec.get("fps", 30.0)), room_id)


static func attach_custom(room_root: Node3D, mats_spec: Dictionary, frames: float = 30.0, fps: float = 30.0, tag: String = "custom") -> PSZStageUVAnimator:
	if room_root == null or mats_spec.is_empty():
		return null
	var anim := PSZStageUVAnimator.new()
	anim.name = "StageUVAnimator"
	anim._room_id = tag
	anim._frames = maxf(1.0, frames)
	anim._fps = maxf(1.0, fps)

	# Walk all MeshInstance3D nodes under room_root and bind matching materials
	var queue: Array[Node] = [room_root]
	var dup_cache: Dictionary = {}  # orig_mat_id -> BaseMaterial3D
	while not queue.is_empty():
		var cur: Node = queue.pop_front()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				for s in range(mi.mesh.get_surface_count()):
					var mat := mi.get_active_material(s)
					if mat == null:
						continue
					var mname := mat.resource_name
					if not mats_spec.has(mname):
						continue
					if mat is BaseMaterial3D:
						var key := "%d_%s" % [mat.get_instance_id(), mname]
						var target_mat: BaseMaterial3D
						if dup_cache.has(key):
							target_mat = dup_cache[key] as BaseMaterial3D
						else:
							target_mat = (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
							if mname == "0_fire":
								target_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
							dup_cache[key] = target_mat
							anim._tracks.append({
								"mat": target_mat,
								"chans": mats_spec[mname],
								"base_uv": target_mat.uv1_offset,
								"base_scale": target_mat.uv1_scale,
							})
						mi.set_surface_override_material(s, target_mat)
		for ch in cur.get_children():
			queue.append(ch)

	if anim._tracks.is_empty():
		anim.queue_free()
		return null
	room_root.add_child(anim)
	anim._apply_tracks()
	return anim


func get_bound_track_count() -> int:
	return _tracks.size()


func set_channel_const(mat_name: String, chan_name: String, value: float) -> void:
	for tr in _tracks:
		var mat := tr["mat"] as BaseMaterial3D
		if mat != null and mat.resource_name == mat_name:
			var chans: Dictionary = tr["chans"]
			chans[chan_name] = {"keys": [value]}
	_apply_tracks()


func get_bound_chans(mat_name: String) -> Dictionary:
	for tr in _tracks:
		var mat := tr["mat"] as BaseMaterial3D
		if mat != null and mat.resource_name == mat_name:
			return tr["chans"] as Dictionary
	return {}


func set_material_unshaded(mat_name: String) -> void:
	for tr in _tracks:
		var mat := tr["mat"] as BaseMaterial3D
		if mat != null and mat.resource_name == mat_name:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func set_material_albedo_color(mat_name: String, col: Color) -> void:
	for tr in _tracks:
		var mat := tr["mat"] as BaseMaterial3D
		if mat != null and mat.resource_name == mat_name:
			mat.albedo_color = col


func configure_beam_material(mat_name: String, additive: bool = false) -> void:
	for tr in _tracks:
		var mat := tr["mat"] as BaseMaterial3D
		if mat != null and mat.resource_name == mat_name:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			if additive:
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
				mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED


func _process(delta: float) -> void:
	if _tracks.is_empty():
		return
	_time += delta
	_apply_tracks()


func _apply_tracks() -> void:
	if _tracks.is_empty():
		return
	var dur := _frames / _fps
	var phase := fposmod(_time, dur) / dur if dur > 0.0 else 0.0
	var cur_frame := fposmod(_time * _fps, _frames)

	for tr in _tracks:
		var mat := tr["mat"] as BaseMaterial3D
		if mat == null:
			continue
		var chans: Dictionary = tr["chans"]
		var uv: Vector3 = tr["base_uv"]
		if chans.has("trans_s"):
			# Nitro 3D SRT0 applies S' = S - trans_s (no S-axis flip in glTF/Godot),
			# whereas T' = T - trans_t combined with glTF V = 1 - T cancels to V' = V + trans_t.
			var sx_mul := 0.5 if bool(chans.get("mirror_s", false)) else 1.0
			uv.x = fposmod(-_eval_chan(chans["trans_s"], _time, phase, cur_frame) * sx_mul, 1.0)
		if chans.has("trans_t"):
			var sy_mul := 0.5 if bool(chans.get("mirror_t", false)) else 1.0
			uv.y = fposmod(_eval_chan(chans["trans_t"], _time, phase, cur_frame) * sy_mul, 1.0)
		mat.uv1_offset = uv
		if chans.has("scale_s") or chans.has("scale_t"):
			var sc: Vector3 = tr["base_scale"]
			if chans.has("scale_s"):
				sc.x = _eval_chan(chans["scale_s"], _time, phase, cur_frame)
			if chans.has("scale_t"):
				sc.y = _eval_chan(chans["scale_t"], _time, phase, cur_frame)
			mat.uv1_scale = sc


static func _eval_chan(c: Dictionary, t: float, phase: float, cur_frame: float) -> float:
	if c.has("linear"):
		var lin: Array = c["linear"]
		if lin.size() >= 2:
			return fposmod(float(lin[0]) + float(lin[1]) * t, 1.0)
	if c.has("rle"):
		var rle: Array = c["rle"]
		var acc := 0.0
		for seg in rle:
			acc += float(seg[1])
			if cur_frame < acc:
				return float(seg[0])
		if not rle.is_empty():
			return float(rle[rle.size() - 1][0])
	if c.has("keys"):
		var keys: Array = c["keys"]
		var n := keys.size()
		if n == 1:
			return float(keys[0])
		elif n > 1:
			var fidx := phase * float(n - 1)
			var i0 := clampi(int(floor(fidx)), 0, n - 2)
			var frac := fidx - float(i0)
			return lerpf(float(keys[i0]), float(keys[i0 + 1]), frac)
	return 0.0
