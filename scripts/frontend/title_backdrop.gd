class_name PSZTitleBackdrop
extends Node3D
## 3D Cinematic Phantasy Star Zero Title Backdrop ported from kion-dgl/psz-godot:
##   - Deep twilight cosmos (#05051a) with 3,420 twinkling multi-color stars + 16 additive nebulae
##   - Rim-lit Moon + additive blue Halo behind the Celestial Pillar
##   - Atmospheric purple horizon ridge plane + custom-shader rocky foreground illuminated by the beam
##   - Real ROM dstitle.glb split into Clouds (dstitle_2/3) and Celestial Light Beam/Waves (dstitle_4/5/6)
##     with continuous animated UV scroll!

const CONFIG_PATH := "res://assets/title/title-config.json"
const ASSET_BASE := "res://assets/title/"
const GLB_PATH := "res://assets/models/title/dstitle.glb"

const SURFACE_TO_NAME := {
	0: "dstitle_2",
	1: "dstitle_3",
	2: "dstitle_4",
	3: "dstitle_5",
	4: "dstitle_6",
}
const CLOUD_GROUP := ["dstitle_2", "dstitle_3"]
const LIGHT_GROUP := ["dstitle_4", "dstitle_5", "dstitle_6"]
const LIGHT_GROUP_RENDER_PRIORITY := 10

var _moon: MeshInstance3D
var _glb_clouds: Node3D
var _glb_light: Node3D
var _nebulae: Node3D
var _stars: MultiMeshInstance3D
var _scroll_targets: Array[Dictionary] = []


func _ready() -> void:
	var config := _load_config()
	if config.is_empty():
		return
	_build_camera_and_scenery()
	_build_environment(config)
	_build_moon_lights(config)
	_populate_group(_glb_clouds, CLOUD_GROUP, -1, config)
	_populate_group(_glb_light, LIGHT_GROUP, LIGHT_GROUP_RENDER_PRIORITY, config)
	_build_nebulae(config)
	_build_stars(config)


func _process(delta: float) -> void:
	for t in _scroll_targets:
		var mat: BaseMaterial3D = t["mat"]
		var s: Vector2 = t["speed"]
		var off := mat.uv1_offset
		off.x = fposmod(off.x + s.x * delta, 1.0)
		off.y = fposmod(off.y + s.y * delta, 1.0)
		mat.uv1_offset = off


func _load_config() -> Dictionary:
	var parsed: Variant = PSZAssetLoader.load_json(CONFIG_PATH)
	return parsed if parsed is Dictionary else {}


func _vec3(arr: Variant) -> Vector3:
	return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))


func _load_tex(tex_name: String) -> Texture2D:
	return PSZAssetLoader.load_texture(ASSET_BASE + tex_name)


