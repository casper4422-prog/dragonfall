shader_type canvas_item;
// The view through the rifle scope: round glass, dark edge, thin crosshair with range marks.

uniform float aspect = 1.78;

float line(float d, float w) { return 1.0 - smoothstep(w * 0.5, w * 0.5 + fwidth(d) * 1.2, abs(d)); }

void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0) * 2.0;
	float r = length(p);
	float outside = smoothstep(0.86, 0.885, r);
	float edge = smoothstep(0.55, 0.88, r) * 0.75;
	float thin = max(line(p.x, 0.0022), line(p.y, 0.0022));
	float thick = max(line(p.x, 0.014) * step(0.42, abs(p.y)), line(p.y, 0.014) * step(0.42, abs(p.x)));
	float marks = 0.0;
	for (int i = 1; i <= 4; i++) {
		marks = max(marks, line(p.y - float(i) * 0.085, 0.003) * step(abs(p.x), 0.03 - float(i) * 0.004));
	}
	float ink = max(max(thin, thick), marks) * (1.0 - outside);
	COLOR = vec4(vec3(0.0), max(max(outside, edge), ink * 0.92));
}
