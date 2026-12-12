// Level 4 hand-painted albedo detail (#1031), same maths as l1_detail.gdshaderinc but for 2048 px sheets; shared by l4_comic_detail.gdshader and l4_b08_detail.gdshader.
// Palette rule: albedo = albedo_color * mix(1, tex / mean(tex), strength). The texture only adds value/hue
// variation around the zone colour; it is applied before light(), so banding, halftone, ink and specular
// are untouched. With detail_strength = detail_floor_strength = 0 nothing is sampled and the shader renders
// exactly as before.
//
// Two modes:
//  * world mode (greybox CSG boxes, no UVs): walls read the trim-sheet band by world position (u along the
//    wall, v = height), up-facing faces read detail_floor_tex.
//  * uv mode (glb kit pieces): UV is in metres, u along the face and v = metres up on walls (x/y of the
//    face on tops); the shader maps it into one band of the trim sheet. v tiles inside the band (mirrored
//    when detail_mirror, so a band that is not seamless vertically still has no seam).
// detail_flat_only: only up-facing faces get the texture (sand: vertical dune/ramp sides stay plain).
group_uniforms detail;
uniform sampler2D detail_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_floor_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool detail_uv_mode = false;
uniform bool detail_flat_only = false;
uniform bool detail_mirror = false;
uniform float detail_strength : hint_range(0.0, 1.0) = 0.0;
uniform float detail_floor_strength : hint_range(0.0, 1.0) = 0.0;
uniform float detail_hue : hint_range(0.0, 1.0) = 0.3;
uniform vec3 detail_mean = vec3(0.5);
uniform vec3 detail_floor_mean = vec3(0.5);
// pixel rows (top, bottom) of the band inside the 1024 px sheet, and how many pixels make one metre
uniform vec2 detail_band_px = vec2(0.0, 2048.0);
uniform float detail_ppm = 300.0;
uniform float detail_sheet_px = 2048.0;
uniform float detail_floor_tile_m = 5.0;

vec3 l4_detail_rgb(vec3 t, vec3 mean_c) {
	const vec3 LW = vec3(0.2126, 0.7152, 0.0722);
	float l = dot(t, LW) / max(dot(mean_c, LW), 1e-4);
	vec3 rgb = t / max(mean_c, vec3(1e-4));
	return min(mix(vec3(l), rgb, detail_hue), vec3(1.6));
}

vec3 l4_detail(vec3 col, vec3 wp, vec3 wn, vec2 uv) {
	bool up = wn.y > 0.7;
	if (detail_uv_mode) {
		if (detail_strength <= 0.0 || (detail_flat_only && !up)) {
			return col;
		}
		vec2 m = vec2(uv.x, 1.0 - uv.y);
		float band_m = max(detail_band_px.y - detail_band_px.x, 1.0) / detail_ppm;
		vec2 t = vec2(m.x * detail_ppm / detail_sheet_px, m.y / band_m);
		float f = detail_mirror ? 1.0 - abs(fract(t.y * 0.5) * 2.0 - 1.0) : fract(t.y);
		float v = mix(detail_band_px.y, detail_band_px.x, f) / detail_sheet_px;
		float vs = (detail_band_px.y - detail_band_px.x) / detail_sheet_px;
		vec2 gx = vec2(dFdx(t.x), dFdx(t.y) * vs);
		vec2 gy = vec2(dFdy(t.x), dFdy(t.y) * vs);
		vec3 d = l4_detail_rgb(textureGrad(detail_tex, vec2(t.x, v), gx, gy).rgb, detail_mean);
		return col * mix(vec3(1.0), d, detail_strength);
	}
	if (up) {
		if (detail_floor_strength <= 0.0) {
			return col;
		}
		vec3 d = l4_detail_rgb(texture(detail_floor_tex, wp.xz / detail_floor_tile_m).rgb, detail_floor_mean);
		return col * mix(vec3(1.0), d, detail_floor_strength);
	}
	if (detail_strength <= 0.0 || wn.y < -0.7) {
		return col;
	}
	float along = abs(wn.x) > abs(wn.z) ? wp.z : wp.x;
	float band_m = max(detail_band_px.y - detail_band_px.x, 1.0) / detail_ppm;
	vec2 t = vec2(along * detail_ppm / detail_sheet_px, wp.y / band_m);
	float f = detail_mirror ? 1.0 - abs(fract(t.y * 0.5) * 2.0 - 1.0) : fract(t.y);
	float v = mix(detail_band_px.y, detail_band_px.x, f) / detail_sheet_px;
	float vs = (detail_band_px.y - detail_band_px.x) / detail_sheet_px;
	vec2 gx = vec2(dFdx(t.x), dFdx(t.y) * vs);
	vec2 gy = vec2(dFdy(t.x), dFdy(t.y) * vs);
	vec3 d = l4_detail_rgb(textureGrad(detail_tex, vec2(t.x, v), gx, gy).rgb, detail_mean);
	return col * mix(vec3(1.0), d, detail_strength);
}
