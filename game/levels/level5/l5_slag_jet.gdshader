shader_type spatial;
// The slag geyser's column: hard colour bands that stream up, in the hall's lava red-coral so it can't be
// read as the reserved amber or Rage red. Unshaded, opaque: the ink hull (next_pass) sorts by depth.
render_mode unshaded, cull_disabled;

#include "res://levels/level5/l5_slag_jet.gdshaderinc"

uniform vec3 core_color : source_color = vec3(1.0, 0.82, 0.7);
uniform vec3 hot_color : source_color = vec3(0.94, 0.46, 0.27);
uniform vec3 slag_color : source_color = vec3(0.76, 0.27, 0.15);
uniform vec3 crust_color : source_color = vec3(0.3, 0.1, 0.1);
uniform vec3 ink_color : source_color = vec3(0.078, 0.063, 0.071);

// Direction out from the axis (x, z) and metres above the crack (y).
varying vec3 tube;

void vertex() {
	vec3 out_dir = normalize(vec3(VERTEX.x, 0.0, VERTEX.z) + vec3(0.0001));
	VERTEX = jet_vertex(VERTEX);
	tube = vec3(out_dir.x, VERTEX.y, out_dir.z);
}

void fragment() {
	vec3 dir = vec3(tube.x, 0.0, tube.z);
	float n = lumps(normalize(dir + vec3(0.0001)), tube.y);
	float facing = abs(dot(normalize(cross(dFdx(VERTEX), dFdy(VERTEX))), normalize(VIEW)));
	float heat = n * 0.9 + facing * 0.35 - 0.3 * clamp(tube.y / height_m, 0.0, 1.0);
	vec3 col = crust_color;
	col = mix(col, slag_color, step(0.36, heat));
	col = mix(col, hot_color, step(0.52, heat));
	col = mix(col, core_color, step(0.74, heat));
	if (cone > 0.5) {
		// The breath is licks of flame with gaps between them, so a player caught in it still sees out.
		float lick = n - 0.33 - 0.24 * tube.y / height_m;
		if (lick < 0.0) {
			discard;
		}
		col = mix(ink_color, col, step(0.035, lick));
	}
	ALBEDO = col;
}
