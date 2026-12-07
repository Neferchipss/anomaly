shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// Procedural comic-book muzzle flash shader (no photo textures).
// Renders either a radial spiky starburst (is_axial = 0) or an elongated forward
// barrel lance with jagged flame barbs (is_axial = 1), framed in art-bible ink (#141012).

group_uniforms shape;
uniform float is_axial : hint_range(0.0, 1.0) = 0.0;
uniform float spike_count : hint_range(3.0, 12.0) = 5.0;
uniform float spike_sharpness : hint_range(0.2, 1.0) = 0.62;
uniform float inner_radius : hint_range(0.05, 0.5) = 0.22;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float seed : hint_range(0.0, 100.0) = 0.0;
uniform float ink_width : hint_range(0.01, 0.14) = 0.065;

group_uniforms colors;
uniform vec3 core_color : source_color = vec3(1.0, 0.97, 0.84);
uniform vec3 mid_color : source_color = vec3(1.0, 0.70, 0.18);
uniform vec3 rim_color : source_color = vec3(0.91, 0.34, 0.11);
uniform vec3 ink_color : source_color = vec3(0.078, 0.063, 0.071);
uniform float core_emission_boost : hint_range(1.0, 2.5) = 1.45;

void fragment() {
	// Collapse cleanly at end of 2-3 frame flash.
	float life_scale = mix(1.0, 0.42, progress * progress);
	float sdf = 1.0;
	float core_mask = 0.0;
	float mid_mask = 0.0;

	if (is_axial < 0.5) {
		// Front radial comic starburst around UV center (0.5, 0.5), padded so spikes + ink never clip.
		vec2 p = (UV - vec2(0.5)) * 2.18 / max(life_scale, 0.05);
		float r = length(p);
		float ang = atan(p.y, p.x);

		// Primary + alternating secondary spikes for hand-drawn asymmetry.
		float primary = pow(abs(cos(ang * spike_count * 0.5)), 2.2);
		float secondary = pow(abs(sin(ang * spike_count + seed)), 3.0) * 0.32;
		float jitter = 0.88 + 0.12 * sin(ang * 3.0 + seed * 1.7);
		float outer_r = min((inner_radius + (0.72 * spike_sharpness) * primary + secondary * 0.35) * jitter, 0.92);

		sdf = r - outer_r;
		float core_r = outer_r * mix(0.46, 0.30, progress);
		float mid_r = outer_r * mix(0.78, 0.62, progress);
		core_mask = 1.0 - step(core_r, r);
		mid_mask = 1.0 - step(mid_r, r);
	} else {
		// Elongated forward barrel lance: UV.y goes 0 (muzzle) -> 1 (tip), UV.x across width.
		float u = UV.y / max(life_scale, 0.05);
		float v = abs(UV.x - 0.5) * 2.0;

		// Tapered flame silhouette with comic side barbs near base.
		float base_pinch = smoothstep(0.0, 0.14, u);
		float tip_taper = pow(clamp(1.0 - u, 0.0, 1.0), 1.35);
		float barb = exp(-pow((u - 0.24) * 7.5, 2.0)) * 0.36 * spike_sharpness;
		float barb2 = exp(-pow((u - 0.52) * 9.0, 2.0)) * 0.22 * spike_sharpness;
		float half_w = (0.48 * base_pinch * tip_taper + barb + barb2) * (0.92 + 0.08 * sin(u * 14.0 + seed));
		if (u > 1.0) {
			half_w = -1.0;
		}

		sdf = v - half_w;
		float core_w = half_w * mix(0.45, 0.26, progress);
		float mid_w = half_w * mix(0.76, 0.58, progress);
		core_mask = (1.0 - step(core_w, v)) * step(u, 0.72);
		mid_mask = (1.0 - step(mid_w, v)) * step(u, 0.90);
	}

	if (sdf > ink_width) {
		discard;
	}

	vec3 fill_col = mix(rim_color, mid_color, mid_mask);
	fill_col = mix(fill_col, core_color * core_emission_boost, core_mask);

	// Crisp hard ink outline around the outer silhouette.
	float is_ink = step(0.0, sdf);
	ALBEDO = mix(fill_col, ink_color, is_ink);
	ALPHA = 1.0;
}
