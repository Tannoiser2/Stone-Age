extends SceneTree
## Confronto fra l'IA nuova e quella vecchia: partite a 4 con due posti a testa, posti scambiati a ogni partita.
## Uso: godot --headless --path . -s tests/confronto.gd -- [partite]
func _init() -> void:
	var arg := OS.get_cmdline_user_args()
	var quante := int(arg[0]) if arg.size() > 0 else 60
	var prec := OS.get_environment("PREC") != ""     # PREC=1: contro la versione precedente (tests/ia_prec.gd)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var somma := [0.0, 0.0]
	var vinte := [0, 0]
	var capanne := [0.0, 0.0]
	var rinunce := [0, 0]
	var carte := [0.0, 0.0]
	var lav := [0.0, 0.0]
	var cibo := [0.0, 0.0]
	for p in quante:
		var m := Motore.new()
		var ng := int(OS.get_environment("NG")) if OS.get_environment("NG") != "" else 4
		var nomi := [{"nome": "A"}, {"nome": "B"}, {"nome": "C"}, {"nome": "D"}, {"nome": "E"}].slice(0, ng)
		m.nuova({"giocatori": nomi, "seme": int(OS.get_environment("SEME") if OS.get_environment("SEME") != "" else "5000") + p})
		for g in m.S["G"]:
			g["tipo"] = "ia"
		var k := 0
		while m.S["attesa"]["tipo"] != "fine" and k < 8000:
			var gi := int(m.S["attesa"]["g"])
			var nuova: bool = (gi + p) % 2 == 0
			var a: Dictionary = IA.scegli(m, rng) if nuova else (IAPrec.scegli(m, rng) if prec else IAVecchia.scegli(m, rng))
			m.fai(a)
			for e in m.ev:
				if e["e"] == "lascia" and str(e["l"]).begins_with("edif") and (int(e["g"]) + p) % 2 == 0 and arg.size() > 1:
					var gg: Dictionary = m.S["G"][int(e["g"])]
					print("rinuncia: tessera ", Dati.EDIFICI[int(m.S["pile"][int(str(e["l"]).substr(4))].back())], " ha ", [gg["l"], gg["a"], gg["p"], gg["o"]], " jolly ", gg["jolly"])
				if e["e"] == "lascia" and str(e["l"]).begins_with("edif"):
					rinunce[0 if (int(e["g"]) + p) % 2 == 0 else 1] += 1
			m.ev.clear()
			k += 1
		var cl: Array = m.S["attesa"]["classifica"]
		for c in cl:
			var chi := 0 if (int(c["g"]) + p) % 2 == 0 else 1
			somma[chi] += c["totale"]
			capanne[chi] += m.S["G"][int(c["g"])]["edifici"].size()
			lav[chi] += int(m.S["G"][int(c["g"])]["lav"])
			cibo[chi] += int(m.S["G"][int(c["g"])]["cibo"])
			carte[chi] += c["verdi"] + c["sciamani"] + c["attrezzi"] + c["contadini"] + c["costruttori"]
		vinte[0 if (int(cl[0]["g"]) + p) % 2 == 0 else 1] += 1
	var n := quante * (int(OS.get_environment("NG")) if OS.get_environment("NG") != "" else 4) / 2.0
	print("NUOVA: media %.1f punti, vittorie %d, capanne a testa %.1f, capanne prenotate e non prese %d, punti dalle carte %.1f" % [somma[0] / n, vinte[0], capanne[0] / n, rinunce[0], carte[0] / n])
	print("VECCHIA: media %.1f punti, vittorie %d, capanne a testa %.1f, capanne prenotate e non prese %d, punti dalle carte %.1f" % [somma[1] / n, vinte[1], capanne[1] / n, rinunce[1], carte[1] / n])
	print("lavoratori a fine partita: nuova %.1f, vecchia %.1f; cibo avanzato: nuova %.1f, vecchia %.1f" % [lav[0] / n, lav[1] / n, cibo[0] / n, cibo[1] / n])
	quit()
