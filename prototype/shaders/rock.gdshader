shader_type spatial;
// Un bloc de roche. La couleur vient de l'instance, l'état de INSTANCE_CUSTOM :
// x = fissures, y = mouillé, z = en feu, w = genre de bloc / 16.

varying vec3 wp;
varying flat vec4 state;

// Hachage entier : la version à base de sinus laisse des joints visibles sur certaines cartes.
float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(floor(p + 0.5)) + 32768) * uvec2(1597334677u, 3812015801u);
	uint h = q.x ^ q.y;
	h = (h ^ (h >> 15u)) * 2246822519u;
	h = (h ^ (h >> 13u)) * 3266489917u;
	return float((h ^ (h >> 16u)) & 0xffffffu) / 16777215.0;
}
vec2 hash2(vec2 p) { return vec2(hash(p), hash(p + 197.0)); }

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// x = distance au bord de cellule, y = identifiant, z = distance au centre
vec3 voronoi(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			float d = length(g + hash2(cell + g) - f);
			if (d < d1) { d2 = d1; d1 = d; id = hash(cell + g + 331.0); }
			else if (d < d2) { d2 = d; }
		}
	}
	return vec3(d2 - d1, id, d1);
}

void vertex() {
	state = INSTANCE_CUSTOM;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float bump = noise(wp.xy * 2.3 + wp.z * 3.1) - 0.5;
	VERTEX += NORMAL * bump * 0.13;
}

void fragment() {
	vec2 p = wp.xy + wp.z * 0.37;
	float kind = floor(state.w * 16.0 + 0.5);
	float grain = noise(p * 9.0) * 0.5 + noise(p * 23.0) * 0.3 + noise(p * 2.0) * 0.45;
	vec3 facet = voronoi(p * 2.6);
	vec3 color = COLOR.rgb * (0.62 + 0.5 * grain) * (0.86 + 0.28 * facet.y);
	color = mix(color, color * 0.6, smoothstep(0.07, 0.0, facet.x) * 0.55);
	float rough = 0.92;
	float metal = 0.0;
	vec3 glow = vec3(0.0);
	if (kind == 1.0) { // terre
		color = mix(color, vec3(dot(color, vec3(0.4))) * vec3(1.25, 0.95, 0.75), 0.45);
		color *= 0.85 + 0.3 * step(0.55, noise(p * 13.0));
	} else if (kind == 3.0) { // or
		vec3 nugget = voronoi(p * 3.4 + 7.0);
		float vein = smoothstep(0.36, 0.26, nugget.z) * step(0.35, nugget.y);
		color = mix(color, vec3(1.0, 0.72, 0.22), vein);
		rough = mix(rough, 0.25, vein);
		metal = vein * 0.75;
		glow += vec3(1.0, 0.62, 0.15) * vein * 0.28;
	} else if (kind == 4.0) { // grisou
		float bubble = smoothstep(0.34, 0.22, voronoi(p * 3.0 + vec2(0.0, -TIME * 0.12)).z);
		color = mix(color * vec3(0.75, 1.0, 0.6), vec3(0.6, 0.9, 0.25), bubble * 0.7);
		glow += vec3(0.45, 0.85, 0.15) * bubble * (0.22 + 0.12 * sin(TIME * 3.0 + p.x * 4.0));
	} else if (kind == 5.0) { // gravier
		vec3 pebble = voronoi(p * 5.0);
		color = mix(color * 0.45, color * (0.8 + 0.55 * pebble.y), smoothstep(0.03, 0.16, pebble.x));
	} else if (kind == 6.0) { // braise
		vec3 ember = voronoi(p * 2.2);
		float heat = smoothstep(0.17, 0.0, ember.x);
		color *= 0.4;
		glow += vec3(1.0, 0.28, 0.06) * heat * (1.5 + 0.5 * sin(TIME * 2.0 + p.y * 3.0));
	} else if (kind == 9.0) { // glace
		vec3 shard = voronoi(p * 1.7 + 3.0);
		color = mix(vec3(0.62, 0.85, 1.0), vec3(0.9, 0.97, 1.0), shard.y) * (0.75 + 0.25 * grain);
		color = mix(color, vec3(1.0), smoothstep(0.05, 0.0, shard.x) * 0.7);
		rough = 0.12;
		glow += vec3(0.25, 0.45, 0.6) * 0.16;
	} else if (kind == 10.0) { // boue
		float blob = smoothstep(0.42, 0.2, voronoi(p * 2.4 + vec2(0.0, TIME * 0.07)).z);
		color = mix(vec3(0.3, 0.26, 0.1), vec3(0.5, 0.52, 0.16), blob) * (0.8 + 0.3 * grain);
		rough = 0.18;
	} else if (kind == 11.0) { // champignon
		vec3 dots = voronoi(p * 3.1 + 11.0);
		float dot_mask = smoothstep(0.3, 0.2, dots.z) * step(0.4, dots.y);
		color = mix(vec3(0.82, 0.3, 0.55) * (0.8 + 0.3 * grain), vec3(1.0, 0.95, 0.88), dot_mask);
		rough = 0.5;
		glow += vec3(0.9, 0.4, 0.7) * dot_mask * (0.2 + 0.12 * sin(TIME * 2.0 + p.x));
	} else if (kind == 12.0) { // texture manquante
		vec2 jitter = vec2(step(0.96, hash(vec2(floor(TIME * 7.0), floor(p.y * 3.0)))) * 0.25, 0.0);
		vec2 tile = floor((p + jitter) * 4.0);
		float check = mod(tile.x + tile.y, 2.0);
		color = mix(vec3(0.02), vec3(1.0, 0.0, 0.86), check);
		rough = 1.0;
		glow += vec3(1.0, 0.0, 0.86) * check * 0.3;
	} else if (kind == 13.0) { // carton
		float plank = smoothstep(0.03, 0.0, abs(fract(p.y * 2.0) - 0.5)) + smoothstep(0.02, 0.0, abs(fract(p.x + 0.5) - 0.5));
		color = vec3(0.72, 0.55, 0.34) * (0.8 + 0.3 * noise(p * vec2(30.0, 4.0)));
		color = mix(color, color * 0.45, clamp(plank, 0.0, 1.0));
		rough = 0.85;
	} else if (kind == 14.0) { // béton
		color = vec3(0.56, 0.57, 0.6) * (0.8 + 0.25 * noise(p * 40.0)) * (0.92 + 0.12 * noise(p * 3.0));
		color = mix(color, color * 0.55, smoothstep(0.03, 0.0, abs(fract(p.x * 0.5) - 0.5)));
		rough = 0.95;
	}
	float cracks = state.x;
	if (cracks > 0.01) {
		float line = smoothstep(0.02 + 0.09 * cracks, 0.0, voronoi(p * (1.4 + cracks * 1.5) + 40.0).x);
		color = mix(color, vec3(0.03, 0.02, 0.04), line * min(1.0, cracks * 1.7));
	}
	color *= mix(1.0, 0.55, state.y);
	rough = mix(rough, 0.12, state.y * 0.85);
	if (state.y > 0.0) { color += vec3(0.0, 0.05, 0.08) * state.y; }
	if (state.z > 0.0) {
		float flame = noise(vec2(p.x * 4.0, p.y * 3.0 - TIME * 3.5)) * noise(p * 7.0 + TIME);
		glow += mix(vec3(0.75, 0.1, 0.01), vec3(1.0, 0.5, 0.1), flame) * state.z * (0.22 + 1.5 * flame);
	}
	ALBEDO = color;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.35;
	EMISSION = glow;
}
