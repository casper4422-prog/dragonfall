shader_type spatial;
// Three scanned surfaces blended by slope, edge distance and their own height maps.
uniform sampler2D g_d : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D g_n : hint_normal, filter_linear_mipmap_anisotropic; uniform sampler2D g_a : filter_linear_mipmap_anisotropic; uniform sampler2D g_h : filter_linear_mipmap;
uniform sampler2D s_d : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D s_n : hint_normal, filter_linear_mipmap_anisotropic; uniform sampler2D s_a : filter_linear_mipmap_anisotropic; uniform sampler2D s_h : filter_linear_mipmap;
uniform sampler2D r_d : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D r_n : hint_normal, filter_linear_mipmap_anisotropic; uniform sampler2D r_a : filter_linear_mipmap_anisotropic; uniform sampler2D r_h : filter_linear_mipmap;
uniform float rock_size = 5.0;
varying vec3 wp; varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); }
vec3 unpack(vec3 n) { n.xy = n.xy * 2.0 - 1.0; n.z = sqrt(max(0.0, 1.0 - dot(n.xy, n.xy))); return n; }
void fragment() {
	vec3 n = normalize(wn);
	vec3 b = pow(abs(n), vec3(5.0)); b /= b.x + b.y + b.z;
	vec2 gu = wp.xz / 7.0; vec2 su = wp.xz / 2.6;
	vec2 rx = wp.zy / rock_size; vec2 ry = wp.xz / rock_size; vec2 rz = wp.xy / rock_size;
	vec3 rc = texture(r_d, rx).rgb * b.x + texture(r_d, ry).rgb * b.y + texture(r_d, rz).rgb * b.z;
	vec3 big = texture(r_d, rz * 0.21 + rx * 0.17).rgb;
	rc *= mix(vec3(0.75), big * 3.2, 0.55);
	rc = mix(rc, vec3(dot(rc, vec3(0.33))), 0.45);
	vec3 ra = texture(r_a, rx).rgb * b.x + texture(r_a, ry).rgb * b.y + texture(r_a, rz).rgb * b.z;
	float rh = texture(r_h, rx).r * b.x + texture(r_h, ry).r * b.y + texture(r_h, rz).r * b.z;
	vec3 tx = unpack(texture(r_n, rx).rgb); vec3 ty = unpack(texture(r_n, ry).rgb); vec3 tz = unpack(texture(r_n, rz).rgb);
	vec3 rn = normalize(vec3(0.0, tx.y, tx.x) * b.x + vec3(ty.x, 0.0, -ty.y) * b.y + vec3(tz.x, tz.y, 0.0) * b.z + n * 0.75);
	float noise = texture(g_h, wp.xz / 23.0).r + 0.5 * texture(s_h, wp.xz / 9.0).r;
	float wr = smoothstep(0.86, 0.66, n.y + (rh - 0.5) * 0.25);
	float ws = (1.0 - wr) * smoothstep(0.55, 0.75, COLOR.r + (texture(s_h, su).r - 0.5) * 0.35 + (noise - 0.75) * 0.9);
	float wg = max(1.0 - wr - ws, 0.0);
	vec3 gc = texture(g_d, gu).rgb * mix(0.75, 1.15, texture(g_d, gu * 0.23).g * 2.5);
	vec3 gn = unpack(texture(g_n, gu).rgb); vec3 sn = unpack(texture(s_n, su).rgb);
	vec3 flat_n = normalize(n + vec3(gn.x, 0.0, -gn.y) * wg + vec3(sn.x, 0.0, -sn.y) * ws * 1.2);
	vec3 ar = texture(g_a, gu).rgb * wg + texture(s_a, su).rgb * ws + ra * wr;
	ALBEDO = gc * wg + texture(s_d, su).rgb * ws + rc * wr;
	// moss on ledges
	ALBEDO = mix(ALBEDO, gc * 0.8, wr * smoothstep(0.35, 0.62, rn.y) * smoothstep(0.45, 0.8, noise));
	NORMAL = normalize((VIEW_MATRIX * vec4(mix(flat_n, rn, wr), 0.0)).xyz);
	AO = ar.r; AO_LIGHT_AFFECT = 0.4; ROUGHNESS = clamp(ar.g, 0.45, 1.0); SPECULAR = 0.4;
}
