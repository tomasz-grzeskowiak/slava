shader_type canvas_item;
// The falcon comes from the pictures of the map, whose alpha also holds the place of the contour
// (see scripts/world/views/person_figure.gdshader): from 1 to 0.5 the bird, from 0.5 to 0 the line.

uniform vec3 ink : source_color = vec3(0.17, 0.11, 0.10);

void fragment() {
	float line = smoothstep(0.25, 0.6, COLOR.a * 2.0);
	COLOR.rgb = mix(ink, COLOR.rgb, clamp(COLOR.a * 2.0 - 1.0, 0.0, 1.0));
	COLOR.a = line;
}
