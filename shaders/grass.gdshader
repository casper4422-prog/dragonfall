shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Grass blades that sway in gusts. UV.y runs from 0 at the root to 1 at the tip.

uniform float wind = 0.16;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float gust = sin(TIME * 1.3 + w.x * 0.16 + w.z * 0.11) * 0.6 + sin(TIME * 2.9 + w.x * 0.7 + w.z * 0.5) * 0.4;
	VERTEX.xz += vec2(0.8, 0.5) * (gust + 0.5) * wind * UV.y * UV.y;
	// Lit like the ground it stands on, so a field reads as one soft surface.
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 c = COLOR.rgb;
	c = mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
	ALBEDO = c * mix(0.95, 2.0, UV.y);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
