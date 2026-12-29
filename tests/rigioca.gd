extends SceneTree
## Rigioca una partita salvata dal suo seme. FILE=partita.json SEME=n
## MODO=esatta: rifà tutte le mosse salvate e controlla che il punteggio torni identico.
## MODO=ia (predefinito): le mosse degli umani sono quelle salvate finché restano lecite, le IA giocano con l'IA attuale
## (PREC=1: con la versione precedente in tests/ia_prec.gd). Quando una mossa salvata non è più lecita, da lì l'umano
## è giocato dall'IA (versione precedente, per non regalargli la nuova).
func _init() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("FILE")))
	var modo := OS.get_environment("MODO") if OS.get_environment("MODO") != "" else "ia"
	var prec := OS.get_environment("PREC") != ""
	var gg: Array = []
	for i in d["giocatori"].size():
		gg.append({"nome": d["giocatori"][i][0], "tipo": d["giocatori"][i][1], "col": int(d["fine"]["G"][i]["col"])})
	var m := Motore.new()
	m.nuova({"giocatori": gg, "seme": int(OS.get_environment("SEME")) if OS.get_environment("SEME") != "" else int(d["fine"]["seme"]), "esp": bool(d["fine"].get("esp", false)), "sb": bool(d["fine"].get("sb", false))})
	var storia: Array = d["storia"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var coda := {}       # per ogni umano, le sue mosse salvate in ordine
	for e in storia:
		if modo == "esatta" or str(d["giocatori"][int(e[1])][1]) == "umano":
			if not coda.has(int(e[1])):
				coda[int(e[1])] = []
			coda[int(e[1])].append(e[3])
	var uguali := {}
	var deviato := {}
	var k := 0
	var ferma := int(OS.get_environment("FERMA")) if OS.get_environment("FERMA") != "" else 99
	while m.S["attesa"]["tipo"] != "fine" and k < 8000 and int(m.S["round"]) < ferma:
		var gi := int(m.S["attesa"]["g"])
		var a = null
		var fino := int(OS.get_environment("FINO")) if OS.get_environment("FINO") != "" else 99
		if coda.has(gi) and int(m.S["round"]) >= fino and not deviato.has(gi):
			deviato[gi] = [int(m.S["round"]), "fine delle mosse salvate usate", m.S["attesa"]]
		if coda.has(gi) and not deviato.has(gi) and not coda[gi].is_empty():
			a = coda[gi][0]
			if m.lecita(Motore._interi(a)):
				coda[gi].pop_front()
				uguali[gi] = uguali.get(gi, 0) + 1
			else:
				deviato[gi] = [int(m.S["round"]), a, m.S["attesa"]]
				a = null
		if a == null:
			if coda.has(gi):
				a = IAPrec.scegli(m, rng)
			else:
				a = IAPrec.scegli(m, rng) if prec else IA.scegli(m, rng)
		m.fai(Motore._interi(a))
		m.ev.clear()
		k += 1
	print("round finale ", m.S["round"], " (originale ", d["fine"]["round"], ")")
	for gi in m.S["G"].size():
		var p: Dictionary = m.punteggio(gi)
		var g: Dictionary = m.S["G"][gi]
		print("%s: %d punti (originale %d) - capanne %d, carte %d, campo %d, lavoratori %d, attrezzi %d, cibo avanzato %d" % [g["nome"], p["totale"], d["classifica"].filter(func(c): return int(c["g"]) == gi)[0]["totale"], g["edifici"].size(), g["carte"].size(), g["campo"], g["lav"], m.somma_attrezzi(g), g["cibo"]])
		print("   ", p)
	for gi in coda:
		print("mosse salvate di ", m.S["G"][gi]["nome"], " rifatte uguali: ", uguali.get(gi, 0), " su ", storia.filter(func(e): return int(e[1]) == gi).size())
		if deviato.has(gi):
			print("   la prima non più lecita al round ", deviato[gi][0], ": ", deviato[gi][1], " mentre si aspettava ", deviato[gi][2])
	quit()
