extends SceneTree
## Statistiche di partite a 4 fra IA: fame, capanne, attrezzi, campo, lavoratori, round.
func _init() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var n := int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() > 0 else 40
	var tot := {"bloccati": 0.0, "denti": 0.0, "scambio": 0.0, "fame": 0.0, "capanne": 0.0, "attrezzi": 0.0, "campo": 0.0, "lav": 0.0, "round": 0.0, "carte": 0.0, "punti": 0.0, "posti_capanna_vuoti": 0.0, "caccia": 0.0, "cibo_fine": 0.0, "legno_fine": 0.0, "caccia_senza_bisogno": 0.0, "caccia_oltre": 0.0}
	for p in n:
		var m := Motore.new()
		var nn := int(OS.get_environment("N")) if OS.get_environment("N") != "" else 4
		var gg: Array = []
		for i in nn:
			gg.append({"nome": "G%d" % i})
		m.nuova({"giocatori": gg, "seme": 8000 + p, "esp": OS.get_environment("ESP") != "", "sb": OS.get_environment("SB") != ""})
		for g in m.S["G"]:
			g["tipo"] = "ia"
		var k := 0
		var ultimo_round := 0
		while m.S["attesa"]["tipo"] != "fine" and k < 8000:
			if m.S["fase"] == "azioni" and int(m.S["round"]) != ultimo_round:
				ultimo_round = int(m.S["round"])
				for s in m.S["pile"].size():
					if s < m.S["pile"].size() and not m.S["pile"][s].is_empty() and m.S["occ"]["edif%d" % s].is_empty():
						tot["posti_capanna_vuoti"] += 1
			var mossa: Dictionary = IAPrec.scegli(m, rng) if OS.get_environment("PREC") != "" else IA.scegli(m, rng)
			if str(mossa.get("t", "")) == "piazza" and str(mossa.get("l", "")) == "caccia":
				tot["caccia"] += int(mossa["n"])
				var gq: Dictionary = m.S["G"][int(m.S["attesa"]["g"])]
				if not gq.is_empty() and int(gq["lav"]) - int(gq["campo"]) - int(gq["cibo"]) <= 0:
					tot["caccia_senza_bisogno"] += int(mossa["n"])
				if not gq.is_empty():
					var bis: int = int(gq["lav"]) - int(gq["campo"]) - int(gq["cibo"])
					tot["caccia_oltre"] += maxi(0, int(mossa["n"]) - maxi(0, int(ceil(bis * 2.0 / 3.5))))
			m.fai(mossa)
			if false: m.fai(IAPrec.scegli(m, rng) if OS.get_environment("PREC") != "" else IA.scegli(m, rng))
			for e in m.ev:
				if e["e"] == "cibo" and str(e["come"]) == "fame":
					tot["fame"] += 1
			m.ev.clear()
			k += 1
		tot["round"] += int(m.S["round"])
		for i in m.S["n"]:
			var g: Dictionary = m.S["G"][i]
			tot["capanne"] += g["edifici"].size()
			tot["denti"] += int(g.get("d", 0))
			tot["scambio"] += int(g.get("scambio", 0))
			tot["attrezzi"] += m.somma_attrezzi(g)
			tot["campo"] += int(g["campo"])
			tot["lav"] += int(g["lav"])
			if int(g["lav"]) <= 6:
				tot["bloccati"] += 1
			tot["carte"] += g["carte"].size()
			tot["cibo_fine"] += int(g["cibo"])
			tot["legno_fine"] += int(g["l"])
			tot["punti"] += int(m.punteggio(i)["totale"])
	for k in tot:
		print(k, ": ", "%.2f" % (tot[k] / (n * (1.0 if k in ["round", "posti_capanna_vuoti"] else float(int(OS.get_environment("N")) if OS.get_environment("N") != "" else 4)))))
	quit()
