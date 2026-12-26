shader_type canvas_item;
// Paints the land straight from the plan of the map, with the strokes of a brush, so it is sharp at any
// zoom and a map can be as large as it likes. The three plans have one point per map cell; a
// smooth curve through the points and some noise turn square cells into shores and paths:
//   ground   red: grazed   green: flowers in bloom   blue: trodden   alpha: road
//   land     red: water    green: thicket            blue: depth of the water   alpha: planned road
//   cover    red: sand     green: rock               blue: ripe grain   alpha: marsh
// Widths and sizes are in pixels of the map.

uniform sampler2D ground : filter_linear, repeat_disable;
uniform sampler2D land : filter_linear, repeat_disable;
uniform sampler2D cover : filter_linear, repeat_disable;
uniform sampler2D grain : filter_linear, repeat_enable;  // noise: large, middle, small patches, points
uniform sampler2D brush : filter_linear_mipmap, repeat_enable;  // strokes: meadow, water, earth
uniform vec2 cells;
uniform vec2 tile = vec2(128.0, 64.0);
uniform vec3 grass[3] : source_color;    // shade, usual, light
uniform vec3 wood[2] : source_color;     // the ground between trees
uniform vec3 soil[3] : source_color;     // trodden, road, middle of a road
uniform vec3 water[4] : source_color;    // foam, shallow, middle, deep
uniform vec3 stone[2] : source_color;
uniform vec3 sand[2] : source_color;
uniform vec3 crop[2] : source_color;
uniform vec3 petal[3] : source_color;
uniform vec4 under_flowers : source_color = vec4(0.0);  // the ground under flowers where the grass is not green
uniform vec3 ink : source_color = vec3(0.2, 0.14, 0.12);
uniform float power = 1.0; // how strong the strokes of the brush are
uniform float still = 0.0;  // 1 = the water does not move
uniform float rich = 1.0;   // 0 = without what is only there to please the eye
uniform float growth = 1.0; // how thick the tufts of grass are
uniform vec3 shore_life = vec3(0.0);  // how many reeds, water lilies and pieces of ice, 0..1
uniform float bank_height = 11.0;     // pixels; the side of the land that can be seen above water

varying vec2 world;

void vertex() {
	world = VERTEX;
}

vec4 curve(sampler2D plan, vec2 cell) {
	vec2 q = cell - 0.5;
	vec2 i = floor(q);
	vec2 f = q - i;
	vec2 f2 = f * f;
	vec2 f3 = f2 * f;
	vec2 w1 = (4.0 - 6.0 * f2 + 3.0 * f3) / 6.0;
	vec2 w3 = f3 / 6.0;
	vec2 g1 = (1.0 + 3.0 * f + 3.0 * f2 - 3.0 * f3) / 6.0 + w3;
	vec2 g0 = 1.0 - g1;
	vec2 a = (i - 0.5 + w1 / g0) / cells;
	vec2 b = (i + 1.5 + w3 / g1) / cells;
	return (textureLod(plan, a, 0.0) * g0.x + textureLod(plan, vec2(b.x, a.y), 0.0) * g1.x) * g0.y
			+ (textureLod(plan, vec2(a.x, b.y), 0.0) * g0.x + textureLod(plan, b, 0.0) * g1.x) * g1.y;
}

float line_to(vec2 p, vec2 a, vec2 b) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0));
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// A patch of cells `size` pixels large, every row pushed aside by another amount. Returns the point
// in its cell; `id` is the number of the cell.
vec2 beds(vec2 size, float seed, out vec2 id) {
	float row = floor(world.y / size.y);
	float x = world.x + hash(vec2(row, seed)) * size.x;
	id = vec2(floor(x / size.x), row);
	return vec2(x, world.y) - id * size;
}

