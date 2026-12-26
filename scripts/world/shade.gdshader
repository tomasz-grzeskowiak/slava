shader_type canvas_item;
// The outline of a picture in one colour, laid on the ground. The picture is laid down for the sun
// of a usual day (Shades.LEAN); in the morning and in the evening shadows are longer.

global uniform float sun_lean;
uniform vec3 shade : source_color = vec3(0.2, 0.18, 0.24);
const float USUAL = 0.62;

void vertex() {
	VERTEX.x += VERTEX.y * (sun_lean - USUAL);
}

void fragment() {
	COLOR = vec4(shade, smoothstep(0.35, 0.65, texture(TEXTURE, UV).a));
}
