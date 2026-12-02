extends SceneTree
## Statistiche di partite a 4 fra IA: fame, capanne, attrezzi, campo, lavoratori, round.
func _init() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var n := int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() > 0 else 40
	var tot := {"fame": 0.0, "capanne": 0.0, "attrezzi": 0.0, "campo": 0.0, "lav": 0.0, "round": 0.0, "carte": 0.0, "punti": 0.0, "posti_capanna_vuoti": 0.0}
	for p in n:
		var m := Motore.new()
		m.nuova({"giocatori": [{"nome": "A"}, {"nome": "B"}, {"nome": "C"}, {"nome": "D"}], "seme": 8000 + p})
		for g in m.S["G"]:
			g["tipo"] = "ia"
		var k := 0
		var ultimo_round := 0
		while m.S["attesa"]["tipo"] != "fine" and k < 8000:
			if m.S["fase"] == "azioni" and int(m.S["round"]) != ultimo_round:
				ultimo_round = int(m.S["round"])
				for s in 4:
					if not m.S["pile"][s].is_empty() and m.S["occ"]["edif%d" % s].is_empty():
						tot["posti_capanna_vuoti"] += 1
			m.fai(IA.scegli(m, rng))
			for e in m.ev:
				if e["e"] == "cibo" and str(e["come"]) == "fame":
					tot["fame"] += 1
			m.ev.clear()
			k += 1
		tot["round"] += int(m.S["round"])
		for i in 4:
			var g: Dictionary = m.S["G"][i]
			tot["capanne"] += g["edifici"].size()
			tot["attrezzi"] += m.somma_attrezzi(g)
			tot["campo"] += int(g["campo"])
			tot["lav"] += int(g["lav"])
			tot["carte"] += g["carte"].size()
			tot["punti"] += int(m.punteggio(i)["totale"])
	for k in tot:
		print(k, ": ", "%.2f" % (tot[k] / (n * (1.0 if k in ["round", "posti_capanna_vuoti"] else 4.0))))
	quit()
