extends SceneTree
## Schermate con l'espansione: 5 tribù a metà partita in 3D e 2D, scelte nuove (denti, quinta carta, scambio, dadi).
## Uso: xvfb-run godot --path . -s tests/esp_foto.gd -- LARGxALT cartella
var main
var cart := "/tmp/esp_foto"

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
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [cart, nome])

func _avanza(fino_round: int) -> void:
	var m: Motore = main.m
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for k in 6000:
		var a = m.S["attesa"]
		if a == null or a["tipo"] == "fine" or (int(m.S["round"]) >= fino_round and a["tipo"] == "piazza" and int(a["g"]) == 0):
			break
		m.fai(IA.scegli(m, rng))
	m.ev.clear()

func _giro() -> void:
	for i in 10:
		await process_frame
	main.veloce = true
	var gg := []
	for i in 5:
		gg.append({"nome": Dati.NOMI_COLORI[i], "tipo": "umano" if i == 0 else "ia", "col": i})
	main._avvia({"giocatori": gg, "seme": 21, "primo": 0, "esp": true, "sb": true}, "locale")
	main.partita_id += 1
	main.occupato = false
	for i in 20:
		await process_frame
	_avanza(6)
	var m: Motore = main.m
	m.S["G"][0]["d"] = 7
	m.S["G"][0]["scambio"] = 5
	m.S["G"][1]["scambio"] = 9
	m.S["G"][2]["scambio"] = 2
	main.tavolo.aggiorna(m.S, false)
	main._ridisegna()
	await scatta("vista3d")
	main.tavolo.margini = main._margini(true)
	main.tavolo.imposta_2d(true)
	main._ridisegna()
	await scatta("vista2d")
	if OS.get_environment("RAPIDO") != "":
		quit()
		return
	main.tavolo.margini = main._margini(false)
	main.tavolo.imposta_2d(false)
	# scelta dei denti alla caccia
	m.S["attesa"] = {"tipo": "monili", "g": 0, "n": 5}
	main._ridisegna()
	await scatta("denti")
	# quinta carta
	m.S["attesa"] = {"tipo": "carta", "g": 0, "l": "carta4", "slot": 4, "id": int(m.S["fila"][4]) if int(m.S["fila"][4]) >= 0 else 40, "costo": 3}
	main._ridisegna()
	await scatta("quinta")
	# capanna da pagare con lo scambio
	m.S["G"][0]["l"] = 1
	m.S["G"][0]["a"] = 2
	m.S["G"][0]["p"] = 0
	m.S["G"][0]["o"] = 1
	m.S["G"][0]["scambiato"] = false
	m.S["attesa"] = {"tipo": "edif", "g": 0, "l": "edif0", "slot": 0, "id": 23}
	main._ridisegna()
	await scatta("paga")
	main.scelta_scambio = true
	main._ridisegna()
	await scatta("scambio1")
	main.scambio_dai = "d"
	main._ridisegna()
	await scatta("scambio2")
	main.scelta_scambio = false
	main.scambio_dai = ""
	# dadi dell'espansione
	m.S["coda"] = {"dadi": [1, 3, 4, 6, 6], "ordine": [0], "tab": "esp"}
	m.S["attesa"] = {"tipo": "dado", "g": 0, "dadi": [1, 3, 4, 6, 6]}
	main._ridisegna()
	await scatta("dadi")
	m.S["coda"] = null
	# scheda delle carte
	main._villaggio(1)
	await scatta("carte")
	quit()
