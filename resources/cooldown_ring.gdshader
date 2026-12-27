shader_type spatial;
render_mode unshaded, shadows_disabled;
// A flat ring that fills up clockwise. It starts at the top of the screen, whichever way the
// player is facing.

uniform vec4 fill_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 empty_color : source_color = vec4(0.0, 0.0, 0.0, 0.35);
uniform float inner_radius = 0.85;
uniform float outer_radius = 0.98;
// 0 is an empty ring and 1 is a full one.
instance uniform float progress : hint_range(0.0, 1.0) = 0.0;

// Metres from the middle of the ring, measured along the world axes.
varying vec2 offset;

void vertex() {
	offset = (MODEL_MATRIX * vec4(VERTEX, 0.0)).xz;
}

void fragment() {
	float radius = length(offset);
	float blur = fwidth(radius);
	float ring = smoothstep(inner_radius - blur, inner_radius, radius)
			* (1.0 - smoothstep(outer_radius, outer_radius + blur, radius));
	float turn = fract(atan(offset.x, -offset.y) / TAU);
	vec4 color = turn < progress ? fill_color : empty_color;
	ALBEDO = color.rgb;
	ALPHA = color.a * ring;
}
