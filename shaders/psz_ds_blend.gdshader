shader_type spatial;
render_mode cull_disabled, blend_add, depth_draw_never, unshaded;

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform vec4 tint_color : source_color = vec4(0.35, 0.85, 1.0, 0.85);
uniform vec2 uv_scroll = vec2(0.0, -0.45);

void fragment() {
	vec4 tex = texture(albedo_tex, UV + uv_scroll * TIME);
	ALBEDO = tex.rgb * COLOR.rgb * tint_color.rgb;
	ALPHA = tex.a * tint_color.a;
}
