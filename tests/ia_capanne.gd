class_name IACapanne
extends RefCounted
## Avversario di prova che gioca come un umano «da capanne»: campo e attrezzi presto, poi tutti i
## lavoratori a raccogliere legno, argilla e pietra e ogni round una o più capanne. Serve solo nei test
## per vedere se l'IA vera regge contro questa strategia. Le altre decisioni le prende come l'IA vera.

static func scegli(m: Motore, rng: RandomNumberGenerator) -> Dictionary:
	var a: Dictionary = m.S["attesa"]
	if a["tipo"] != "piazza":
		return IA.scegli(m, rng)
	var gi := int(a["g"])
	var g: Dictionary = m.S["G"][gi]
	var az := m.azioni()
	var lib := int(g["liberi"])
	var round := int(m.S["round"])
	var prese := {}
	for x in az:
		prese[x["l"]] = maxi(int(prese.get(x["l"], 0)), int(x["n"]))
	# risorse già impegnate per capanne prenotate
	var ris := IA._riservate(m, g)
	# 1) capanne pagabili subito (o quasi, se sto già raccogliendo quello che manca)
	var best := ""
	var bp := -1
	for l in prese:
		if not str(l).begins_with("edif"):
			continue
		var slot := int(str(l).substr(4))
		var cf := IA._costo_pila(m, slot)
		if cf.is_empty():
			var pg := m.pagamenti_edificio(g, int(m.S["pile"][slot].back()))
			for p in pg:
				var pt := Dati.punti_paga(Motore.conta(p))
				if pt >= 12 and pt > bp:
					bp = pt
					best = l
			continue
		var manca := 0
		for k in cf:
			manca += maxi(0, int(cf[k]) + int(ris[k]) - int(g[k]))
		if manca <= (2 if lib >= 4 else (1 if lib >= 3 else 0)):
			var pt := Dati.punti_paga(cf)
			if pt > bp:
				bp = pt
				best = l
	if best != "":
		return _metti(az, best, 1)
	# 2) presto: campo e attrezzi; lavoratori finché il cibo regge
	if prese.has("attrezzi") and m.somma_attrezzi(g) < 9 and round <= 8:
		return _metti(az, "attrezzi", 1)
	if prese.has("campo") and int(g["campo"]) < 5 and round <= 7:
		return _metti(az, "campo", 1)
	if prese.has("capanna") and lib >= 2 and int(g["lav"]) < 8 and round <= 7:
		return _metti(az, "capanna", 2)
	# carte a buon prezzo con le risorse che avanzano
	var avanzo := m.tot_ris(g)
	for k in ris:
		avanzo -= int(ris[k])
	var avanti: float = m.S["mazzo"].size() / 3.0 + 1.0
	for c in 4:
		var l := "carta%d" % c
		if prese.has(l) and avanzo >= c + 1 and IA._valore_carta(m, g, int(m.S["fila"][c]), avanti) >= (c + 1) * 2.2:
			return _metti(az, l, 1)
	# 3) cibo che manca
	var bisogno := int(g["lav"]) - int(g["campo"]) - int(g["cibo"])
	if bisogno > 0 and prese.has("caccia") and not g["messi"].has("caccia"):
		return _metti(az, "caccia", clampi(int(ceil(bisogno * 2.0 / 3.5)), 1, mini(lib, int(prese["caccia"]))))
	# 4) raccogliere ciò che serve alle capanne in cima alle pile
	var serve := {"l": 0.0, "a": 0.0, "p": 0.0, "o": 0.0}
	for s in m.S["pile"].size():
		if m.S["pile"][s].is_empty():
			continue
		var cf := IA._costo_pila(m, s)
		for k in cf:
			serve[k] += maxf(0.0, int(cf[k]) - int(g[k]))
	var luogo := {"l": "foresta", "a": "argilla", "p": "cava", "o": "fiume"}
	var scelta := ""
	var sv := 0.0
	for k in serve:
		var l: String = luogo[k]
		if prese.has(l) and float(serve[k]) * float(Dati.VALORE[k]) > sv:
			sv = float(serve[k]) * float(Dati.VALORE[k])
			scelta = l
	if scelta == "":
		for l in ["foresta", "argilla", "cava"]:
			if prese.has(l):
				scelta = l
				break
	if scelta != "":
		return _metti(az, scelta, mini(lib, int(prese[scelta])))
	return IA.scegli(m, rng)

static func _metti(az: Array, l: String, n: int) -> Dictionary:
	var best: Dictionary = {}
	for x in az:
		if x["l"] == l and (best.is_empty() or absi(int(x["n"]) - n) < absi(int(best["n"]) - n)):
			best = x
	return best if not best.is_empty() else az[0]
