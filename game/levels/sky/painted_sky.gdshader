shader_type sky;
render_mode use_debanding;
// Painted panorama as the picture only (#2016). The background shows `panorama`; the radiance
// cubemap, which reflections read, is still the old procedural gradient and sun, so no surface is
// lit by the painting. That is why this is not a PanoramaSkyMaterial.

uniform sampler2D panorama : source_color, filter_linear_mipmap, repeat_enable;

// Reflection colours: the ProceduralSkyMaterial the level had before (its default curves below).
uniform vec3 sky_top_color : source_color;
uniform vec3 sky_horizon_color : source_color;
uniform vec3 ground_bottom_color : source_color;
uniform vec3 ground_horizon_color : source_color;
// The environment's `sky_rotation.y`: it turns the radiance too, so it is undone there.
uniform float reflection_yaw = 0.0;

const float INV_SKY_CURVE = 1.0 / 0.15;
const float INV_GROUND_CURVE = 1.0 / 0.02;
const float SUN_ANGLE_MAX = PI / 6.0;
const float INV_SUN_CURVE = 1.0 / 0.15;

vec3 sun(vec3 base, vec3 eye, vec3 direction, vec3 light, float size) {
	float angle = acos(clamp(dot(direction, eye), -1.0, 1.0));
	if (angle < size) {
		return light;
	}
	if (angle < SUN_ANGLE_MAX) {
		float c = (angle - size) / (SUN_ANGLE_MAX - size);
		return mix(light, base, clamp(1.0 - pow(1.0 - c, INV_SUN_CURVE), 0.0, 1.0));
	}
	return base;
}

vec3 reflection_colour(vec3 eye, vec3 sky) {
	float v = acos(clamp(eye.y, -1.0, 1.0));
	float c = (v - PI * 0.5) / (PI * 0.5);
	vec3 ground = mix(ground_horizon_color, ground_bottom_color, clamp(1.0 - pow(1.0 - c, INV_GROUND_CURVE), 0.0, 1.0));
	return mix(ground, sky, step(0.0, eye.y));
}

void sky() {
	if (AT_CUBEMAP_PASS) {
		float s = sin(reflection_yaw);
		float co = cos(reflection_yaw);
		vec3 eye = vec3(EYEDIR.x * co + EYEDIR.z * s, EYEDIR.y, EYEDIR.z * co - EYEDIR.x * s);
		float v = acos(clamp(eye.y, -1.0, 1.0));
		float c = 1.0 - v / (PI * 0.5);
		vec3 up = mix(sky_horizon_color, sky_top_color, clamp(1.0 - pow(1.0 - c, INV_SKY_CURVE), 0.0, 1.0));
		if (LIGHT0_ENABLED) {
			up = sun(up, eye, LIGHT0_DIRECTION, LIGHT0_COLOR * LIGHT0_ENERGY, LIGHT0_SIZE);
		}
		if (LIGHT1_ENABLED) {
			up = sun(up, eye, LIGHT1_DIRECTION, LIGHT1_COLOR * LIGHT1_ENERGY, LIGHT1_SIZE);
		}
		COLOR = reflection_colour(eye, up);
	} else {
		// Level 0: the automatic mip level breaks at the seam behind the picture's edges.
		COLOR = textureLod(panorama, SKY_COORDS, 0.0).rgb;
	}
}
