shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never;

// Procedural comic-book bullet hole decal rendered via MultiMeshInstance3D (1 draw call).
// Crisp jagged ink crater + radiating fracture ticks + flat charcoal scorch ring.
// INSTANCE_CUSTOM:
//   x = fade factor (1.0 = fresh, drops toward 0.0 before eviction)
//   y = crack seed angle (radians)
//   z = scale variation
//   w = active flag (>0.5 visible)

group_uniforms colors;
uniform vec3 hole_core_color : source_color = vec3(0.078, 0.063, 0.071);
uniform vec3 scorch_color : source_color = vec3(0.22, 0.18, 0.17);
uniform vec3 chip_rim_color : source_color = vec3(0.66, 0.57, 0.47);
uniform vec3 ink_color : source_color = vec3(0.078, 0.063, 0.071);

varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	if (INSTANCE_CUSTOM.w < 0.5) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	if (v_custom.w < 0.5) {
		discard;
	}

	float fade = clamp(v_custom.x, 0.0, 1.0);
	float seed = v_custom.y;
	vec2 p = (UV - vec2(0.5)) * 2.0;

	// Rotate UV cleanly by per-impact seed so repeated rifle hits never look identical.
	float c = cos(seed);
	float s = sin(seed);
	vec2 rp = vec2(p.x * c - p.y * s, p.x * s + p.y * c);

	float r = length(rp);
	float ang = atan(rp.y, rp.x);

	// Irregular jagged comic crater + 6 radiating fracture ticks.
	float jag = 0.07 * sin(ang * 5.0 + 1.1) + 0.05 * cos(ang * 9.0 - 0.7);
	float crack_wave = pow(max(cos(ang * 3.0 + sin(ang * 2.0) * 0.6), 0.0), 10.0);
	float crack_wave2 = pow(max(sin(ang * 3.5 + 1.4), 0.0), 14.0);
	float cracks = max(crack_wave, crack_wave2 * 0.85);

	float core_r = (0.31 + jag) * fade;
	float rim_r = (0.49 + jag * 1.1) * fade;
	float ink_outer_r = (0.60 + jag * 1.1 + cracks * 0.38) * fade;

	if (r > ink_outer_r) {
		discard;
	}

	// Layered flat comic bands: dark crater core -> charcoal/chip ring -> #141012 ink border & cracks.
	vec3 col = ink_color;
	if (r < core_r) {
		col = hole_core_color;
	} else if (r < rim_r) {
		// Subtle directional comic bevel highlight on one side of the crater lip.
		float lip_hi = step(0.15, rp.y - rp.x * 0.4);
		col = mix(scorch_color, chip_rim_color, lip_hi * 0.65);
		// Keep crack lines dark across the rim.
		if (cracks > 0.45) {
			col = ink_color;
		}
	}

	ALBEDO = col;
	ALPHA = 1.0;
}
