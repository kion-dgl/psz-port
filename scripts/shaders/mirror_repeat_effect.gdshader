shader_type spatial;
// Unshaded double-sided alpha-cutout shader for PSZ traps & sprite effects.
// Supports radial sweep reveal (Needler o0c_clay1), UV scrolling (Needler sweep fan,
// Bear Trap prongs o0c_torabasami), and selective spike/gas hiding while keeping
// horizontal floor rails visible (Needle o0c_needle & Poison o0c_poisonm).
render_mode unshaded, cull_disabled;

#include "res://scripts/shaders/mirror_repeat.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_nearest, repeat_enable;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec2 uv_offset = vec2(0.0, 0.0);
uniform bool mirror_x = false;
uniform bool mirror_y = false;
uniform float alpha_scissor = 0.5;
uniform vec4 albedo_tint : source_color = vec4(1.0);
uniform float visibility_alpha = 1.0;
// Optional radial reveal for the Needler sweep effect (negative = disabled).
uniform float reveal_radius = -1.0;
// Keep horizontal floor rails visible while toggling vertical spikes/gas via visibility_alpha.
uniform bool preserve_horizontal_faces = false;
// Offset V on original needle spike faces if exported shifted from rail band.
uniform float needle_spike_v_offset = 0.0;
varying float needle_face;
varying vec3 local_position;
varying vec2 local_xz;

void vertex() {
	needle_face = (abs(needle_spike_v_offset) > 0.001 && UV.y > 0.83) ? 1.0 : 0.0;
	local_xz = VERTEX.xz;
	local_position = VERTEX;
}

void fragment() {
	if (reveal_radius >= 0.0 && length(local_xz) > reveal_radius) {
		discard;
	}
	vec2 uv = UV * uv_scale + uv_offset;
	if (needle_face > 0.5) {
		uv.y += needle_spike_v_offset;
	}
	vec2 half_texel = 0.5 / vec2(textureSize(albedo_texture, 0));
	uv = mirror_uv(uv, half_texel, mirror_x, mirror_y);
	vec4 tex = texture(albedo_texture, uv);
	ALBEDO = tex.rgb * albedo_tint.rgb;
	vec3 face_normal = normalize(cross(dFdx(local_position), dFdy(local_position)));
	float surface_visibility = (preserve_horizontal_faces && abs(face_normal.y) > 0.5) ? 1.0 : visibility_alpha;
	ALPHA = tex.a * albedo_tint.a * surface_visibility;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;
}
