shader_type spatial;
// Overlapping scales on the body, wide plates on the belly. COLOR.a says how much belly.

uniform float depth = 0.5;
uniform float shine : hint_range(0.0, 1.0) = 0.24;

varying float belly;

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void vertex() {
	belly = COLOR.a;
}

// One layer of rounded, pointed scales. Returns height from 0 to 1.
float scale_height(vec2 uv) {
	float best = 0.0;
	for (int i = 0; i < 2; i++) {
		vec2 p = uv + vec2(0.5 * float(i), 0.5 * float(i));
		vec2 c = fract(p) - 0.5;
		// Each scale is tallest near its tip and dives under the next one.
		float shape = 1.0 - smoothstep(0.22, 0.6, length(vec2(c.x * 0.95, c.y * (c.y > 0.0 ? 0.72 : 1.05))));
		best = max(best, shape * (0.62 + 0.38 * (c.y + 0.5)));
	}
	return best;
}

float plate_height(float v) {
	float f = fract(v * 0.5);
	return smoothstep(0.0, 0.12, f) * (1.0 - 0.45 * f);
}

void fragment() {
	float h = mix(scale_height(UV), plate_height(UV.y), smoothstep(0.35, 0.65, belly));
	// Fade the detail out before it gets smaller than a pixel, or it shimmers.
	float fade = 1.0 - smoothstep(0.25, 0.8, max(fwidth(UV.x), fwidth(UV.y)));
	// Bump mapping from screen-space slopes, so the mesh needs no tangents.
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 slope = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * NORMAL - slope * depth * 0.045 * fade);
	vec3 base = to_linear(COLOR.rgb);
	ALBEDO = base * mix(1.0, 0.5 + 0.85 * h, fade * 0.85);
	ROUGHNESS = mix(0.62, 0.62 - shine * h, fade);
	SPECULAR = 0.35;
	RIM = 0.25;
	RIM_TINT = 0.6;
}
