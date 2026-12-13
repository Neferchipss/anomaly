shader_type spatial;
// The title sign's light tube (#2018). Writing ALPHA puts it in the transparent pass, after the comic ink
// outline, which would otherwise ink a tube this thin solid black.
render_mode unshaded, blend_mix, depth_draw_never, cull_back, fog_disabled;

uniform vec3 emissive_color : source_color = vec3(1.0, 0.62, 0.68);
uniform float emissive_energy : hint_range(0.0, 5.0, 0.05) = 1.6;
// unlit glass when the tube is out
uniform vec3 off_color : source_color = vec3(0.24, 0.11, 0.14);

void fragment() {
	ALBEDO = mix(off_color, emissive_color * max(emissive_energy, 1.0), clamp(emissive_energy, 0.0, 1.0));
	ALPHA = 1.0;
}
