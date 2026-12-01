extends SceneTree
## La schermata di fine partita, a metà animazione e alla fine.
var main
func _init() -> void:
	root.size = Vector2i(1920, 1080)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_giro()

func scatta(nome: String, attesa: int) -> void:
	for i in attesa:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/fine_%s.png" % nome)

func _giro() -> void:
	await process_frame
	main.veloce = true
	main._avvia({"giocatori": [{"nome": "Rossi", "tipo": "umano", "col": 0}, {"nome": "Blu", "tipo": "umano", "col": 1}, {"nome": "Gialli", "tipo": "umano", "col": 2}, {"nome": "Verdi", "tipo": "umano", "col": 3}], "seme": 77, "primo": 0}, "locale")
	for i in 5:
		await process_frame
	main.partita_id += 1
	main.occupato = false
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var m: Motore = main.m
	for k in 20000:
		if m.S["attesa"]["tipo"] == "fine":
			break
		m.fai(IA.scegli(m, rng))
	m.ev.clear()
	main.tavolo.aggiorna(m.S, false)
	main._ridisegna()
	main._fine()
	await scatta("a", 25)
	await scatta("b", 150)
	quit()
