shader_type canvas_item;
// Land that nobody of the village has seen is blank parchment with a torn, inked edge.
// Land that nobody sees now is darker, with a light ink hatching.

uniform sampler2D seen : filter_linear, repeat_disable;       // ever seen, one texel for a cell
uniform sampler2D seen_before : filter_linear, repeat_disable;
uniform sampler2D now : filter_linear, repeat_disable;        // seen at this moment
uniform sampler2D now_before : filter_linear, repeat_disable;
uniform float blend = 1.0;       // from the state before to the present one
uniform vec4 area;               // the part of the world this quad covers: x, y, width, height
uniform vec2 cells;              // size of the map
uniform float detail = 1.0;      // 0 for the small map in the corner
uniform vec3 paper : source_color = vec3(0.83, 0.76, 0.62);
uniform vec3 ink : source_color = vec3(0.17, 0.11, 0.09);

float dice(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float cloud(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(dice(i), dice(i + vec2(1.0, 0.0)), f.x), mix(dice(i + vec2(0.0, 1.0)), dice(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 at = area.xy + UV * area.zw;
	vec2 cell = vec2(at.x / 128.0 + at.y / 64.0, at.y / 64.0 - at.x / 128.0) / cells;
	float known = mix(texture(seen_before, cell).r, texture(seen, cell).r, blend);
	float watched = mix(texture(now_before, cell).r, texture(now, cell).r, blend);
	float rough = (cloud(at / 46.0) * 0.6 + cloud(at / 17.0) * 0.4 - 0.5) * 0.55 * detail;
	float edge = known + rough;
	float blank = 1.0 - smoothstep(0.47, 0.5, edge);
	// A strong line at the edge, and two thinner ones on the paper, like a coast on an old map.
	float line = 1.0 - smoothstep(0.0, 0.05, abs(edge - 0.5));
	float echo = (1.0 - smoothstep(0.0, 0.03, abs(edge - 0.3))) * 0.45 + (1.0 - smoothstep(0.0, 0.03, abs(edge - 0.14))) * 0.25;
	echo *= step(0.03, known);
	float stain = cloud(at / 420.0) * 0.1 + cloud(at / 90.0) * 0.05 - 0.07;
	vec3 sheet = paper + stain * detail - echo * detail * (paper - ink) * 0.7;
	float hatch = smoothstep(0.62, 0.95, abs(fract((at.x + at.y * 2.0) / 26.0 + cloud(at / 60.0) * 0.4) * 2.0 - 1.0)) * 0.10 * detail;
	float dark = (1.0 - smoothstep(0.25, 0.75, watched)) * (0.34 + hatch);
	vec3 colour = mix(ink, sheet, blank);
	float cover = max(blank, dark * (1.0 - blank));
	colour = mix(colour, ink, line * 0.85 * detail);
	cover = max(cover, line * 0.85 * detail);
	COLOR = vec4(colour, cover);
}
