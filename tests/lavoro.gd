extends SceneTree
## Primo piano delle miniature mentre lavorano, per controllare pose e attrezzi.
var main
func _init() -> void:
	root.size = Vector2i(1600, 900)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_giro()

func scatta(nome: String, attesa := 4) -> void:
	for i in attesa:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/lavoro/%s.png" % nome)

func _giro() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/lavoro")
	await process_frame
	main._avvia({"giocatori": [{"nome": "Rossi", "tipo": "umano", "col": 0}, {"nome": "Blu", "tipo": "umano", "col": 1}], "seme": 3, "primo": 0}, "locale")
	for i in 5:
		await process_frame
	main.partita_id += 1
	var t: Tavolo = main.tavolo
	await scatta("a_tutto", 20)
	t.manda(0, "capanna", 2)
	t.manda(0, "campo", 1)
	t.manda(1, "attrezzi", 1)
	t.manda(1, "fiume", 2)
	t.manda(1, "cava", 2)
	for lista in t.minis:
		for mn in lista:
			mn.t = 1.0
			mn.position = mn.arrivo
	t.dist = 11.0
	t.incl = 0.9
	t.bersaglio = t.mondo(960, 930) + Vector3(0, 0.3, 0)
	t._metti_camera()
	await scatta("b_villaggio", 12)
	t.dist = 5.0
	t.incl = 0.4
	t.bersaglio = t.mondo(945, 1120) + Vector3(0, 0.4, 0)
	t._metti_camera()
	t.lavora(0, "capanna")
	await scatta("c_coppia", 10)
	t.dist = 14.0
	t.incl = 0.5
	t.bersaglio = t.mondo(1900, 600) + Vector3(0, 0.6, 0)
	t._metti_camera()
	await scatta("d_montagne", 10)
	quit()
