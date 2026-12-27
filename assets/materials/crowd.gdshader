shader_type spatial;
// Everybody in the stands. The people sway a little, and they jump with their arms in the air when
// their team has scored. The instance colour is the shirt. The custom data of an instance is:
// x the moment of the movement, y skin and hair, z how lively the person is, w 1 for a red fan.

const int SHIRT = 0, HEAD = 1;
const vec3 SHOULDER = vec3(0.185, 0.8, 0.0);
const vec3 HEAD_CENTER = vec3(0.0, 1.08, 0.01);

// From 0 (sitting) to 1 (celebrating). The Crowd node changes these.
uniform float red_cheer : hint_range(0.0, 1.0) = 0.0;
uniform float blue_cheer : hint_range(0.0, 1.0) = 0.0;
uniform float sway = 0.035;
uniform float jump_height = 0.28;

varying flat int part;
varying vec3 place;
varying vec3 skin;
varying vec3 hair;

void vertex() {
	float turn = INSTANCE_CUSTOM.x * TAU;
	float cheer = mix(blue_cheer, red_cheer, INSTANCE_CUSTOM.w);
	// Not everybody gets up at the same time.
	cheer = smoothstep(INSTANCE_CUSTOM.z * 0.4, 0.6 + INSTANCE_CUSTOM.z * 0.4, cheer);
	// A few people always wave.
	float lift = max(cheer, step(0.92, INSTANCE_CUSTOM.z));
	part = int(UV.x * 4.0);
	place = VERTEX;

	if (UV.y > 0.5) {
		float angle = lift * (2.35 + 0.3 * sin(TIME * mix(3.0, 9.0, cheer) + turn * 3.0 + sign(VERTEX.x)));
		vec3 pivot = vec3(sign(VERTEX.x) * SHOULDER.x, SHOULDER.yz);
		mat2 rotation = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
		vec3 arm = VERTEX - pivot;
		// The arm turns forward and up. It points along +Z before.
		arm.zy = rotation * arm.zy;
		// Raised arms spread out, so they do not hide the head.
		arm.x += sign(VERTEX.x) * max(arm.y, 0.0) * 0.55 * lift;
		VERTEX = pivot + arm;
		NORMAL.zy = rotation * NORMAL.zy;
	}
	float beat = TIME * mix(1.6, 2.4, INSTANCE_CUSTOM.y) + turn;
	VERTEX.x += sin(beat) * sway * VERTEX.y;
	VERTEX.y += (0.5 + 0.5 * sin(beat * 2.0)) * 0.015;
	VERTEX.y += abs(sin(TIME * 6.5 + turn)) * jump_height * cheer + 0.12 * cheer;

	const vec3 SKINS[4] = { vec3(0.91, 0.57, 0.36), vec3(0.57, 0.23, 0.10), vec3(0.32, 0.12, 0.05), vec3(0.15, 0.05, 0.024) };
	const vec3 HAIRS[4] = { vec3(0.016, 0.01, 0.008), vec3(0.075, 0.03, 0.013), vec3(0.72, 0.42, 0.10), vec3(0.35, 0.08, 0.02) };
	int kind = int(INSTANCE_CUSTOM.y * 15.99);
	skin = SKINS[kind % 4];
	// Light hair only comes with light skin.
	hair = HAIRS[kind % 4 == 0 ? kind / 4 : (kind / 4) % 2];
}

void fragment() {
	vec3 color = COLOR.rgb;
	if (part == HEAD) {
		vec3 local = place - HEAD_CENTER;
		color = local.y - local.z * 0.9 > 0.045 ? hair : skin;
	} else if (part != SHIRT) {
		color = skin;
	}
	// The seat and the neighbours take light away from the lower part of the body.
	ALBEDO = color * mix(0.55, 1.0, smoothstep(0.3, 0.75, place.y));
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
}
