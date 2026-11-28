// Mirrored-repeat UV folding & repeat helper, shared by effect/trap shaders.
// Note: psz-godot-port's glb_writer already bakes 2x mirrored tiles into PNGs on
// flip_s/flip_t axes and halves UVs; use mirror_x/mirror_y = false on pre-baked
// GLB textures and true only on unbaked textures.

float mirror_coord(float c, float half_texel) {
	float m = mod(c, 2.0);
	float r = m < 1.0 ? m : 2.0 - m;
	return clamp(r, half_texel, 1.0 - half_texel);
}

vec2 mirror_uv(vec2 uv, vec2 half_texel, bool mirror_x, bool mirror_y) {
	if (mirror_x) {
		uv.x = mirror_coord(uv.x, half_texel.x);
	}
	if (mirror_y) {
		uv.y = mirror_coord(uv.y, half_texel.y);
	}
	return uv;
}
