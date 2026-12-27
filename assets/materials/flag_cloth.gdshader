shader_type spatial;
render_mode cull_disabled;
// A corner flag that waves a little. The cloth moves more the further it is from the pole (UV.x).

instance uniform vec4 cloth_color : source_color = vec4(0.93, 0.27, 0.25, 1.0);
uniform float wave_height = 0.05;
uniform float wave_speed = 5.0;

void vertex() {
	float phase = UV.x * 6.0 - TIME * wave_speed + NODE_POSITION_WORLD.x + NODE_POSITION_WORLD.z;
	VERTEX.z += sin(phase) * wave_height * UV.x;
	NORMAL = normalize(vec3(-cos(phase) * wave_height * UV.x * 9.0, 0.0, 1.0));
}

void fragment() {
	ALBEDO = cloth_color.rgb;
	ROUGHNESS = 0.9;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
