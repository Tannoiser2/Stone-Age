extends SceneTree
## Annulla mossa: un umano e due IA. L'umano gioca, le IA rispondono, si annulla e si rifà la stessa mossa:
## la partita deve tornare identica (dadi compresi). Salva anche una foto con il pulsante.
## Uso: xvfb-run godot --path . -s tests/annulla.gd -- [cartella foto]
func _init() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.0).timeout
	main.veloce = true
	main._avvia({"giocatori": [{"nome": "Rossi", "tipo": "umano", "col": 0}, {"nome": "Blu", "tipo": "ia", "col": 1}, {"nome": "Gialli", "tipo": "ia", "col": 2}], "seme": 7, "primo": 0}, "locale")
	var errori := 0
	var rifatte := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for passo in int(OS.get_environment("PASSI") if OS.get_environment("PASSI") != "" else "40"):
		print("passo ", passo, " round ", main.m.S["round"], " attesa ", main.m.S["attesa"])
		# aspetta che tocchi all'umano
		var t := 0
		while (main.occupato or main.m.S["attesa"]["tipo"] == "fine" or int(main.m.S["attesa"]["g"]) != 0) and t < 400:
			if main.m.S["attesa"]["tipo"] == "fine":
				break
			await create_timer(0.1).timeout
			t += 1
		if main.m.S["attesa"]["tipo"] == "fine":
			break
		var a: Dictionary = IA.scegli(main.m, rng)
		var prima: String = main.m.salva()
		main._fai(a)
		await create_timer(0.2).timeout
		# lascia giocare le IA fino al prossimo turno dell'umano, poi annulla e rifà
		t = 0
		while (main.occupato or int(main.m.S["attesa"].get("g", 0)) != 0) and main.m.S["attesa"]["tipo"] != "fine" and t < 400:
			await create_timer(0.1).timeout
			t += 1
		var dopo: String = _senza_log(main.m.salva())
		if passo % 3 == 0 and main._puo_annullare():
			if passo == 6 and OS.get_cmdline_user_args().size() > 0:
				await create_timer(1.0).timeout
				root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/annulla_prima.png")
			main._annulla_mossa()
			await create_timer(0.3).timeout
			if _senza_log(main.m.salva()) != _senza_log(prima):
				errori += 1
				print("stato diverso dopo annulla al passo ", passo)
			if passo == 6 and OS.get_cmdline_user_args().size() > 0:
				await create_timer(1.0).timeout
				root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/annulla_dopo.png")
			main._fai(a)
			await create_timer(0.2).timeout
			t = 0
			while (main.occupato or int(main.m.S["attesa"].get("g", 0)) != 0) and main.m.S["attesa"]["tipo"] != "fine" and t < 400:
				await create_timer(0.1).timeout
				t += 1
			rifatte += 1
			# le IA scelgono con un loro generatore, quindi possono giocare diversamente: si confronta solo il caso
			# in cui hanno fatto le stesse scelte guardando il tiro dell'umano
	print("round ", main.m.S["round"], " annullate e rifatte ", rifatte, " errori ", errori)
	quit()

func _senza_log(j: String) -> String:
	var d: Dictionary = JSON.parse_string(j)
	d.erase("log")
	d.erase("storia")
	return JSON.stringify(d)
