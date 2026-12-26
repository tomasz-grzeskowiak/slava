shader_type canvas_item;
// Many small marks that fade by themselves: footprints and puffs of dust. Custom data of a mark: the
// time it was made, how long it lasts, 1 = it grows like a puff.

uniform float now = 0.0;
varying float left_over;

void vertex() {
	float age = (now - INSTANCE_CUSTOM.x) / max(INSTANCE_CUSTOM.y, 0.01);
	left_over = age < 0.0 || age > 1.0 ? 0.0 : 1.0 - smoothstep(0.35, 1.0, age);
	VERTEX *= left_over <= 0.0 ? 0.0 : mix(1.0, 0.45 + 0.9 * sqrt(clamp(age, 0.0, 1.0)), INSTANCE_CUSTOM.z);
	VERTEX.y -= INSTANCE_CUSTOM.z * 9.0 * clamp(age, 0.0, 1.0);
}

void fragment() {
	COLOR.a *= left_over;
}
