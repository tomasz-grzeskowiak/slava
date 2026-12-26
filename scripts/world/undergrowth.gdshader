shader_type canvas_item;
// One picture out of a sheet for every stone and plant. The custom data of an instance:
// red = column of the sheet, green = 1 for a plant, which sways, blue = its own moment.

uniform vec2 cells = vec2(8.0, 5.0);
uniform float row = 0.0;
uniform float wind = 1.0;

void vertex() {
	float high = 1.0 - UV.y;
	VERTEX.x += INSTANCE_CUSTOM.g * wind * high * sin(TIME * 1.6 + INSTANCE_CUSTOM.b * 40.0) * 0.035;
	UV = (vec2(INSTANCE_CUSTOM.r, row) + UV) / cells;
}
