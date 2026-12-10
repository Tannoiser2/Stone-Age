extends SceneTree
## Quanto sbaglia l'IA a stimare i round che restano: per ogni round, stima e round veri rimasti.
## STILE come in contro_umano.gd (un posto con spinte diverse). Uso: godot --headless --path . -s tests/durata.gd -- [partite]
func _init() -> void:
	var arg := OS.get_cmdline_user_args()
	var quante := int(arg[0]) if arg.size() > 0 else 40
	var stile := OS.get_environment("STILE")
	var sp := stile.split(",") if stile != "" else PackedStringArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var stime := {}     # round -> [somma stima, somma veri, conteggio]
	var tot_round := 0.0
	for p in quante:
		var m := Motore.new()
		m.nuova({"giocatori": [{"nome": "A"}, {"nome": "B"}, {"nome": "C"}, {"nome": "D"}], "seme": 7000 + p})
		for g in m.S["G"]:
			g["tipo"] = "ia"
		var umano := p % 4
		var viste := {}
		var k := 0
		while m.S["attesa"]["tipo"] != "fine" and k < 8000:
			var r := int(m.S["round"])
			if m.S["fase"] == "azioni" and not viste.has(r):
				viste[r] = IA.stima_round(m)
			var gi := int(m.S["attesa"]["g"])
			if sp.size() > 0:
				IA.PROVA_CAPANNE = float(sp[0]) if gi == umano else 0.0
				IA.PROVA_CARTE = float(sp[1]) if gi == umano else 0.0
				IA.PROVA_ATTREZZI = float(sp[2]) if gi == umano and sp.size() > 2 else 0.0
				IA.PROVA_CAMPO = float(sp[3]) if gi == umano and sp.size() > 3 else 0.0
			m.fai(IA.scegli(m, rng))
			m.ev.clear()
			k += 1
		var fine := int(m.S["round"])
		tot_round += fine
		for r in viste:
			var s: Array = stime.get(r, [0.0, 0.0, 0])
			s[0] += float(viste[r]); s[1] += fine - int(r) + 1; s[2] += 1
			stime[r] = s
	print("round medi: %.2f" % (tot_round / quante))
	var ks := stime.keys(); ks.sort()
	for r in ks:
		var s: Array = stime[r]
		print("round %d: stima %.1f, veri %.1f (%d partite)" % [r, s[0] / s[2], s[1] / s[2], s[2]])
	quit()
