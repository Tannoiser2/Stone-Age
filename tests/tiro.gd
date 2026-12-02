extends SceneTree
## Fotografie del riquadro del tiro: dadi in corsa, fermi, con il raccolto.
## Uso: xvfb-run godot --path . -s tests/tiro.gd -- LARGxALT cartella

var main
var cart := "/tmp/tiro"

func _init() -> void:
	var arg := OS.get_cmdline_user_args()
	var dim := Vector2i(1920, 1080)
	if arg.size() > 0:
		var p := arg[0].split("x")
		dim = Vector2i(int(p[0]), int(p[1]))
	if arg.size() > 1:
		cart = arg[1]
	DirAccess.make_dir_recursive_absolute(cart)
	root.size = dim
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_giro()

func scatta(nome: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [cart, nome])

func _giro() -> void:
	for i in 10:
		await process_frame
	main.veloce = true
	main._avvia({"giocatori": [{"nome": "Rossi", "tipo": "umano", "col": 0}, {"nome": "Blu", "tipo": "umano", "col": 1}], "seme": 77, "primo": 0}, "locale")
	for i in 60:
		await process_frame
	main.veloce = false
	main.mostra_tiro("Rossi tira per Legno", [3, 5, 6, 2, 1], Color(1, 0.7, 0.6), 17)
	main.racc_dadi.set_process(false)
	for k in [0.2, 0.45, 0.7]:
		main.racc_dadi.t = k
		main.racc_dadi.queue_redraw()
		await process_frame
		await scatta("corsa_%d" % int(k * 100))
	main.racc_dadi.set_process(true)
	await create_timer(1.6).timeout
	await scatta("fermi")
	main.racconta_raccolto("l", 6, 19, 2)
	await process_frame
	await process_frame
	await scatta("raccolto")
	main.mostra_tiro("Blu tira per Cibo", [6, 6, 5, 4, 6, 3, 2, 5, 1], Color(0.6, 0.8, 1), 38)
	await create_timer(2.2).timeout
	main.racconta_raccolto("cibo", 19, 38, 0)
	await process_frame
	await process_frame
	await scatta("cibo")
	var m: Motore = main.m
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	main.partita_id += 1
	main.occupato = false
	for k in 3000:
		if m.S["attesa"] == null or m.S["attesa"]["tipo"] in ["carta", "edif", "fine"]:
			break
		m.fai(IA.scegli(m, rng))
	m.ev.clear()
	main.tavolo.aggiorna(m.S, false)
	main.avviso("Blu: 1 a Carta da 2")
	main._ridisegna()
	for i in 10:
		await process_frame
	await scatta("paga")
	main.m.S["attesa"] = {"tipo": "piazza", "g": 0}
	main.luogo_scelto = "foresta"
	main._ridisegna()
	for i in 6:
		await process_frame
	await scatta("quanti")
	quit()
