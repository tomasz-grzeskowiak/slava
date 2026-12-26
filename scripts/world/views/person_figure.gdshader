shader_type canvas_item;
// People are drawn much smaller than their pictures are stored. Mipmaps keep them calm
// when they move, but the usual level looks soft next to the buildings, so a sharper
// one is read here. "lit" is the short flash of a hit: colours get brighter, while dark
// outlines stay dark, so the person does not look like a ghost.
//
// tools/ink.py writes two things into the alpha of a picture: from 1 to 0.5 how much of a point the
// picture covers, from 0.5 to 0 how far it is from the edge. Drawn with green 0 a part shows only
// its outline, `rim` wide (0 = the whole width). PersonFigure draws all outlines first.
//
// Clothes come with less than 1 of red in their colour when they do not belong to the first
// village; cloth.gdshaderinc says what the numbers mean.

const float SHARPER = -1.0;  // mipmap levels

uniform bool lit = false;
uniform float rim = 0.12;
uniform vec3 ink : source_color = vec3(0.17, 0.11, 0.10);

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

#include "cloth.gdshaderinc"

void fragment() {
	vec4 picture = texture(TEXTURE, UV, SHARPER);
	COLOR = vec4(picture.rgb, clamp(picture.a * 2.0 - 1.0, 0.0, 1.0) * tint.a);
	if (tint.g < 0.5) {
		float soft = clamp(fwidth(picture.a) * 1.2, 0.03, 0.3);
		COLOR = vec4(ink, smoothstep(rim - soft, rim + soft, picture.a * 2.0) * tint.a);
	} else {
		COLOR.rgb = cloth_of(COLOR.rgb, tint.r);
	}
	if (lit) {
		COLOR.rgb *= vec3(1.6, 1.5, 1.35);
	}
}
