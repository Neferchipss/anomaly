shader_type spatial;
// The boss hall's overhead machine (#1116). Nothing lights it from above the ceiling, so it bands itself:
// three hard tones from a fixed direction, flat facets taken from screen derivatives (the mesh keeps smooth
// normals so the ink hull stays closed), a faint crimson rim on side faces and darker with height.
render_mode unshaded, fog_disabled, shadows_disabled;

uniform sampler2D palette : source_color, filter_nearest;
uniform float brightness = 1.0;
uniform vec3 light_direction = vec3(-0.5, -0.7, 0.5);
uniform vec3 rim_color : source_color = vec3(0.475, 0.239, 0.239); // zone 5 crimson #793d3d
uniform float rim_strength : hint_range(0.0, 1.0) = 0.45;
uniform vec3 ink_color : source_color = vec3(0.078, 0.063, 0.071);

varying float v_height;

void vertex() {
	v_height = VERTEX.y;
}

void fragment() {
	vec3 facet = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(facet, VIEW) < 0.0) {
		facet = -facet;
	}
	vec3 world_normal = normalize((INV_VIEW_MATRIX * vec4(facet, 0.0)).xyz);
	float d = dot(world_normal, normalize(light_direction));
	float tone = d > 0.55 ? 1.2 : (d > 0.1 ? 0.85 : 0.55);
	vec3 color = texture(palette, UV).rgb * tone;
	float side = 1.0 - smoothstep(0.35, 0.6, abs(world_normal.y));
	color = mix(color, rim_color * tone, side * rim_strength);
	// halftone dots in the shadow tone
	if (d <= 0.1) {
		vec2 cell = fract(mat2(vec2(0.707, 0.707), vec2(-0.707, 0.707)) * FRAGCOORD.xy / 5.0) - 0.5;
		color = mix(color, ink_color, step(length(cell), 0.27) * 0.5);
	}
	// the deck and ribs fall back into the dark, so gears and chain stand clear of them
	color *= mix(1.0, 0.55, smoothstep(0.6, 2.2, v_height));
	ALBEDO = color * brightness;
}
