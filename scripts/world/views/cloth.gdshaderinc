// The colour of clothes says whose the person is. Code 0 are the bandits: black cloth, and what was
// red on it becomes crimson. 0.2, 0.4 and 0.6 are the other villages, whose clothes are dyed in their
// colour. So friend and foe differ even when both are archers. 1 = the first village: no change.
// PersonFigure.dye() gives the code of a side.

vec3 enemy_cloth(vec3 c) {
	float level = dot(c, vec3(0.38, 0.54, 0.08));
	float red = smoothstep(0.22, 0.4, c.r - max(c.g, c.b)) * smoothstep(1.9, 2.6, c.r / max(c.g, 0.01));
	vec3 black = level * mix(vec3(0.36, 0.33, 0.42), vec3(0.62, 0.58, 0.66), smoothstep(0.55, 0.95, level));
	vec3 crimson = level * vec3(1.35, 0.12, 0.2);
	return mix(black, crimson, red);
}

// The folds and the light parts of the cloth stay, the colour changes.
vec3 dyed_cloth(vec3 c, float code) {
	vec3 dye = code < 0.3 ? vec3(0.30, 0.55, 0.95) : (code < 0.5 ? vec3(0.36, 0.76, 0.38) : vec3(0.72, 0.42, 0.9));
	float level = dot(c, vec3(0.38, 0.54, 0.08));
	return mix(c, dye * (0.12 + level * 1.35), 0.62);
}

vec3 cloth_of(vec3 c, float code) {
	if (code < 0.1) {
		return enemy_cloth(c);
	}
	return code < 0.7 ? dyed_cloth(c, code) : c;
}
