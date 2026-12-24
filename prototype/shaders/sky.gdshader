shader_type spatial;
render_mode unshaded;
// Ciel de nuit au-dessus de la mine : lune, étoiles, collines.

// Hachage entier : la version à base de sinus laisse des joints visibles sur certaines cartes.
float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(floor(p + 0.5)) + 32768) * uvec2(1597334677u, 3812015801u);
	uint h = q.x ^ q.y;
	h = (h ^ (h >> 15u)) * 2246822519u;
	h = (h ^ (h >> 13u)) * 3266489917u;
	return float((h ^ (h >> 16u)) & 0xffffffu) / 16777215.0;
}

void fragment() {
	vec2 p = vec2(UV.x * 130.0, (1.0 - UV.y) * 44.0 - 5.0);
	vec3 sky = mix(vec3(0.42, 0.19, 0.3), vec3(0.06, 0.04, 0.13), smoothstep(0.0, 17.0, p.y));
	vec2 cell = floor(p * 1.6);
	float star = step(0.965, hash(cell)) * smoothstep(0.16, 0.0, length(fract(p * 1.6) - 0.5));
	sky += star * (0.6 + 0.4 * sin(TIME * 2.0 + hash(cell + 4.0) * 30.0)) * smoothstep(4.0, 9.0, p.y);
	float moon = length(p - vec2(76.0, 11.5));
	sky = mix(sky, vec3(1.0, 0.93, 0.78), smoothstep(1.75, 1.65, moon));
	sky += vec3(0.5, 0.4, 0.45) * 0.35 * exp(-moon * 0.35);
	float far = 3.4 + sin(p.x * 0.13) * 1.3 + sin(p.x * 0.31 + 2.0) * 0.6;
	sky = mix(sky, vec3(0.2, 0.09, 0.2), smoothstep(far + 0.05, far - 0.05, p.y));
	float near = 1.9 + sin(p.x * 0.09 + 4.0) * 0.9 + sin(p.x * 0.4) * 0.3;
	sky = mix(sky, vec3(0.11, 0.05, 0.13), smoothstep(near + 0.05, near - 0.05, p.y));
	ALBEDO = pow(sky, vec3(2.1));
}
