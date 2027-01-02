extends Node3D
## Sun, sky, haze and the sea of clouds far below.

const SUN := Vector3(-0.574, 0.30, 0.769)  # where the sun is in the sky picture
const CLOUDS := -105.0


func _ready() -> void:
	var env := Environment.new()
	var mat := PanoramaSkyMaterial.new()
	mat.panorama = load("res://art/sky/evening_road_01_puresky.hdr")
	var sky := Sky.new()
	sky.sky_material = mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.85
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.08
	env.tonemap_white = 6.0
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 1.8
	env.ssil_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.3
	env.glow_bloom = 0.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.5, 0.6, 0.72)
	env.fog_density = 0.0007
	env.fog_sun_scatter = 0.1
	env.fog_aerial_perspective = 0.75
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.24
	env.adjustment_saturation = 1.18
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.84, 0.66)
	sun.light_energy = 3.2
	sun.light_angular_distance = 0.6
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 130.0
	sun.directional_shadow_split_1 = 0.07
	sun.directional_shadow_split_2 = 0.2
	add_child(sun)
	sun.look_at_from_position(SUN * 10.0, Vector3.ZERO)
	_add_clouds()


func _add_clouds() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.008
	noise.fractal_octaves = 6
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.seamless = true
	tex.width = 512
	tex.height = 512
	var plane := PlaneMesh.new()
	plane.size = Vector2(5000, 5000)
	plane.subdivide_width = 160
	plane.subdivide_depth = 160
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/clouds.gdshader")
	mat.set_shader_parameter("lumps", tex)
	mat.set_shader_parameter("sun_dir", SUN)
	plane.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.position.y = CLOUDS
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
