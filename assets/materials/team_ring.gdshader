shader_type spatial;
render_mode unshaded, shadows_disabled;
// The dashed ring on the grass. It is always bright, so the teams are easy to tell apart.

instance uniform vec4 ring_color : source_color = vec4(1.0, 0.3, 0.27, 1.0);

void fragment() {
	ALBEDO = ring_color.rgb;
}
