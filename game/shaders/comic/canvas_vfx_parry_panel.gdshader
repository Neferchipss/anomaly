shader_type canvas_item;
// The perfect-parry impact frame (#2046): the whole picture as a black and white ink panel,
// speed lines into the contact point and one jagged cyan crack through it.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform vec2 contact = vec2(0.5, 0.5);
uniform vec3 ink : source_color = vec3(0.078, 0.063, 0.071);
uniform vec3 paper : source_color = vec3(0.957, 0.937, 0.886);
uniform vec3 crack_colour : source_color = vec3(0.212, 0.941, 1.0);
uniform float black_point = 0.16;
uniform float white_point = 0.38;
uniform float crack_angle = -0.62;

float hash(float n) {
	return fract(sin(n * 91.345) * 47453.13);
}

// straight runs between random kinks
float jag(float x, float cell, float seed) {
	float i = floor(x / cell);
	return mix(hash(i + seed), hash(i + 1.0 + seed), fract(x / cell)) - 0.5;
}

void fragment() {
	vec3 src = texture(screen_tex, SCREEN_UV).rgb;
	float lum = dot(src, vec3(0.299, 0.587, 0.114));
	// three tones: solid ink, halftone dots, bare paper
	float tone = step(white_point, lum);
	if (lum > black_point && lum <= white_point) {
		vec2 cell = fract(mat2(vec2(0.707, 0.707), vec2(-0.707, 0.707)) * FRAGCOORD.xy / 8.0) - 0.5;
		tone = step(0.36, length(cell));
	}
	vec3 col = mix(ink, paper, tone);

	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 p = (SCREEN_UV - contact) * vec2(aspect, 1.0);
	float dist = length(p);
	float ray = hash(floor(atan(p.y, p.x) * 38.0));
	if (ray > 0.72 && dist > 0.28 + ray * 0.25) {
		col = ink;
	}

	vec2 along = vec2(cos(crack_angle), sin(crack_angle));
	float x = dot(p, along);
	float y = dot(p, vec2(-along.y, along.x));
	// the kinks are pinned to zero at the contact point
	float offset = (jag(x, 0.09, 3.0) - jag(0.0, 0.09, 3.0)) * 0.11
			+ (jag(x, 0.027, 17.0) - jag(0.0, 0.027, 17.0)) * 0.03;
	float d = abs(y - offset);
	float width = 0.017 * (1.0 - smoothstep(0.25, 1.1, abs(x))) + 0.002;
	if (d < width + 0.012) {
		col = ink;
	}
	if (d < width) {
		col = crack_colour;
	}
	COLOR = vec4(col, 1.0);
}
