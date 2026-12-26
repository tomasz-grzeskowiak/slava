shader_type canvas_item;
// The edges of the screen a little darker, like an old picture.
uniform float strength = 0.30;

void fragment() {
	vec2 from_middle = (UV - 0.5) * vec2(1.75, 1.85);
	COLOR = vec4(0.09, 0.05, 0.04, strength * smoothstep(0.62, 1.32, length(from_middle)));
}
