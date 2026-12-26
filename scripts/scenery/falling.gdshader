shader_type canvas_item;
// What the wind carries over the land: snow, leaves, petals of an orchard and seeds of dandelions. The quad covers the screen; `area` is the part of the world it shows.
// Every layer is a pattern of cells with at most one thing in each, so nothing has to be remembered.

uniform vec4 area;
uniform float time = 0.0;
uniform int what = 0;        // 1 snow, 2 leaves, 3 petals, 4 seeds
uniform float many = 0.5;
uniform float zoom = 1.0;
uniform vec3 ink : source_color = vec3(0.2, 0.14, 0.12);

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec2 world = area.xy + UV * area.zw;
	float px = 1.0 / zoom;
	vec4 sum = vec4(0.0);
	for (int k = 0; k < 3; k++) {
		float layer = float(k);
		float near = 1.0 + 0.35 * layer;               // nearer things are larger and move faster
		vec2 size = (what == 1 ? vec2(110.0, 96.0) : vec2(330.0, 250.0)) * near;
		vec2 fall = what == 1 ? vec2(-26.0, 62.0) : (what == 2 ? vec2(-46.0, 44.0) : (what == 3 ? vec2(-34.0, 30.0) : vec2(-38.0, -5.0)));
		vec2 p = world + vec2(layer * 137.0, layer * 71.0) - vec2(-fall.x, fall.y) * time * near;
		vec2 id = floor(p / size);
		float h = hash(id + layer * 17.0);
		if (h > many) {
			continue;
		}
		float h2 = hash(id + 31.0);
		float h3 = hash(id + 57.0);
		vec2 q = p - (id + vec2(0.3 + 0.4 * h2, 0.3 + 0.4 * h3)) * size;
		float sway = time * (0.9 + h2) + h3 * 40.0;
		q -= vec2(sin(sway) * size.x * 0.14, cos(sway * 0.7) * size.y * 0.08);
		if (what == 1) {
			float r = (1.5 + 1.9 * h2) * near * 0.8;
			float d = length(q);
			vec4 flake = vec4(mix(vec3(0.62, 0.68, 0.78), vec3(1.0), smoothstep(r + 0.4, r - 0.5, d)), smoothstep(r + 1.2 + px, r + 0.2, d) * 0.92);
			sum = mix(sum, vec4(flake.rgb, 1.0), flake.a);
		} else {
			float turn = sin(sway * 1.3) * 1.2 + h2 * 6.0;
			vec2 r = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * q;
			float flat_side = 0.45 + 0.55 * abs(sin(sway * 1.9 + h));   // it tumbles
			if (what == 4) {   // a seed on its parachute
				vec2 s = q / near;
				float r = length(s * vec2(1.0, 1.1));
				float rays = 0.45 + 0.55 * abs(sin(atan(s.y + 0.5, s.x) * 4.0));
				float fluff = (1.0 - smoothstep(4.6, 5.8 + px, r)) * rays * step(s.y, 2.0);
				float stalk = 1.0 - smoothstep(0.35, 0.8 + px * 0.6, length(vec2(s.x, s.y - clamp(s.y, 0.0, 8.0))));
				sum = mix(sum, vec4(0.55, 0.45, 0.30, 1.0), stalk * 0.7);
				sum = mix(sum, vec4(1.0, 1.0, 0.97, 1.0), fluff * 0.85);
			} else {
				float big = (what == 2 ? 8.5 : 5.2) * near * (0.8 + 0.4 * h3);
				vec2 s = r / vec2(big, big * (what == 2 ? 0.80 : 0.62) * flat_side);
				float shape = what == 2 ? abs(s.y) * 1.15 + s.x * s.x : length(s) + 0.2 * abs(s.x * s.x * s.x);
				float edge = (1.0 / big) * max(1.0, px) * 1.4;
				vec3 tone = what == 2 ? (h2 < 0.35 ? vec3(0.80, 0.42, 0.20) : (h2 < 0.75 ? vec3(0.90, 0.66, 0.25) : vec3(0.66, 0.29, 0.19))) : (h2 < 0.5 ? vec3(1.0, 0.94, 0.95) : vec3(0.96, 0.74, 0.81));
				tone = mix(tone, ink, (1.0 - smoothstep(0.02, 0.10, abs(s.y))) * step(abs(s.x), 0.8) * (what == 2 ? 0.55 : 0.0));
				float outline = 1.0 - smoothstep(1.0 + edge * 0.6, 1.0 + edge * 1.6, shape);
				sum = mix(sum, vec4(ink, 1.0), outline * 0.85);
				sum = mix(sum, vec4(tone, 1.0), 1.0 - smoothstep(0.95 - edge, 1.0, shape));
			}
		}
	}
	COLOR = sum;
}
