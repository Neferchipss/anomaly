shader_type spatial;
// Ink hull of the slag jet: the same shape a little wider, drawn from the inside.
render_mode unshaded, cull_front;

#include "res://levels/level5/l5_slag_jet.gdshaderinc"

uniform vec3 ink_color : source_color = vec3(0.078, 0.063, 0.071);

void vertex() {
	VERTEX = jet_vertex(VERTEX);
}

void fragment() {
	ALBEDO = ink_color;
}
