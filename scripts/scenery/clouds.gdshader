shader_type canvas_item;
render_mode blend_mul, unshaded;  // unshaded: the colour of the hour is not laid on twice
// Shadows of clouds that drift over the land. The quad covers the screen; `area` is what it shows.

uniform sampler2D grain : filter_linear, repeat_enable;
uniform vec4 area;
uniform float dark = 0.15;
uniform vec3 tone : source_color = vec3(0.45, 0.50, 0.72);
uniform float drift = 0.0;

void fragment() {
	vec2 at = area.xy + UV * area.zw;
	vec2 p = at * vec2(1.0, 1.9) / 7600.0 - vec2(drift, drift * 0.24);
	float cloud = textureLod(grain, p, 0.0).r * 0.62 + textureLod(grain, p * 2.7 + 0.31, 0.0).g * 0.26 + textureLod(grain, at * vec2(1.0, 1.9) / 1500.0 - vec2(drift * 3.0, 0.0), 0.0).b * 0.12;
	float cover = smoothstep(0.55, 0.625, cloud);
	COLOR = vec4(mix(vec3(1.0), tone, cover * dark), 1.0);
}
