shader_type canvas_item;
// The shadow of a house. A house does not stand on one point like a tree: the picture is seen as
// two walls that stand on the front edges of its plot, one going up to the left and one to the
// right of the lowest corner. For every point of the ground this looks up which point of the picture
// stands between it and the sun. The node draws its rectangle, larger than any shadow.

global uniform float sun_lean;
uniform vec4 frame;          // the picture around the lowest corner of the plot: x, y, width, height
uniform bool turned = false; // the picture is a mirror image
uniform float hidden = 0.0;  // the upper part of the picture that is not built yet, 0..1
uniform vec3 shade : source_color = vec3(0.2, 0.18, 0.24);
const float FLAT = 0.16;

varying vec2 at;

void vertex() {
	at = VERTEX;
}

// The point of the picture this far to the side and this high above the foot of its wall; z = 0
// where there is no picture.
vec3 spot(float x, float high) {
	vec2 uv = (vec2(x, -abs(x) * 0.5 - high) - frame.xy) / frame.zw;
	bool outside = high < -6.0 || uv.x < 0.0 || uv.x > 1.0 || uv.y < hidden || uv.y > 1.0;
	return vec3(turned ? 1.0 - uv.x : uv.x, uv.y, outside ? 0.0 : 1.0);
}

void fragment() {
	float right = -(at.y + at.x * 0.5) / (FLAT + sun_lean * 0.5);
	float left = (at.y - at.x * 0.5) / max(sun_lean * 0.5 - FLAT, 0.02);
	float x_right = at.x + sun_lean * right;
	float x_left = at.x + sun_lean * left;
	vec3 one = spot(x_right, right);
	vec3 other = spot(x_left, left);
	float a = textureLod(TEXTURE, one.xy, 0.0).a * one.z * step(0.0, x_right);
	a = max(a, textureLod(TEXTURE, other.xy, 0.0).a * other.z * step(x_left, 0.0));
	COLOR = vec4(shade, smoothstep(0.35, 0.65, a));
}
