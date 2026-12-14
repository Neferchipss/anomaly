shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// The film set's one surface (#2195): paint, rust, drips, dirt, scratches and a painted detail map,
// all sampled in world space so no mesh needs UVs. Lit by Godot's own lights, not the comic bands.

uniform vec3 base_color : source_color = vec3(0.35, 0.37, 0.37);
uniform sampler2D detail_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float detail_strength = 0.0;
uniform float detail_scale = 0.6;
// The part of the detail sheet used: v offset and v height (trim sheets hold several bands).
uniform vec2 detail_band = vec2(0.0, 1.0);
uniform float detail_mean = 0.12;
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float rust_amount = 0.3;
uniform float grime_amount = 0.5;
uniform float scratch_amount = 0.3;
uniform float drip_amount = 0.4;
uniform vec3 stain_color : source_color = vec3(0.20, 0.09, 0.04);
uniform float stain_amount = 0.0;
uniform float metal = 0.3;
uniform float rough = 0.55;
uniform float bump = 0.008;
uniform float bump_scale = 1.7;
uniform float tile_variation = 0.25;
uniform float rim_strength = 0.0;
uniform vec3 film_rim_color : source_color = vec3(0.30, 0.45, 0.52);

varying vec3 w_pos;
varying vec3 w_nrm;
varying float inst_shade;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 origin = MODEL_MATRIX[3].xyz;
	inst_shade = fract(sin(dot(origin, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

// Planar pick along the dominant axis (cheap triplanar).
vec2 plane_uv(vec3 p, vec3 n) {
	vec3 a = abs(n);
	if (a.y > a.x && a.y > a.z) {
		return p.xz;
	}
	return a.x > a.z ? vec2(p.z, -p.y) : vec2(p.x, -p.y);
}

void fragment() {
	vec2 uv = plane_uv(w_pos, w_nrm);
	vec4 big = texture(noise_tex, uv * 0.31);
	vec4 mid = texture(noise_tex, uv * 1.13 + vec2(0.37, 0.11));
	vec4 fine = texture(noise_tex, uv * 4.7 + vec2(0.71, 0.53));
	float upright = 1.0 - smoothstep(0.55, 0.85, abs(w_nrm.y));

	vec3 col = base_color * mix(1.0 - tile_variation, 1.0 + tile_variation, inst_shade);
	col *= mix(0.72, 1.22, mid.g) * mix(0.85, 1.12, fine.g);
	if (detail_strength > 0.0) {
		vec2 duv = uv * detail_scale;
		duv.y = detail_band.x + fract(duv.y) * detail_band.y;
		vec3 d = textureGrad(detail_tex, duv, dFdx(uv * detail_scale), dFdy(uv * detail_scale)).rgb;
		col *= mix(vec3(1.0), d / detail_mean, detail_strength);
	}

	float rust_field = big.r * 0.6 + mid.g * 0.3 + fine.g * 0.25;
	float rust = smoothstep(1.0 - rust_amount * 0.75, 1.08 - rust_amount * 0.75, rust_field);
	vec3 rust_col = mix(vec3(0.055, 0.016, 0.008), vec3(0.30, 0.095, 0.02), smoothstep(0.3, 0.75, fine.r));
	col = mix(col, rust_col, rust);
	// Orange halo where the paint lifts.
	float halo = smoothstep(0.94 - rust_amount * 0.75, 1.0 - rust_amount * 0.75, rust_field) * (1.0 - rust);
	col = mix(col, vec3(0.20, 0.085, 0.03), halo * 0.6);

	// Runs of dirty water down upright faces.
	float run = texture(noise_tex, vec2(uv.x * 2.9, uv.y * 0.16)).g;
	float drip = smoothstep(0.56, 0.8, run) * smoothstep(0.35, 0.6, big.g) * upright * drip_amount;
	col = mix(col, col * vec3(0.32, 0.20, 0.13), drip);

	float grime = smoothstep(0.42, 0.72, big.g * 0.65 + mid.r * 0.45) * grime_amount;
	grime = max(grime, grime_amount * (1.0 - smoothstep(0.02, 0.5, w_pos.y)) * 0.8 * upright);
	col = mix(col, col * vec3(0.22, 0.18, 0.15), grime);

	float stain = smoothstep(0.60, 0.68, texture(noise_tex, uv * 0.83 + vec2(0.13, 0.67)).r + fine.g * 0.06);
	float tide = stain - smoothstep(0.66, 0.74, texture(noise_tex, uv * 0.83 + vec2(0.13, 0.67)).r);
	col = mix(col, stain_color, clamp(stain * 0.65 + tide * 0.35, 0.0, 1.0) * stain_amount);

	float scratch = texture(noise_tex, uv * 1.9).b * scratch_amount * (1.0 - rust);
	col = mix(col, col * 2.2 + vec3(0.05), scratch);

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	METALLIC = metal * (1.0 - rust) * (1.0 - grime);
	ROUGHNESS = clamp(mix(rough, 0.95, max(rust, grime * 0.6)) - scratch * 0.3 + (fine.r - 0.5) * 0.2 - drip * 0.3, 0.12, 1.0);
	SPECULAR = 0.45;

	// Bump from the same noise: dents, blistered rust, cloth creases.
	float h = (texture(noise_tex, uv * bump_scale).r + fine.g * 0.18 + rust * 0.25 * fine.r - scratch * 0.2) * bump;
	vec3 dpx = dFdx(VERTEX);
	vec3 dpy = dFdy(VERTEX);
	float dhx = dFdx(h);
	float dhy = dFdy(h);
	vec3 r1 = cross(dpy, NORMAL);
	vec3 r2 = cross(NORMAL, dpx);
	float det = dot(dpx, r1);
	NORMAL = normalize(abs(det) * NORMAL - sign(det) * (dhx * r1 + dhy * r2));

	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	EMISSION = film_rim_color * edge * rim_strength * (0.4 + col);
}
