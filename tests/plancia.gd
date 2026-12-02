extends SceneTree
## Fotografia ravvicinata di un villaggio 3D a metà partita, da due angoli di camera.
func _init() -> void:
	root.size = Vector2i(1600, 1000)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 10: await process_frame
	main._avvia({"giocatori": [{"nome": "Rossi", "tipo": "umano", "col": 0}, {"nome": "Blu", "tipo": "umano", "col": 1}], "seme": 7, "primo": 0}, "locale")
	for i in 30: await process_frame
	var m: Motore = main.m
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	main.partita_id += 1
	for k in 900:
		if m.S["attesa"] == null or m.S["attesa"]["tipo"] == "fine" or int(m.S["round"]) >= 8:
			break
		m.fai(IA.scegli(m, rng))
	m.ev.clear()
	main.tavolo.aggiorna(m.S, false)
	main._ridisegna()
	var t = main.tavolo
	t.bersaglio = t.nel_lotto(0, 500, 500, 0)
	t.dist = 9.0
	t.incl = 0.95
	t._metti_camera()
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/plancia_a.png")
	t.imb += 0.9
	t.incl = 0.6
	t._metti_camera()
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/plancia_b.png")
	quit()
