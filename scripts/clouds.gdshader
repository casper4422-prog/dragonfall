shader_type spatial;
// A sea of clouds far below. Lumpy near you, melting into the haze at the horizon.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D lumps : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 sun_dir;
uniform vec3 lit : source_color = vec3(1.0, 0.93, 0.86);
uniform vec3 dark : source_color = vec3(0.50, 0.58, 0.72);
uniform vec3 haze : source_color = vec3(0.70, 0.78, 0.88);
varying vec3 wp;

float height(vec2 p) {
	vec2 w = vec2(TIME * 0.0006, TIME * 0.0003);
	float a = textureLod(lumps, p / 620.0 + w, 0.0).r;
	float b = textureLod(lumps, p / 190.0 - w * 2.0, 0.0).r;
	return a * 0.68 + b * 0.32;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += (height(wp.xz) - 0.5) * 60.0;
}

void fragment() {
	float e = 5.0;
	float h = height(wp.xz);
	vec2 slope = vec2(height(wp.xz + vec2(e, 0.0)) - h, height(wp.xz + vec2(0.0, e)) - h) * 60.0 / e;
	vec3 n = normalize(vec3(-slope.x, 1.0, -slope.y));
	float light = clamp(dot(n, normalize(sun_dir)) * 0.9 + 0.35, 0.0, 1.0);
	vec3 c = mix(dark, lit, light * smoothstep(0.25, 0.7, h));
	float far = smoothstep(250.0, 1700.0, length(wp.xz - CAMERA_POSITION_WORLD.xz));
	ALBEDO = mix(c, haze, far);
	ALPHA = 1.0 - smoothstep(1500.0, 2400.0, length(wp.xz - CAMERA_POSITION_WORLD.xz));
}
