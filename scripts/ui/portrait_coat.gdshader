shader_type canvas_item;
// The coat of a portrait in the colour of its side.

#include "res://scripts/world/views/cloth.gdshaderinc"

uniform float side = 1.0;

void fragment() {
	COLOR.rgb = cloth_of(COLOR.rgb, side);
}