void fragment() {
	float px = length(vec2(dFdx(world.x), dFdy(world.x)));  // map pixels per screen pixel
	vec4 broad = textureLod(grain, world * vec2(1.0, 2.0) / 9000.0, 0.0);
	vec4 near = textureLod(grain, world * vec2(1.0, 2.0) / 1500.0, 0.0);
	vec2 w = world / tile;
	vec2 cell = vec2(w.x + w.y, w.y - w.x);
	vec2 wobble = (vec2(near.g, near.b) - 0.5) * vec2(0.34, 0.16) + (vec2(near.b, near.r) - 0.5) * vec2(0.1, 0.3);
	vec2 at = cell + wobble;
	vec4 g = curve(ground, at);
	vec4 l = curve(land, at);
	vec4 v = curve(cover, at);

	// Distance to an edge in screen pixels, > 0 inside. The planned values change evenly near it.
	#define EDGE(value, level) ((value - (level)) / max(length(vec2(dFdx(value), dFdy(value))), 0.00002))
	#define INSIDE(d) clamp((d) + 0.5, 0.0, 1.0)
	#define INKED(d, wide) (1.0 - smoothstep(max(wide / px, 0.45) - 0.5, max(wide / px, 0.45) + 0.6, abs(d)))
	float pen = 0.55 + 0.75 * near.b;     // a hand does not draw evenly
	float detail = 1.0 - smoothstep(1.3, 2.4, px);  // small strokes would flicker from far away

	float moving = TIME * (1.0 - still);
	// Gusts of wind run over the land from the left.
	float gust = textureLod(grain, world * vec2(1.0, 1.8) / 2600.0 - vec2(moving * 0.028, moving * 0.006), 0.0).g;
	float lean = (sin(moving * 1.7 + world.x * 0.013 + world.y * 0.007) * 0.8 + (gust - 0.35) * 7.0) * rich;

	// Meadow: three tones that run into each other, and the strokes of the brush over them.
	float blades = textureLod(grain, vec2(world.x / 210.0, world.y / 620.0), 0.0).b - 0.5;
	float patches = broad.r * 0.62 + near.r * 0.38 + blades * 0.13 * detail * rich;
	vec3 fine = (texture(brush, world / 420.0).rgb - 0.5) * 2.0 * power;
	vec3 wide = (texture(brush, world / 1130.0 + 0.37).rgb - 0.5) * 2.0 * power;
	float tone_of = patches + fine.r * 0.10 + wide.r * 0.06;
	vec3 c = mix(grass[0], grass[1], smoothstep(0.24, 0.50, tone_of));
	c = mix(c, grass[2], smoothstep(0.50, 0.80, tone_of));
	c *= 1.0 + 0.34 * fine.r + 0.12 * wide.r;
	c = mix(c, mix(grass[0], wood[0], 0.55), 0.55 * smoothstep(0.36, 0.16, tone_of - (near.g - 0.5) * 0.3));
	c = mix(c, grass[2] * 1.06, 0.55 * smoothstep(0.62, 0.84, tone_of + (near.g - 0.5) * 0.3));
	if (rich * detail > 0.0) {  // short strokes in a lighter and a darker green
		vec2 id;
		vec2 q = beds(vec2(12.0, 9.0), 57.0, id);
		float h = hash(id + 63.0);
		if (hash(id + 91.0) < 0.22 + 1.1 * (near.g - 0.32)) {
			q -= vec2(3.0 + 6.0 * h, 8.6);
			float stroke = line_to(q, vec2(0.0), vec2((h - 0.5) * 3.0 + lean * 0.35, -3.6 - 4.4 * hash(id + 7.0)));
			vec3 tone = fract(h * 13.0) < 0.5 ? grass[2] * 1.07 : mix(grass[0], wood[1], 0.45);
			c = mix(c, tone, (1.0 - smoothstep(0.4, 0.5 + max(0.7, px), stroke)) * 0.62 * detail * rich);
		}
	}
	float marsh = v.a + (near.r - 0.5) * 0.7 + (broad.g - 0.5) * 0.5 + fine.r * 0.12;
	c = mix(c, mix(wood[0], water[2], 0.35), 0.42 * smoothstep(0.35, 0.95, marsh));

	// Grazed grass gets shorter and paler, then the soil shows through.
	float short_grass = g.r * 1.15 - near.g * 0.55 - near.b * 0.25;
	c = mix(c, mix(c, sand[0], 0.45), smoothstep(-0.04, 0.14, short_grass + fine.r * 0.10));
	c = mix(c, soil[1] * (1.0 + 0.3 * fine.b), 0.9 * smoothstep(0.44, 0.66, short_grass + fine.r * 0.14));
	if (rich * detail > 0.0 && g.r > 0.08) {  // what the cows left
		vec2 id;
		vec2 q = beds(vec2(15.0, 10.0), 77.0, id);
		float h = hash(id + 3.0);
		if (h < smoothstep(0.02, 0.4, short_grass) * 0.62) {
			q -= vec2(4.0 + 12.0 * h, 8.0);
			c = mix(c, mix(ink, grass[0], 0.55), (1.0 - smoothstep(0.4, 1.1, line_to(q, vec2(0.0), vec2(h * 4.0 - 1.0, -3.4)))) * 0.6 * detail);
		}
	}

	// Between the trees.
	float shade = l.g + (near.r - 0.5) * 0.30;
	c = mix(c, wood[0] * (1.0 + 0.4 * fine.r), smoothstep(0.16, 0.52, shade));
	c = mix(c, wood[1] * (1.0 + 0.4 * fine.r), smoothstep(0.52, 0.9, shade));

	// Sand and rock.
	float beach = v.r + (near.r - 0.5) * 0.16;
	float shifting = beach + fine.r * 0.10;
	c = mix(c, mix(sand[0], sand[1], smoothstep(0.45, 1.15, beach + (near.g - 0.5) * 0.8)) * (1.0 + 0.24 * fine.b), smoothstep(0.36, 0.52, shifting));
	float rock = v.g + (near.r - 0.5) * 0.12;
	float cliff = EDGE(rock, 0.45);
	vec3 bare = mix(stone[0] * 0.82, stone[0], smoothstep(0.25, 0.48, near.g + fine.b * 0.12));
	bare = mix(bare, stone[1], smoothstep(0.46, 0.72, near.g + fine.b * 0.12));
	bare = mix(bare, grass[0], 0.55 * smoothstep(0.52, 0.70, near.r + fine.r * 0.14) * growth);
	c = mix(c, bare * (1.0 + 0.40 * fine.b + 0.14 * wide.b), INSIDE(cliff));
	float crack = abs(near.g - 0.52) + abs(near.r - 0.5) * 0.08;
	c = mix(c, ink, INSIDE(cliff) * (1.0 - smoothstep(0.004, 0.012, crack)) * 0.55);
	c = mix(c, ink, INKED(cliff, 1.1 * pen) * 0.85);

	// Ripe grain stands in rows.
	float field = v.b + (near.r - 0.5) * 0.06;
	float hedge = EDGE(field, 0.5);
	float in_field = INSIDE(hedge);
	if (in_field > 0.0) {
		vec2 rows = vec2(world.x + world.y * 0.4, world.y * 0.92 - world.x * 0.18);
		vec2 block = floor(vec2(rows.x / 7.0 + 0.5 * mod(floor(rows.y / 11.0), 2.0), rows.y / 11.0));
		vec2 q = vec2(fract(rows.x / 7.0 + 0.5 * mod(floor(rows.y / 11.0), 2.0)) * 7.0 - 3.5, fract(rows.y / 11.0) * 11.0);
		float h = hash(block);
		vec3 ears = mix(crop[0], crop[1], smoothstep(0.30, 0.66, near.r + fine.r * 0.10));
		float ear = 1.0 - smoothstep(1.0, 1.9, length((q - vec2((h - 0.5) * 2.0, 3.5)) * vec2(1.0, 0.45)));
		ears = mix(ears, crop[1] * 1.12, ear * 0.75 * detail);
		ears = mix(ears, ink, (1.0 - smoothstep(0.35, 1.0, abs(q.x - (h - 0.5) * 2.0 - 1.4))) * step(4.0, q.y) * 0.32 * detail);
		// The wind runs over it in waves.
		float roll = textureLod(grain, vec2(world.x * 0.8 + world.y, world.y * 2.6) / 2100.0 - vec2(moving * 0.045, 0.0), 0.0).g + blades * 0.10;
		ears = mix(ears, crop[1] * 1.12, 0.55 * rich * smoothstep(0.47, 0.68, roll));
		c = mix(c, ears * (1.0 + 0.16 * wide.r), in_field);
	}
	c = mix(c, ink, INKED(hedge, 0.9 * pen) * 0.7);

	// Trodden ground and roads.
	float yard = g.b + (near.r - 0.5) * 0.5 + (near.b - 0.5) * 0.14;
	c = mix(c, mix(soil[0], soil[1], smoothstep(0.5, 1.1, yard)) * (1.0 + 0.32 * fine.b), 0.92 * smoothstep(0.36, 0.58, yard + fine.r * 0.16));
	float way = g.a + (near.g - 0.5) * 0.06 + fine.r * 0.055;
	float side = EDGE(way, 0.36);
	c = mix(c, mix(grass[0], soil[0], 0.35) * 0.72, 0.75 * smoothstep(0.17, 0.33, way) * (1.0 - l.r));
	vec3 earth_road = mix(soil[0] * 0.86, soil[1], smoothstep(0.36, 0.50, way));
	earth_road = mix(earth_road, soil[2], smoothstep(0.50, 0.66, way));
	float rut = way + (near.g - 0.5) * 0.10;
	earth_road = mix(earth_road, soil[0] * 0.80, 0.62 * smoothstep(0.07, 0.0, abs(rut - 0.63)));
	earth_road *= 1.0 + 0.30 * fine.b + 0.12 * fine.r;
	c = mix(c, earth_road, INSIDE(side));
	float plan = l.a;
	float planned = EDGE(plan, 0.36);
	float dashes = step(0.45, fract((world.x + world.y * 2.0) / 26.0));
	c = mix(c, soil[2], INSIDE(planned) * 0.34);
	c = mix(c, ink, INKED(planned, 1.1) * dashes * 0.8);

	// Water, darker away from the shore, with a light rim and an ink line around it.
	float pond = l.r + (near.b - 0.5) * 0.05;
	float shore = EDGE(pond, 0.46);
	float wet = INSIDE(shore);
	float bank = 0.0;
	if (wet > 0.0) {
		vec2 flow = vec2(moving * 0.006, moving * 0.002);
		float light_strokes = (texture(brush, world / vec2(560.0, 470.0) + flow).g - 0.5) * 2.0;
		vec3 deep = mix(water[1], water[2], smoothstep(0.04, 0.26, l.b + (near.r - 0.5) * 0.10));
		deep = mix(deep, water[3], smoothstep(0.24, 0.62, l.b));
		deep *= 1.0 + 0.36 * light_strokes;
		deep = mix(deep, water[0], 0.55 * smoothstep(0.42, 0.75, light_strokes));
		if (rich > 0.0 && l.b < 0.34) {
			// Waves come in and fade on the shore, broken lines that follow it.
			for (int k = 0; k < 2; k++) {
				float age = fract(moving * 0.055 + float(k) / 2.0 + near.r * 0.6);
				float wave = EDGE(l.b + (near.g - 0.5) * 0.05, mix(0.30, 0.035, age));
				float broken = smoothstep(0.42, 0.56, textureLod(grain, world * vec2(1.0, 2.0) / 640.0 + float(k) * 0.37, 0.0).g);
				deep = mix(deep, water[0], INKED(wave, 1.1) * broken * sin(age * PI) * 0.55 * (1.0 - smoothstep(2.2, 3.4, px)));
			}
		}
		deep = mix(water[0], deep, INSIDE(shore - (3.2 + 2.6 * near.g + 1.6 * rich * sin(moving * 0.9 + near.r * 20.0)) / px));
		// Ripples gather in places, they are not spread like a pattern.
		vec2 size = vec2(120.0, 46.0);
		float row = floor(world.y / size.y);
		vec2 p = vec2(world.x + hash(vec2(row, 5.0)) * size.x, world.y);
		vec2 b = vec2(floor(p.x / size.x), row);
		float h = hash(b + 11.0);
		float swell = still > 0.5 ? h : fract(h * 7.0 + TIME * 0.09);
		vec2 q = p - (b + vec2(0.3 + 0.4 * hash(b + 3.0) + 0.06 * swell, 0.3 + 0.4 * h)) * size;
		float many = textureLod(grain, (b * size) * vec2(1.0, 2.0) / 2400.0, 0.0).g;
		float half_wave = 7.0 + 22.0 * h * mix(1.0, many * 1.5, rich);
		float arc = abs(q.y - 3.0 * (q.x * q.x) / (half_wave * half_wave) + 2.0);
		float ripple = (1.0 - smoothstep(0.5, 0.5 + max(1.0, px), arc)) * (1.0 - smoothstep(half_wave * 0.75, half_wave, abs(q.x)));
		ripple *= smoothstep(0.0, 0.25, swell) * (1.0 - smoothstep(0.7, 1.0, swell)) * step(mix(0.38, 1.15 - 1.35 * many, rich), hash(b + 23.0)) * smoothstep(6.0, 12.0, shore * px);
		deep = mix(deep, water[0], ripple * 0.75 * (1.0 - smoothstep(2.2, 3.4, px)));
		if (rich * detail > 0.0) {
			// The sun glitters.
			vec2 id;
			vec2 s = beds(vec2(96.0, 54.0), 15.0, id);
			float turn = hash(id + 37.0);
			s -= vec2(20.0 + 56.0 * hash(id + 5.0), 14.0 + 26.0 * turn);
			float glint = pow(max(0.0, sin(moving * (0.5 + 0.5 * turn) + turn * 40.0)), 12.0) * step(0.62, hash(id + 71.0)) * smoothstep(0.1, 0.25, l.b);
			float star = max(1.0 - smoothstep(0.3, 1.2, abs(s.y) + 0.10 * abs(s.x)), 1.0 - smoothstep(0.3, 1.2, abs(s.x) + 0.16 * abs(s.y)));
			deep = mix(deep, vec3(1.0, 0.99, 0.93), star * glint * detail * 0.9);
			// Leaves of water lilies, or ice in winter.
			float calm = smoothstep(0.05, 0.10, l.b) * (1.0 - smoothstep(0.30, 0.42, l.b));
			vec2 f = beds(vec2(46.0, 27.0), 25.0, id);
			float colony = textureLod(grain, (id * vec2(46.0, 27.0)) * vec2(1.0, 2.0) / 1900.0, 0.0).g;
			float a = hash(id + 19.0);
			if (shore_life.y > 0.0 && a < smoothstep(0.52, 0.66, colony) * shore_life.y) {
				f -= vec2(15.0 + 16.0 * hash(id + 2.0) + 1.5 * sin(moving * 0.6 + a * 30.0), 11.0 + 6.0 * hash(id + 8.0));
				vec2 leaf = f * vec2(1.0, 1.9);
				float r = length(leaf);
				float notch = smoothstep(0.0, 1.2, abs(leaf.y - leaf.x * (a * 6.0 - 1.5)) - 0.10 * r + 2.2 * step(0.0, -leaf.x));
				float big = 7.0 + 6.0 * hash(id + 29.0);
				float on = calm * detail;
				deep = mix(deep, ink, (1.0 - smoothstep(big + 0.6, big + 1.6, r)) * 0.8 * on);
				deep = mix(deep, mix(grass[1], vec3(0.33, 0.52, 0.30), 0.6), (1.0 - smoothstep(big - 0.7, big + 0.3, r)) * notch * on);
				if (hash(id + 83.0) < 0.35) {
					vec2 bud = (f - vec2(2.0, -4.0));
					float petals = length(bud * vec2(1.0, 1.25)) - 0.9 * cos(atan(bud.y, bud.x) * 6.0);
					deep = mix(deep, ink, (1.0 - smoothstep(4.4, 5.3, petals)) * on * 0.85);
					deep = mix(deep, vec3(0.99, 0.95, 0.93), (1.0 - smoothstep(3.2, 4.0, petals)) * on);
					deep = mix(deep, vec3(0.94, 0.76, 0.34), (1.0 - smoothstep(1.0, 1.8, length(bud))) * on);
				}
			}
			if (shore_life.z > 0.0) {
				vec2 e = beds(vec2(150.0, 74.0), 35.0, id);
				float i = hash(id + 41.0);
				if (i < shore_life.z) {
					e -= vec2(60.0 + 26.0 * hash(id + 6.0) + 6.0 * sin(moving * 0.12 + i * 40.0), 34.0 + 6.0 * i);
					float way = atan(e.y * 2.0, e.x);
					float edge_of = (26.0 + 20.0 * hash(id + 12.0)) * (1.0 + 0.16 * sin(way * 3.0 + i * 30.0) + 0.09 * sin(way * 7.0 + i * 70.0));
					float r = length(e * vec2(1.0, 2.0));
					float side_of_ice = length((e - vec2(0.0, 4.0)) * vec2(1.0, 2.0));
					float on = detail * smoothstep(0.10, 0.22, l.b);
					deep = mix(deep, mix(water[1], ink, 0.25), (1.0 - smoothstep(edge_of, edge_of + 1.5, side_of_ice)) * on);
					deep = mix(deep, ink, (1.0 - smoothstep(edge_of + 1.0, edge_of + 2.4, r)) * on * 0.7);
					deep = mix(deep, vec3(0.93, 0.96, 0.98), (1.0 - smoothstep(edge_of - 1.4, edge_of, r)) * on);
				}
			}
		}
		if (rich > 0.0 && l.r < 0.98) {
			// The land lies higher than the water: where it ends towards us, its side can be seen.
			vec2 up = (world - vec2(0.0, bank_height)) / tile;
			float above = curve(land, vec2(up.x + up.y, up.y - up.x) + wobble).r + (near.b - 0.5) * 0.05;
			bank = INSIDE(-EDGE(above, 0.46));
			float strokes = textureLod(grain, vec2(world.x / 170.0, world.y / 900.0), 0.0).b;
			vec3 earth = mix(mix(soil[0], ink, 0.42), mix(soil[0], ink, 0.60), INSIDE(EDGE(strokes, 0.5)));
			earth = mix(earth, ink, INKED(EDGE(above, 0.46), 1.0 * pen) * 0.75);
			deep = mix(deep, earth, bank * (1.0 - smoothstep(0.4, 0.5, curve(ground, at).a)));
		}
		c = mix(c, deep, wet);
	}
	c = mix(c, ink, INKED(shore, 0.8 * pen) * 0.55);

	// Tufts and flowers stand on open grass only.
	float open_grass = (1.0 - wet) * (1.0 - in_field) * (1.0 - INSIDE(side + 2.0)) * (1.0 - INSIDE(EDGE(beach, 0.44))) * (1.0 - INSIDE(cliff))
			* (1.0 - INSIDE(EDGE(yard, 0.40))) * detail;
	float garden = open_grass / max(detail, 0.001) * (1.0 - smoothstep(3.6, 6.0, px));  // flowers show from farther away
	open_grass *= detail;
	if (garden > 0.0) {
		// Tufts of grass in groups, small and large.
		for (int k = 0; k < 2; k++) {
			vec2 size = k == 0 ? vec2(46.0, 30.0) : vec2(31.0, 23.0);
			vec2 id;
			vec2 q = beds(size, 1.0 + float(k) * 8.0, id);
			float h = hash(id + float(k) * 50.0);
			float group = textureLod(grain, id * size * vec2(1.0, 2.0) / 1300.0, 0.0).g;
			if (h < mix(k == 0 ? 0.3 : 0.0, 0.03 + 2.6 * (group - 0.50), rich) * growth * mix(1.0, 0.72, rich)) {
				q -= vec2(0.3 + 0.4 * hash(id + 9.0), 0.72 + 0.24 * hash(id + 17.0)) * size;
				float tall = (k == 0 ? 7.0 : 5.0) + 7.0 * hash(id + 31.0) * mix(0.6, clamp((group - 0.42) * 4.5, 0.2, 1.3), rich);
				float bend = lean * tall * 0.09;
				float d = min(line_to(q, vec2(0.0), vec2(0.4 + bend, -tall)), min(line_to(q, vec2(-2.0, 0.0), vec2(-4.6 + bend, -tall * 0.7)), line_to(q, vec2(2.0, 0.0), vec2(4.8 + bend, -tall * 0.66))));
				if (tall > 10.0) {
					d = min(d, min(line_to(q, vec2(-3.4, 0.0), vec2(-8.0 + bend, -tall * 0.42)), line_to(q, vec2(3.4, 0.0), vec2(8.4 + bend, -tall * 0.4))));
				}
				c = mix(c, mix(ink, grass[0], 0.62), (1.0 - smoothstep(0.45, 0.45 + max(0.7, px), d)) * open_grass * 0.62);
			}
		}
		// Darker grass where flowers grow, so that they shine.
		float bed_of = smoothstep(0.15, 0.75, g.g + fine.r * 0.25 + (near.g - 0.5) * 0.5 * under_flowers.a);
		c = mix(c, mix(c * vec3(0.80, 0.90, 0.72), under_flowers.rgb * (1.0 + 0.5 * fine.r), under_flowers.a * smoothstep(0.2, 0.75, bed_of + fine.r * 0.35)), bed_of * garden);
		// Flowers: daisies, poppies and buttercups, or what stands for them in other lands.
		for (int k = 0; k < 2; k++) {
			vec2 bed = k == 0 ? vec2(27.0, 19.0) : vec2(39.0, 25.0);
			float seed = float(k) * 40.0;
			float line = floor(world.y / bed.y);
			vec2 fp = vec2(world.x + hash(vec2(line, 2.0 + seed)) * bed.x, world.y);
			vec2 fb = vec2(floor(fp.x / bed.x), line);
			vec2 heart = (fb + vec2(0.3 + 0.4 * hash(fb + 3.0 + seed), 0.34 + 0.24 * hash(fb + 13.0 + seed))) * bed;
			vec2 hw = (heart - vec2(fp.x - world.x, 0.0)) / tile;
			float bloom = textureLod(ground, vec2(hw.x + hw.y, hw.y - hw.x) / cells, 0.0).g;
			float bunch = textureLod(grain, heart * vec2(1.0, 2.0) / 900.0, 0.0).g;
			if (hash(fb + 23.0 + seed) < bloom * mix(0.35 + 0.5 * near.r, 0.30 + 1.7 * (bunch - 0.36), rich)) {
				vec2 q = fp - heart;
				float kind = hash(fb + 41.0 + seed) * 0.72 + 0.28 * smoothstep(0.35, 0.65, textureLod(grain, heart.yx / 1700.0, 0.0).g);
				int which = kind < 0.40 ? 0 : (kind < 0.66 ? 1 : 2);
				vec3 tone = petal[which];
				float size_of = max((which == 2 ? 3.4 : 4.7) + 1.5 * hash(fb + 5.0 + seed), 1.5 * px);
				float stem = line_to(q, vec2(0.0), vec2(-lean * 0.6, 8.5));
				c = mix(c, mix(ink, grass[0], 0.4), (1.0 - smoothstep(0.4, 1.1, stem)) * garden * detail * 0.8);
				vec2 face = q * vec2(1.0, 1.18);
				float turn = atan(face.y, face.x) + hash(fb + 61.0) * TAU;
				float petals = which == 0 ? 7.0 : (which == 1 ? 4.0 : 5.0);
				float r = length(face) + rich * detail * 0.17 * size_of * (1.0 - cos(turn * petals)) * (which == 1 ? 0.6 : 1.0);
				c = mix(c, ink, (1.0 - smoothstep(size_of + 0.3, size_of + 1.1, r)) * garden * 0.75);
				c = mix(c, tone, (1.0 - smoothstep(size_of - 0.7, size_of, r)) * garden);
				vec3 middle = which == 0 ? petal[2] : mix(tone, ink, which == 1 ? 0.75 : 0.35);
				c = mix(c, middle, (1.0 - smoothstep(size_of * 0.26, size_of * 0.26 + 0.7, length(face))) * garden * detail * rich);
			}
		}
	}
	// Reeds along the shore: green stalks with brown heads that sway in the wind.
	if (shore_life.x > 0.0 && rich * detail > 0.0 && l.r > 0.12 && l.r < 0.97) {
		for (int k = 0; k < 2; k++) {
			vec2 id;
			vec2 size = vec2(k == 0 ? 17.0 : 23.0, 46.0);
			vec2 q = beds(size, 6.0 + float(k) * 31.0, id);
			float h = hash(id + 15.0 + float(k) * 9.0);
			float group = textureLod(grain, id * size * vec2(1.0, 2.0) / 1700.0 + 0.3, 0.0).g;
			vec2 root = vec2(0.35 + 0.3 * h, 0.80 + 0.18 * hash(id + 2.0)) * size;
			// Water is needed at the root, not where the stalk is seen.
			vec2 foot = (world - q + root) / tile;
			float wet_foot = textureLod(land, vec2(foot.x + foot.y, foot.y - foot.x) / cells, 0.0).r;
			if (h < 3.2 * (group - 0.50) * shore_life.x + 0.2 * shore_life.x && wet_foot > 0.30 && wet_foot < 0.97) {
				q -= root;
				float tall = 20.0 + 16.0 * hash(id + 28.0);
				float bend = lean * 0.75 + (h - 0.5) * 5.0;
				float stalk = min(line_to(q, vec2(0.0), vec2(bend * 0.4, -tall * 0.5)), line_to(q, vec2(bend * 0.4, -tall * 0.5), vec2(bend, -tall)));
				float leaf = min(line_to(q, vec2(0.0), vec2(5.0 + bend, -tall * 0.66)), line_to(q, vec2(0.0), vec2(-4.5 + bend * 0.7, -tall * 0.52)));
				float head = line_to(q, vec2(bend * 0.92, -tall * 0.80), vec2(bend, -tall));
				vec3 green = mix(wood[1], grass[2], 0.45);
				c = mix(c, ink, (1.0 - smoothstep(1.0, 1.9, min(stalk, leaf))) * detail * 0.85);
				c = mix(c, green, (1.0 - smoothstep(0.4, 1.0, min(stalk, leaf))) * detail);
				if (h < 0.5) {
					c = mix(c, ink, (1.0 - smoothstep(2.2, 3.1, head)) * detail * 0.9);
					c = mix(c, vec3(0.48, 0.30, 0.18), (1.0 - smoothstep(1.3, 2.1, head)) * detail);
				}
			}
		}
	}
	c *= 0.975 + 0.05 * textureLod(grain, world / 700.0, 0.0).a;  // paper
	COLOR = vec4(c, 1.0);
}
