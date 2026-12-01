extends SceneTree
## Fotografie dell'interfaccia a varie risoluzioni: menu, partita 3D e 2D, scelte, punteggi.
## Uso: xvfb-run godot --path . -s tests/foto.gd -- LARGxALT cartella

var main
var cart := "/tmp/foto"
var pref := ""

func _init() -> void:
	var arg := OS.get_cmdline_user_args()
	var dim := Vector2i(1920, 1080)
	if arg.size() > 0:
		var p := arg[0].split("x")
		dim = Vector2i(int(p[0]), int(p[1]))
	if arg.size() > 1:
		cart = arg[1]
	pref = "%dx%d" % [dim.x, dim.y]
	DirAccess.make_dir_recursive_absolute(cart)
	root.size = dim
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_giro()

func scatta(nome: String, attesa := 8) -> void:
	for i in attesa:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [cart, pref, nome])

func _gioca(m: Motore, rng: RandomNumberGenerator, fino: Callable, mx := 3000) -> void:
	for k in mx:
		if m.S["attesa"] == null or m.S["attesa"]["tipo"] == "fine" or fino.call():
			break
		m.fai(IA.scegli(m, rng))
	m.ev.clear()

func _giro() -> void:
	await scatta("1_menu", 20)
	if OS.get_cmdline_user_args().size() <= 2:
		main._menu_locale()
		await scatta("2_locale")
		main._menu_solitario()
		await scatta("2_solitario")
		main._regole(1)
		await scatta("3_regole")
	main.veloce = true
	main._avvia({"giocatori": [{"nome": "Rossi", "tipo": "umano", "col": 0}, {"nome": "Blu", "tipo": "umano", "col": 1}, {"nome": "Gialli", "tipo": "umano", "col": 2}, {"nome": "Verdi", "tipo": "umano", "col": 3}], "seme": 77, "primo": 0}, "locale")
	await scatta("4_partita", 90)
	if OS.get_cmdline_user_args().size() <= 3:
		main._luogo("foresta")
		await scatta("5_quanti")
	if OS.get_cmdline_user_args().size() > 2:
		quit()
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var m: Motore = main.m
	main.partita_id += 1
	main.occupato = false
	_gioca(m, rng, func(): return int(m.S["round"]) >= 3 and m.S["fase"] == "piazza" and int(m.S["G"][0]["liberi"]) <= 1)
	main.tavolo.aggiorna(m.S, false)
	main._ridisegna()
	await scatta("6_avanti", 30)
	main.tavolo.dist = 11.0
	main.tavolo.bersaglio = Vector3(-2.5, 0, -3.0)
	main.tavolo.incl = 0.5
	main.tavolo._metti_camera()
	await scatta("7_vicino", 10)
	main.tavolo.margini = main._margini(true)
	main.tavolo.imposta_2d(true)
	main._ridisegna()
	await scatta("9_due_d", 10)
	main.tavolo.margini = main._margini(false)
	main.tavolo.imposta_2d(false)
	main._ridisegna()
	main.tavolo.velocita = 1.0
	main.tavolo.manda(0, "edif1", 1)
	main.tavolo.tira_dadi("foresta", [3, 5, 6, 2])
	await scatta("9b_dadi", 50)
	main.tavolo.mostra_raccolto(0, "l", 5)
	main.tavolo.dist = 17.0
	main.tavolo.bersaglio = Vector3(-3.0, 0, 0.5)
	main.tavolo._metti_camera()
	await scatta("9c_raccolto", 4)
	main.tavolo.bersaglio = Vector3(7.5, 0, -2.8)
	main.tavolo.dist = 12.0
	main.tavolo._metti_camera()
	await scatta("9d_sentiero", 4)
	main.tavolo.vista_iniziale()
	main.tavolo.pulisci_dadi()
	_gioca(m, rng, func(): return m.S["attesa"]["tipo"] in ["carta", "edif"])
	main.tavolo.aggiorna(m.S, false)
	main._ridisegna()
	await scatta("10_paga", 10)
	_gioca(m, rng, func(): return m.S["attesa"]["tipo"] == "dado", 4000)
	if m.S["attesa"]["tipo"] == "dado":
		main._ridisegna()
		await scatta("10b_dadi_carta", 10)
	_gioca(m, rng, func(): return m.S["attesa"]["tipo"] == "attrezzi")
	main._ridisegna()
	await scatta("11_attrezzi", 10)
	main._villaggio(0)
	await scatta("12_villaggio_carte", 6)
	_gioca(m, rng, func(): return false, 20000)
	main.tavolo.aggiorna(m.S, false)
	main._ridisegna()
	UI.svuota(main.strato_dialogo)
	main.tavolo.bersaglio = main.tavolo.lotti[3] + Vector3(-0.5, 0, 0.5)
	main.tavolo.dist = 15.0
	main.tavolo.incl = 0.75
	main.tavolo._metti_camera()
	await scatta("12b_villaggi", 10)
	main.tavolo.vista_iniziale()
	main._villaggio(int(m.S["attesa"]["classifica"][0]["g"]))
	await scatta("12c_carte_fine", 6)
	main._fine()
	await scatta("13_fine", 60)
	quit()
