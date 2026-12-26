shader_type canvas_item;
render_mode blend_add, unshaded;
// Fireflies over the meadows in the evening. The quad covers the screen; `area` is the part of the
// world it shows. At most one firefly lives in a cell.

uniform vec4 area;
uniform float time = 0.0;
uniform float many = 0.3;
uniform float zoom = 1.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec2 world = area.xy + UV * area.zw;
	vec3 sum = vec3(0.0);
	for (int k = 0; k < 2; k++) {
		vec2 size = vec2(210.0, 160.0);
		vec2 p = world + float(k) * vec2(97.0, 71.0);
		vec2 id = floor(p / size);
		float h = hash(id + float(k) * 17.0);
		if (h > many) {
			continue;
		}
		float h2 = hash(id + 31.0);
		float h3 = hash(id + 57.0);
		float way = time * (0.35 + 0.4 * h2) + h3 * 40.0;
		vec2 q = p - (id + 0.5) * size - vec2(sin(way) * 46.0, cos(way * 1.3) * 30.0) - 16.0 * vec2(sin(way * 3.1), cos(way * 2.3));
		float blink = pow(max(0.0, sin(time * (0.8 + h2) + h3 * 50.0)), 2.0);
		float d = length(q) * min(1.0, zoom * 1.3);
		sum += vec3(0.85, 1.0, 0.38) * (exp(-d * d / 7.0) + exp(-d / 9.0) * 0.38) * blink;
	}
	COLOR = vec4(sum, 1.0);
}
