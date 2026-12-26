shader_type canvas_item;
// The head of a portrait under a hat. The right half of the hat's picture says what is seen of the
// head (tools/make_portraits.py): red = the head, green = the dark inside of a hood, blue = the
// outline where the hat presses the hair.

uniform sampler2D hat : filter_linear_mipmap, repeat_disable;
uniform bool wears_hat = false;
uniform vec3 ink : source_color = vec3(0.13, 0.08, 0.07);

void fragment() {
	if (wears_hat) {
		vec4 head = COLOR;
		vec4 mask = texture(hat, vec2(0.5 + UV.x * 0.5, UV.y));
		float seen = head.a * mask.r;
		vec3 colour = mix(ink, head.rgb, mix(1.0, 0.25, mask.b));
		COLOR.a = max(seen, mask.g);
		COLOR.rgb = mix(ink, colour, seen / max(COLOR.a, 0.001));
	}
}
