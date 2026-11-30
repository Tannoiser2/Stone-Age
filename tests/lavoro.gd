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
	t.manda(0, "foresta", 3)
	t.manda(1, "caccia", 2)
	for lista in t.minis:
		for mn in lista:
			mn.t = 1.0
			mn.position = mn.arrivo
	t.dist = 3.6
	t.incl = 0.3
	t.bersaglio = t.mondo(375, 445) + Vector3(0, 0.45, 0)
	t._metti_camera()
	for nome in ["taglia", "martella", "lancia", "raccogli", "esulta", "cammina"]:
		for mn in t.minis[1]:
			if mn.dove == "caccia":
				mn.lavora(nome, "caccia") if nome != "cammina" else mn.anima("cammina")
				mn.guarda = 0.6
		for k in 3:
			await scatta("%s_%d" % [nome, k], 12)
	quit()
