// Muted world, vivid characters (#2015): world surfaces give up some colour so enemies, pickups and effects,
// which keep theirs, stand out. A shader whose things keep full colour defines both defaults as 1.0 before this.
#ifndef WORLD_SATURATION_DEFAULT
#define WORLD_SATURATION_DEFAULT 0.82
#endif
#ifndef WORLD_VALUE_DEFAULT
#define WORLD_VALUE_DEFAULT 0.92
#endif

group_uniforms muted_world;
uniform float world_saturation : hint_range(0.0, 1.0, 0.01) = WORLD_SATURATION_DEFAULT;
uniform float world_value : hint_range(0.0, 1.0, 0.01) = WORLD_VALUE_DEFAULT;
group_uniforms;

vec3 world_mute(vec3 albedo) {
	float grey = dot(albedo, vec3(0.2126, 0.7152, 0.0722));
	return mix(vec3(grey), albedo, world_saturation) * world_value;
}
