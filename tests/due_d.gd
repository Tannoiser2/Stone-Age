extends SceneTree
func _init() -> void:
	root.size = Vector2i(1180, 820)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 10: await process_frame
	main._avvia({"giocatori": [{"nome": "Rossi", "tipo": "umano", "col": 0}, {"nome": "Blu", "tipo": "umano", "col": 1}, {"nome": "Gialli", "tipo": "umano", "col": 2}, {"nome": "Verdi", "tipo": "umano", "col": 3}], "seme": 7, "primo": 0}, "locale")
	for i in 40: await process_frame
	main.tavolo.margini = main._margini(true)
	main.tavolo.imposta_2d(true)
	main._ridisegna()
	for i in 10: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/due_d.png")
	quit()
