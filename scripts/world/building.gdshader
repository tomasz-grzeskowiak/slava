shader_type canvas_item;
// A building stands on a tuft of grass that is part of its picture. This gives the grass the
// colour of the ground around it, so that the same picture fits a meadow, a swamp and snow.
// In winter snow lies on the roof and on everything that sticks out.

uniform vec3 ground : source_color = vec3(0.45, 0.5, 0.2);  // average colour around the plot
uniform float share = 0.0;                                   // 0 = the picture as painted
uniform float height = 10000.0;  // the grass reaches this far above the lower edges of the plot;
                                 // anything green above that is moss, a fern or a painted wall
uniform float snow = 0.0;
uniform vec2 roof[4];            // corners of the side of the roof, see data/roofs.json
uniform bool has_roof = false;
uniform vec3 ink : source_color = vec3(0.2, 0.14, 0.12);

const float USUAL = 0.4;  // average brightness of the painted grass

varying float above;
varying float scale;

void vertex() {
	above = -VERTEX.y - abs(VERTEX.x) * 0.5;  // the origin is the lowest corner of the plot
}

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

// Soft hills with a few points.
float hills(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f));
}

float cross_of(vec2 a, vec2 b) {
	return a.x * b.y - a.y * b.x;
}

void fragment() {
	vec3 c = COLOR.rgb;
	float green = smoothstep(-0.11, -0.05, c.g - c.r) * smoothstep(0.06, 0.16, c.g - c.b);
	float light = dot(c, vec3(0.3, 0.55, 0.15));
	green *= 1.0 - smoothstep(height * 0.6, height, above);
	c = mix(c, clamp(ground * mix(1.0, light / USUAL, 0.75), 0.0, 1.0), green * share);
	if (snow > 0.0) {
		vec2 at = UV / TEXTURE_PIXEL_SIZE;
		vec3 white = vec3(0.94, 0.96, 1.0);
		float cover = 0.0;
		float rim = 0.0;
		if (has_roof) {  // how far down the roof: 0 at the ridge, 1 at the eaves
			vec2 along = roof[1] - roof[0];
			vec2 down = roof[3] - roof[0];
			vec2 q = at - roof[0];
			float u = cross_of(q, down) / cross_of(along, down);
			float v = cross_of(along, q) / cross_of(along, down);
			float edge = 0.60 + 0.26 * hills(u * 9.0) + 0.12 * hills(u * 31.0 + 7.0);
			float lies = step(-0.03, u) * step(u, 1.03) * step(-0.1, v);
			cover = lies * (1.0 - smoothstep(edge - 0.012, edge, v));
			rim = lies * (1.0 - smoothstep(0.0, 0.016, abs(v - edge)));
			// It thaws first where the rows of the thatch stick out.
			float row = fract(v * 5.0 + 0.12 * hills(u * 14.0));
			cover *= 1.0 - 0.75 * smoothstep(0.86, 0.93, row) * step(0.42, hills(u * 11.0 + floor(v * 5.0) * 3.7));
			white *= 0.93 + 0.07 * smoothstep(0.35, 0.6, light);
			white = mix(white, vec3(0.76, 0.83, 0.94), smoothstep(0.55, 1.0, row) * 0.55);
		}
		// A cap on every edge that looks up.
		float thick = 7.0 + 9.0 * hills(at.x / 17.0) + 5.0 * hills(at.x / 6.0 + 3.0);
		float over = texture(TEXTURE, UV - vec2(0.0, thick) * TEXTURE_PIXEL_SIZE).a;
		float over_more = texture(TEXTURE, UV - vec2(0.0, thick + 2.6) * TEXTURE_PIXEL_SIZE).a;
		float edge_line = texture(TEXTURE, UV - vec2(0.0, 2.2) * TEXTURE_PIXEL_SIZE).a;
		float high = smoothstep(26.0, 34.0, above);
		float cap = (1.0 - step(0.5, over)) * high;
		rim = max(rim * (1.0 - cap), (1.0 - step(0.5, over_more)) * step(0.5, over) * high * (1.0 - cover));
		cover = max(cover, cap);
		c = mix(c, white, cover * snow);
		c = mix(c, ink, max(rim * 0.55, cap * (1.0 - step(0.5, edge_line)) * 0.8) * snow);
	}
	COLOR.rgb = c;
}
