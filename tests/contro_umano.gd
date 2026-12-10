extends SceneTree
## Partite a 4: un giocatore «da capanne» (tests/ia_capanne.gd, come un umano che punta tutto sulle capanne)
## contro tre IA vere. Il posto del giocatore da capanne cambia a ogni partita.
## Uso: godot --headless --path . -s tests/contro_umano.gd -- [partite]   (SEME=numero per cambiare le partite)
func _init() -> void:
	var arg := OS.get_cmdline_user_args()
	var quante := int(arg[0]) if arg.size() > 0 else 60
	var seme0 := int(OS.get_environment("SEME")) if OS.get_environment("SEME") != "" else 7000
	var stile := OS.get_environment("STILE")      # "cap,car": al posto del giocatore da capanne un'IA con quelle spinte
	var cap := float(stile.split(",")[0]) if stile != "" else 0.0
	var car := float(stile.split(",")[1]) if stile != "" else 0.0
	var att := float(stile.split(",")[2]) if stile.split(",").size() > 2 else 0.0
	var kf := IA.K_FAME
	var kc := IA.K_CAMPO
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var vinte := [0, 0]
	var punti := [0.0, 0.0]
	var capanne := [0.0, 0.0]
	var percorso := [0.0, 0.0]
	var carte := [0.0, 0.0]
	var attr := [0.0, 0.0]
	for p in quante:
		var m := Motore.new()
		m.nuova({"giocatori": [{"nome": "A"}, {"nome": "B"}, {"nome": "C"}, {"nome": "D"}], "seme": seme0 + p})
		for g in m.S["G"]:
			g["tipo"] = "ia"
		var umano := p % 4
		var k := 0
		while m.S["attesa"]["tipo"] != "fine" and k < 8000:
			var gi := int(m.S["attesa"]["g"])
			if stile == "":
				m.fai(IACapanne.scegli(m, rng) if gi == umano else IA.scegli(m, rng))
			else:
				IA.PROVA_CAPANNE = cap if gi == umano else 0.0
				IA.PROVA_CARTE = car if gi == umano else 0.0
				IA.PROVA_ATTREZZI = att if gi == umano else 0.0
				# le regolazioni in prova (K_FAME, K_CAMPO) valgono solo per le tre IA: il bot resta quello di base
				IA.K_FAME = 0.0 if gi == umano else kf
				IA.K_CAMPO = 0.6 if gi == umano else kc
				m.fai(IA.scegli(m, rng))
			m.ev.clear()
			k += 1
		var cl: Array = m.S["attesa"]["classifica"]
		vinte[0 if int(cl[0]["g"]) == umano else 1] += 1
		for c in cl:
			var chi := 0 if int(c["g"]) == umano else 1
			punti[chi] += c["totale"]
			capanne[chi] += m.S["G"][int(c["g"])]["edifici"].size()
			percorso[chi] += int(m.S["G"][int(c["g"])]["pv"])
			attr[chi] += m.somma_attrezzi(m.S["G"][int(c["g"])])
			carte[chi] += c["verdi"] + c["sciamani"] + c["attrezzi"] + c["contadini"] + c["costruttori"]
	var nu := float(quante)
	var ni := quante * 3.0
	print("DA CAPANNE: vittorie %d su %d, media %.1f punti, capanne %.1f, percorso %.1f, carte %.1f, attrezzi %.1f" % [vinte[0], quante, punti[0] / nu, capanne[0] / nu, percorso[0] / nu, carte[0] / nu, attr[0] / nu])
	print("IA:         vittorie %d, media %.1f punti, capanne %.1f, percorso %.1f, carte %.1f, attrezzi %.1f" % [vinte[1], punti[1] / ni, capanne[1] / ni, percorso[1] / ni, carte[1] / ni, attr[1] / ni])
	quit()
