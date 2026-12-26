shader_type canvas_item;
// The picture of an animal holds numbers of colours, not colours, so the graphics card cannot
// blend its pixels by itself. This shader looks at a grid of points under each pixel of the
// screen and averages their colours: smooth when the animal is drawn smaller or larger than
// its picture. "lit" is the short flash of a hit, as for people.

uniform sampler2D colours : filter_nearest, repeat_disable;
uniform bool lit = false;

const int GRID = 4;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 size = vec2(textureSize(TEXTURE, 0));
	vec2 at = UV * size;
	// The part of the picture that one pixel of the screen covers, never less than one pixel.
	vec2 span = max(abs(dFdx(at)) + abs(dFdy(at)), vec2(1.0));
	vec4 sum = vec4(0.0);
	for (int y = 0; y < GRID; y++) {
		for (int x = 0; x < GRID; x++) {
			vec2 offset = (vec2(float(x), float(y)) + 0.5) / float(GRID) - 0.5;
			ivec2 point = ivec2(floor(at + offset * span));
			int number = int(texelFetch(TEXTURE, point, 0).r * 255.0 + 0.5);
			vec4 colour = texelFetch(colours, ivec2(number, 0), 0);
			sum += vec4(colour.rgb * colour.a, colour.a);
		}
	}
	COLOR = vec4(sum.rgb / max(sum.a, 0.0001), sum.a / float(GRID * GRID)) * tint;
	if (lit) {
		COLOR.rgb *= vec3(1.6, 1.5, 1.35);
	}
}
