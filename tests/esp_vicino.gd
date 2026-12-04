extends SceneTree
## Primi piani con l'espansione: i denti nel villaggio e la quinta carta sulla mappa sovrapposta.
func _init() -> void:
	root.size = Vector2i(1600, 1000)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 10: await process_frame
	var gg := []
	for i in 3:
		gg.append({"nome": Dati.NOMI_COLORI[i], "tipo": "umano", "col": i})
	main._avvia({"giocatori": gg, "seme": 5, "primo": 0, "esp": true}, "locale")
	main.partita_id += 1
	for i in 20: await process_frame
	var m: Motore = main.m
	m.S["G"][0]["d"] = 5
	main.tavolo.aggiorna(m.S, false)
	var t = main.tavolo
	t.bersaglio = t.nel_lotto(0, 700, 400, 0)
	t.dist = 7.0
	t.incl = 0.75
	t._metti_camera()
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/vicino_denti.png")
	var c: Array = Dati.POSTO_CARTA[4]
	t.bersaglio = t.mondo(c[0], c[1])
	t.dist = 9.0
	t.incl = 0.7
	t._metti_camera()
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/vicino_carta.png")
	quit()
