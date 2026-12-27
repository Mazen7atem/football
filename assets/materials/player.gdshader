shader_type spatial;
// The player that everybody shares. The red value of a vertex is the number of the part it belongs
// to, and the green value is how much light reaches it. The colours are set for every player.

const int SKIN = 0, SHIRT = 1, SHORTS = 2, SOCKS = 3, BOOTS = 4, SOLE = 5, ARM = 6, HAIR = 7;
const int TRIM = 8, NUMBER = 9, GLOVE = 10, HEAD = 11, BAND = 12;
const float PARTS = 16.0;

// Two faces at the top and the digits below. The colours are already multiplied by the alpha.
uniform sampler2D atlas : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec4 boots_color : source_color = vec4(0.09, 0.09, 0.11, 1.0);
uniform vec4 white_color : source_color = vec4(0.96, 0.96, 0.97, 1.0);
// How dark the corners between the parts are.
uniform float shade_strength : hint_range(0.0, 1.0) = 0.6;

instance uniform vec4 skin_color : source_color = vec4(0.96, 0.78, 0.63, 1.0);
instance uniform vec4 shirt_color : source_color = vec4(0.9, 0.2, 0.19, 1.0);
instance uniform vec4 shorts_color : source_color = vec4(0.96, 0.96, 0.97, 1.0);
instance uniform vec4 socks_color : source_color = vec4(0.75, 0.12, 0.12, 1.0);
instance uniform vec4 arm_color : source_color = vec4(0.96, 0.78, 0.63, 1.0);
instance uniform vec4 hair_color : source_color = vec4(0.13, 0.1, 0.09, 1.0);
instance uniform vec4 trim_color : source_color = vec4(0.96, 0.96, 0.97, 1.0);
instance uniform vec4 number_color : source_color = vec4(0.96, 0.96, 0.97, 1.0);
instance uniform int shirt_number = 9;
// 0 is the normal face and 1 the cheering one.
instance uniform float cheering : hint_range(0.0, 1.0) = 0.0;

varying flat int part;
varying float shade;

void vertex() {
	part = int(COLOR.r * PARTS + 0.5);
	shade = COLOR.g;
}

// 1 inside the digits of the shirt number. Its place on the shirt is 1.25 times wider than high.
float get_number(vec2 uv) {
	const float DIGIT_WIDTH = 0.567;
	vec2 cell = vec2(102.0, 180.0) / 1024.0;
	float x = (uv.x - 0.5) * 1.25 / DIGIT_WIDTH;
	int digit = shirt_number;
	if (shirt_number >= 10) {
		digit = x < 0.0 ? shirt_number / 10 : shirt_number % 10;
		x += x < 0.0 ? 0.47 : -0.47;
	}
	vec2 scale = vec2(1.25 / DIGIT_WIDTH, 1.0) * cell;
	vec2 place = vec2(float(digit), 0.0) * cell + vec2(0.0, 532.0 / 1024.0);
	place += clamp(vec2(x + 0.5, uv.y), 0.0, 1.0) * cell;
	// Around the digits there is nothing, also when a far player uses a small mipmap.
	float inside = step(abs(x), 0.5) * step(abs(uv.y - 0.5), 0.4);
	return textureGrad(atlas, place, dFdx(uv) * scale, dFdy(uv) * scale).a * inside;
}

void fragment() {
	vec3 color = skin_color.rgb;
	float rough = 0.65;
	if (part == SHIRT || part == NUMBER) {
		color = shirt_color.rgb;
	} else if (part == SHORTS) {
		color = shorts_color.rgb;
	} else if (part == SOCKS) {
		color = socks_color.rgb;
	} else if (part == BOOTS) {
		color = boots_color.rgb;
		rough = 0.4;
	} else if (part == SOLE || part == GLOVE || part == BAND) {
		color = white_color.rgb;
	} else if (part == ARM) {
		color = arm_color.rgb;
	} else if (part == HAIR) {
		color = hair_color.rgb;
		rough = 0.75;
	} else if (part == TRIM) {
		color = trim_color.rgb;
	}

	// Every texture is read outside of the branches, because the GPU compares neighbouring pixels.
	vec4 face = texture(atlas, UV + vec2(cheering > 0.5 ? 0.5 : 0.0, 0.0));
	float number = get_number(UV);
	if (part == HEAD) {
		color = color * (1.0 - face.a) + face.rgb;
	} else if (part == NUMBER) {
		color = mix(color, number_color.rgb, number);
	}
	ALBEDO = color * mix(1.0, shade, shade_strength);
	ROUGHNESS = rough;
	SPECULAR = 0.3;
}
