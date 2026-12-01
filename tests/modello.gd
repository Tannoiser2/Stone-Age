extends SceneTree
## Un modello visto da davanti, di lato, dall'alto e di tre quarti. Uso: ... -s tests/modello.gd -- nome
func _init() -> void:
	root.size = Vector2i(1600, 900)
	_giro()

func _giro() -> void:
	var nome := OS.get_cmdline_user_args()[0]
	var w := Node3D.new()
	root.add_child(w)
	var l := DirectionalLight3D.new()
	l.rotation_degrees = Vector3(-50, 30, 0)
	w.add_child(l)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color(0.45, 0.45, 0.5)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color.WHITE
	e.environment.ambient_light_energy = 0.7
	w.add_child(e)
	var sc: PackedScene = load("res://assets/modelli/%s.glb" % nome)
	var viste := [Vector3(0, 0, 0), Vector3(0, 90, 0), Vector3(90, 0, 0), Vector3(30, 35, 0)]
	for k in 4:
		var m: Node3D = sc.instantiate()
		var p := Node3D.new()
		p.add_child(m)
		p.rotation_degrees = viste[k]
		p.position = Vector3(-4.5 + k * 3.0, 0, 0)
		w.add_child(p)
	var piano := MeshInstance3D.new()
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 7.0
	cam.position = Vector3(0, 0, 10)
	w.add_child(cam)
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/modello_%s.png" % nome)
	quit()