func _build_camera_and_scenery() -> void:
	var cam := Camera3D.new()
	cam.position = Vector3(0.0, -59.0, 124.0)
	cam.fov = 45.0
	cam.near = 0.1
	cam.far = 2000.0
	cam.current = true
	add_child(cam)

	# Moon Sphere
	_moon = MeshInstance3D.new()
	var m_mesh := SphereMesh.new()
	m_mesh.radius = 28.0
	m_mesh.height = 56.0
	m_mesh.radial_segments = 64
	m_mesh.rings = 32
	_moon.mesh = m_mesh
	var m_mat := StandardMaterial3D.new()
	m_mat.albedo_texture = _load_tex("moon.png")
	m_mat.emission_enabled = true
	m_mat.emission = Color(0.023, 0.023, 0.078, 1.0)
	m_mat.roughness = 1.0
	m_mat.metallic = 0.0
	_moon.material_override = m_mat
	_moon.position = Vector3(0.0, 8.0, -25.0)
	add_child(_moon)

	# Blue Halo behind Moon
	var halo := MeshInstance3D.new()
	var h_mesh := QuadMesh.new()
	h_mesh.size = Vector2(90.0, 90.0)
	halo.mesh = h_mesh
	var h_mat := StandardMaterial3D.new()
	h_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	h_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	h_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	h_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	h_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	h_mat.albedo_texture = _load_tex("halo.png")
	h_mat.render_priority = -16
	halo.material_override = h_mat
	halo.position = Vector3(0.0, 8.0, -27.0)
	add_child(halo)

	# Layered Atmospheric Horizon Plane
	var horizon := MeshInstance3D.new()
	var hor_mesh := QuadMesh.new()
	hor_mesh.size = Vector2(240.0, 135.0)
	horizon.mesh = hor_mesh
	var hor_mat := StandardMaterial3D.new()
	hor_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hor_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hor_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	hor_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	hor_mat.albedo_texture = _load_tex("horizon.png")
	hor_mat.render_priority = -5
	horizon.material_override = hor_mat
	horizon.position = Vector3(0.0, -60.0, 0.0)
	add_child(horizon)

	# Rocky Ground Plane with Beam Pool Shader
	var ground := MeshInstance3D.new()
	var g_mesh := PlaneMesh.new()
	g_mesh.size = Vector2(1400.0, 700.0)
	ground.mesh = g_mesh
	var g_mat := ShaderMaterial.new()
	g_mat.shader = load("res://scripts/frontend/shaders/title_ground.gdshader") as Shader
	g_mat.render_priority = -10
	g_mat.set_shader_parameter("rock_tex", _load_tex("rock.png"))
	g_mat.set_shader_parameter("tiles", 24.0)
	g_mat.set_shader_parameter("ambient_amount", 0.45)
	g_mat.set_shader_parameter("key_color", Color(0.749, 0.815, 1.0, 1.0))
	g_mat.set_shader_parameter("key_intensity", 1.2)
	g_mat.set_shader_parameter("key_dir", Vector3(0.25, 0.9, 0.35))
	g_mat.set_shader_parameter("beam_pos", Vector3(0.0, -100.0, 0.0))
	g_mat.set_shader_parameter("beam_color", Color(0.729, 0.863, 1.0, 1.0))
	g_mat.set_shader_parameter("beam_intensity", 3.2)
	g_mat.set_shader_parameter("beam_radius", 110.0)
	g_mat.set_shader_parameter("fog_near", 280.0)
	g_mat.set_shader_parameter("fog_far", 820.0)
	g_mat.set_shader_parameter("fog_alpha_end_frac", 0.6)
	g_mat.set_shader_parameter("fog_color", Color(0.165, 0.094, 0.314, 1.0))
	ground.material_override = g_mat
	ground.position = Vector3(0.0, -104.0, -200.0)
	add_child(ground)

	_glb_clouds = Node3D.new()
	_glb_clouds.position = Vector3(0.0, 16.0, 0.0)
	add_child(_glb_clouds)

	_glb_light = Node3D.new()
	_glb_light.position = Vector3(0.0, -27.0, 0.0)
	_glb_light.scale = Vector3(0.8, 0.8, 0.8)
	add_child(_glb_light)

	_nebulae = Node3D.new()
	add_child(_nebulae)

	_stars = MultiMeshInstance3D.new()
	add_child(_stars)


func _build_environment(config: Dictionary) -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("05051a")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(str(config["ambient"]["color"]))
	e.ambient_light_energy = float(config["ambient"]["intensity"])
	env.environment = e
	add_child(env)


func _build_moon_lights(config: Dictionary) -> void:
	for L in config["moon"]["lights"]:
		var light := DirectionalLight3D.new()
		light.light_color = Color(str(L["color"]))
		light.light_energy = float(L["intensity"])
		light.position = _vec3(L["fromPos"])
		add_child(light)
		light.look_at(_moon.position, Vector3.UP)


func _populate_group(parent: Node3D, keep_names: Array, priority: int, config: Dictionary) -> void:
	var packed := PSZAssetLoader.load_model_packed(GLB_PATH)
	if packed == null:
		return
	if packed == null:
		return
	var instance := packed.instantiate() as Node3D
	parent.add_child(instance)
	_split_merged_surfaces(instance)

	var scrolls: Dictionary = config["glb"]["defaultScrollPerNode"]
	for mi in _walk_mesh_instances(instance):
		var keep: bool = keep_names.has(mi.name)
		mi.visible = keep
		if not keep:
			continue
		_prepare_layer_material(mi, priority)
		_register_scroll(mi, scrolls)


