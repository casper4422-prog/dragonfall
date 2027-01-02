shader_type spatial;
// Leaves, grass and ferns: cut-out cards that glow when the sun is behind them and sway in the wind.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 glow : source_color = vec3(0.35, 0.42, 0.12);
uniform float sway = 0.05;       // meters at the top
uniform float sway_height = 1.0; // height where sway is full
uniform float cut = 0.35;
uniform float flat_up = 0.0;     // 1 = lit like the ground it grows from, so grass blends in
varying float shade;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 o = MODEL_MATRIX[3].xyz;
	float up = clamp(VERTEX.y / sway_height, 0.0, 1.0);
	float gust = 0.55 + 0.45 * sin(TIME * 0.6 + (w.x + w.z) * 0.06);
	vec2 push = vec2(sin(TIME * 1.7 + o.x * 0.7 + w.y), cos(TIME * 1.3 + o.z * 0.7 + w.y)) * 0.6
		+ vec2(sin(TIME * 5.1 + w.x * 3.0), sin(TIME * 4.3 + w.z * 3.0)) * 0.25;
	vec3 move = vec3(push.x, 0.0, push.y) * sway * gust * up * up;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(move, 0.0)).xyz;
	NORMAL = normalize(mix(NORMAL, inverse(mat3(MODEL_MATRIX)) * vec3(0.0, 1.0, 0.0), flat_up));
	// Every plant a slightly different green.
	shade = 0.82 + 0.36 * fract(sin(dot(floor(o.xz * 3.0), vec2(12.9898, 78.233))) * 43758.5);
}

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	ALBEDO = c.rgb * tint * shade;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = cut;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;  // the engine flips the back of each leaf, which would light it from below
	}
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 0.7 * (1.0 - flat_up);
	ROUGHNESS = 0.75;
	SPECULAR = 0.25;
	BACKLIGHT = glow * shade;
}
