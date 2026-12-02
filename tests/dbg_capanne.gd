extends SceneTree
func _init() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var scelte := {}
	var occasioni := 0
	var mancati := 0
	var tot_ris_fine_round := 0.0
	var campioni := 0
	for p in 15:
		var m := Motore.new()
		m.nuova({"giocatori": [{"nome": "A"}, {"nome": "B"}, {"nome": "C"}, {"nome": "D"}], "seme": 8000 + p})
		for g in m.S["G"]:
			g["tipo"] = "ia"
		var k := 0
		while m.S["attesa"]["tipo"] != "fine" and k < 8000:
			var a: Dictionary = m.S["attesa"]
			if a["tipo"] == "piazza":
				var gi := int(a["g"])
				var g: Dictionary = m.S["G"][gi]
				var pagabile := false
				for x in m.azioni():
					if str(x["l"]).begins_with("edif") and not m.pagamenti_edificio(g, int(m.S["pile"][int(str(x["l"]).substr(4))].back())).is_empty():
						pagabile = true
				var mv := IA.scegli(m, rng)
				if pagabile:
					occasioni += 1
					if not str(mv["l"]).begins_with("edif"):
						mancati += 1
						scelte[mv["l"]] = int(scelte.get(mv["l"], 0)) + 1
				m.fai(mv)
			else:
				if a["tipo"] == "cibo" or (m.S["fase"] == "cibo"):
					pass
				m.fai(IA.scegli(m, rng))
			m.ev.clear()
			k += 1
	print("occasioni con capanna pagabile: ", occasioni, " non prese: ", mancati, " scelte invece: ", scelte)
	quit()
