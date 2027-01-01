shader_type spatial;
// Muzzle flash: a hot core with uneven spikes. Always faces the camera.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;

uniform float seed = 0.0;

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}

float h(float n) { return fract(sin(n * 127.1 + seed) * 43758.5); }

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x) / TAU + 0.5;
	float k = a * 9.0;
	float i = floor(k);
	float f = fract(k);
	float reach = mix(h(i), h(mod(i + 1.0, 9.0)), smoothstep(0.0, 1.0, f));
	float spike = pow(abs(f * 2.0 - 1.0), 3.0);
	float edge = 0.28 + reach * 0.6 * spike + reach * 0.12;
	float body = smoothstep(edge, edge * 0.15, r);
	float core = smoothstep(0.3, 0.0, r);
	ALBEDO = (vec3(1.0, 0.42, 0.1) * body * 1.6 + vec3(1.0, 0.86, 0.6) * core * 3.0) * smoothstep(1.0, 0.7, r);
}
