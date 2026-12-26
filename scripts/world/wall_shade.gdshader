shader_type canvas_item;
// The shadow of a wall, see Shades.draw_wall(). UV.y is how high above the ground a corner is.

global uniform float sun_lean;
const float USUAL = 0.62;

void vertex() {
	VERTEX.x -= UV.y * (sun_lean - USUAL);
}