func _split_merged_surfaces(root: Node) -> void:
	var source: MeshInstance3D = null
	for mi in _walk_mesh_instances(root):
		if mi.mesh != null and mi.mesh.get_surface_count() > 1:
			source = mi
			break
	if source == null:
		return
	var source_mesh: Mesh = source.mesh
	var host: Node = source.get_parent()
	for i in source_mesh.get_surface_count():
		var mat: Material = source_mesh.surface_get_material(i)
		var new_mesh := ArrayMesh.new()
		new_mesh.add_surface_from_arrays(
			source_mesh.surface_get_primitive_type(i),
			source_mesh.surface_get_arrays(i),
		)
		if mat != null:
			new_mesh.surface_set_material(0, mat)
		var split := MeshInstance3D.new()
		split.mesh = new_mesh
		split.name = SURFACE_TO_NAME.get(i, "surface_%d" % i)
		host.add_child(split)
	source.queue_free()


func _prepare_layer_material(mi: MeshInstance3D, priority: int) -> void:
	var mat := _ensure_override_material(mi) as BaseMaterial3D
	if mat == null:
		return
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mat.texture_repeat = true
	if priority != -1:
		mat.render_priority = priority


func _register_scroll(mi: MeshInstance3D, scrolls: Dictionary) -> void:
	if not scrolls.has(mi.name):
		return
	var s: Dictionary = scrolls[mi.name]
	var sx := float(s["scrollX"])
	var sy := float(s["scrollY"])
	if is_zero_approx(sx) and is_zero_approx(sy):
		return
	var mat: Material = _ensure_override_material(mi)
	if mat == null or not (mat is BaseMaterial3D):
		return
	_scroll_targets.append({"mat": mat, "speed": Vector2(sx, sy)})


func _ensure_override_material(mi: MeshInstance3D) -> Material:
	var mat: Material = mi.get_surface_override_material(0)
	if mat != null:
		return mat
	if mi.mesh == null:
		return null
	mat = mi.mesh.surface_get_material(0)
	if mat == null:
		return null
	var dup := mat.duplicate() as Material
	mi.set_surface_override_material(0, dup)
	return dup


func _build_nebulae(config: Dictionary) -> void:
	var tex := _load_tex("nebula.png")
	for n in config["nebulae"]:
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = tex
		mat.albedo_color = Color(str(n["color"]))
		mat.albedo_color.a = float(n["opacity"])
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.disable_receive_shadows = true
		mat.render_priority = -25
		var quad := QuadMesh.new()
		var s := float(n["size"])
		quad.size = Vector2(s, s)
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = mat
		mi.position = _vec3(n["pos"])
		_nebulae.add_child(mi)


func _build_stars(config: Dictionary) -> void:
	var cfg: Dictionary = config["stars"]
	var env: Dictionary = cfg["envelope"]
	var total := int(cfg["staticCount"]) + int(cfg["sparkleCount"])
	var palette: Array[Color] = []
	for p in cfg["palette"]:
		palette.append(Color(str(p)))

	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/frontend/shaders/title_stars.gdshader") as Shader
	mat.render_priority = -20

	var star_mesh := QuadMesh.new()
	star_mesh.size = Vector2.ONE
	star_mesh.material = mat

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = star_mesh
	mm.instance_count = total

	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	var x_range := float(env["x"])
	var y_lo := float(env["yLo"])
	var y_hi := float(env["yHi"])
	var z_lo := float(env["zMin"])
	var z_hi := float(env["zMax"])
	for i in range(total):
		var pos := Vector3(
			rng.randf_range(-x_range * 0.5, x_range * 0.5),
			rng.randf_range(y_lo, y_hi),
			rng.randf_range(z_lo, z_hi),
		)
		var is_sparkle := i >= int(cfg["staticCount"])
		var roll := rng.randf()
		var pixels := rng.randf_range(1.0, 1.8) if roll < 0.7 else rng.randf_range(2.0, 3.0)
		if roll >= 0.95:
			pixels = rng.randf_range(3.5, 5.0)
		if is_sparkle:
			pixels = 4.0
		var inst_scale := pixels * 0.2071
		mm.set_instance_custom_data(i, Color(1.0 if is_sparkle else 0.0, rng.randf(), 0.0, 0.0))
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * inst_scale), pos))
		mm.set_instance_color(i, palette[rng.randi() % palette.size()])

	_stars.multimesh = mm


func _walk_mesh_instances(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	_walk_recursive(root, out)
	return out


func _walk_recursive(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for child in node.get_children():
		_walk_recursive(child, out)
