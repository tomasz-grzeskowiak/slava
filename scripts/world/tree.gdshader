shader_type canvas_item;
// A tree in the wind: the crown leans and its leaves tremble, the foot stays where it is.

uniform float wind = 1.0;
varying float phase;
varying vec4 tint;

void vertex() {
	tint = COLOR;
	vec2 at = MODEL_MATRIX[3].xy;
	phase = at.x * 0.011 + at.y * 0.017;
	float gust = 0.6 + 0.4 * sin(TIME * 0.35 - at.x * 0.0016);
	float lean = (sin(TIME * 1.15 + phase) + 0.5 * sin(TIME * 2.3 + phase * 1.7)) * 0.011 * gust * wind;
	VERTEX.x -= VERTEX.y * lean;
}

void fragment() {
	float up = 1.0 - UV.y;
	vec2 tremble = vec2(sin(TIME * 2.9 + UV.y * 24.0 + phase * 3.0), sin(TIME * 2.3 + UV.x * 21.0 + phase)) * TEXTURE_PIXEL_SIZE * 0.9 * smoothstep(0.25, 0.7, up) * wind;
	COLOR = texture(TEXTURE, UV + tremble) * tint;
}
