extends SceneTree
## Primo piano della donna e dell'uomo: posa di riposo e animazioni, per controllare il rig.
func _init() -> void:
	root.size = Vector2i(1600, 900)
	_giro()

func _giro() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/donna")
	var w := Node3D.new()
	root.add_child(w)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.position = Vector3(0, 1.0, 9.5)
	cam.fov = 30
	var l := DirectionalLight3D.new()
	l.rotation_degrees = Vector3(-40, 20, 0)
	w.add_child(l)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color(0.5, 0.5, 0.5)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color.WHITE
	e.environment.ambient_light_energy = 0.6
	w.add_child(e)
	var nomi := ["", "fermo", "cammina", "taglia", "martella", "lancia", "raccogli", "esulta"]
	var ap_list: Array = []
	for r in 2:
		var sc: PackedScene = load("res://assets/modelli/%s.glb" % ["donna", "cavernicolo"][r])
		for k in nomi.size():
			var m: Node3D = sc.instantiate()
			m.position = Vector3(-4.2 + k * 1.2, 1.2 - r * 2.2, 0)
			w.add_child(m)
			var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
			if nomi[k] != "":
				ap.play(nomi[k])
				ap.seek(ap.get_animation(nomi[k]).length * 0.4, true)
				ap.pause()
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/donna/pose.png")
	quit()
