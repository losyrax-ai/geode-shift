shader_type spatial;
// Le fond des galeries, plus sombre que la roche. Une seule plaque pour toutes les couches.

uniform vec3 tints[5] : source_color;
uniform float rows[5];
// Fenêtres percées dans le fond : centre (x, y) et demi-taille (z, w).
uniform vec4 holes[6];
varying vec3 wp;

// Hachage entier : la version à base de sinus laisse des joints visibles sur certaines cartes.
float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(floor(p + 0.5)) + 32768) * uvec2(1597334677u, 3812015801u);
	uint h = q.x ^ q.y;
	h = (h ^ (h >> 15u)) * 2246822519u;
	h = (h ^ (h >> 13u)) * 3266489917u;
	return float((h ^ (h >> 16u)) & 0xffffffu) / 16777215.0;
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	for (int i = 0; i < 6; i++) {
		if (holes[i].z > 0.0 && abs(wp.x - holes[i].x) < holes[i].z && abs(wp.y - holes[i].y) < holes[i].w) { discard; }
	}
	float n = noise(wp.xy * 0.9) * 0.5 + noise(wp.xy * 3.7) * 0.3 + noise(wp.xy * 11.0) * 0.2;
	float ledge = smoothstep(0.42, 0.5, noise(wp.xy * vec2(0.8, 2.2) + 90.0));
	float depth = -wp.y + (noise(wp.xy * 0.7 + 50.0) - 0.5) * 4.0;
	vec3 tint = tints[0];
	for (int i = 1; i < 5; i++) { tint = mix(tint, tints[i], smoothstep(rows[i] - 1.5, rows[i] + 1.5, depth)); }
	ALBEDO = tint * (0.16 + 0.3 * n) * mix(0.75, 1.1, ledge);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
