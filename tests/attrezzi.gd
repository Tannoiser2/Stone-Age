extends SceneTree
func _init() -> void:
	var chieste := 0
	var inutili := 0
	for p in 40:
		var m := Motore.new()
		m.nuova({"giocatori": [{"nome": "A"}, {"nome": "B"}, {"nome": "C"}], "seme": 300 + p})
		for g in m.S["G"]:
			g["tipo"] = "ia"
		var rng := RandomNumberGenerator.new()
		rng.seed = p
		var k := 0
		while m.S["attesa"]["tipo"] != "fine" and k < 6000:
			var a: Dictionary = m.S["attesa"]
			if a["tipo"] == "attrezzi":
				chieste += 1
				var g: Dictionary = m.S["G"][int(a["g"])]
				var mx := 0
				for u in a["disp"]:
					mx += int(g["attrezzi"][u]) if u < 10 else int(a["unici"][u - 10])
				var v := int(Dati.VALORE[a["ris"]])
				if int((int(a["somma"]) + mx) / v) == int(int(a["somma"]) / v):
					inutili += 1
			m.fai(IA.scegli(m, rng))
			m.ev.clear()
			k += 1
	print("domande sugli attrezzi: ", chieste, ", inutili: ", inutili)
	quit()
