extends Object
## The sun, sky and fog, shared by the match and the viewing stages.


static func add_to(parent: Node3D) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-32, -50, 0)
	sun.light_color = Color("ffdcae")
	sun.light_energy = 0.95
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 140.0
	parent.add_child(sun)
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("3567b0")
	sky_mat.sky_horizon_color = Color("f2c49b")
	sky_mat.ground_horizon_color = Color("f2c49b")
	sky_mat.ground_bottom_color = Color("7d6aa6")
	sky_mat.sky_curve = 0.18
	sky_mat.ground_curve = 0.12
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.85
	env.glow_enabled = true
	env.fog_enabled = true
	env.fog_light_color = Color("eabf9f")
	env.fog_density = 0.0009
	env.fog_sky_affect = 0.0
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)
