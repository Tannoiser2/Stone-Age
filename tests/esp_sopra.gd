extends SceneTree
## Il villaggio della mappa sovrapposta visto dall'alto: senza modelli (il disegno) e con i modelli.
func _init() -> void:
	root.size = Vector2i(1400, 1000)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 10: await process_frame
	main._avvia({"giocatori": [{"nome": "Rossi", "tipo": "umano", "col": 0}, {"nome": "Blu", "tipo": "umano", "col": 1}], "seme": 5, "primo": 0, "esp": true}, "locale")
	main.partita_id += 1
	for i in 20: await process_frame
	var t = main.tavolo
	t.margini = Vector4.ZERO
	main.strato_gioco.visible = false
	t.partita.visible = false
	t.bersaglio = t.mondo(520, 900)
	t.dist = 6.5
	t.incl = 1.5707
	t._metti_camera()
	t.decori.visible = false
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/sopra_senza.png")
	t.decori.visible = true
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/sopra_con.png")
	quit()
