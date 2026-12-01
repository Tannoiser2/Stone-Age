class_name IAVecchia
extends RefCounted
## Avversario artificiale: sceglie fra le mosse lecite con qualche criterio da giocatore esperto
## (crescita presto, cibo assicurato, carte a buon prezzo, capanne quando ci sono le risorse).

static func scegli(m: Motore, rng: RandomNumberGenerator) -> Dictionary:
	var a: Dictionary = m.S["attesa"]
	var gi := int(a.get("g", 0))
	if m.automa(gi) and a["tipo"] == "piazza":
		return m.mossa_automa()
	var az := m.azioni()
	var g: Dictionary = m.S["G"][gi]
	match str(a["tipo"]):
		"piazza":
			return _piazza(m, gi, az, rng)
		"attiva":
			# prima le raccolte (servono risorse), poi carte e capanne
			var ordine := ["campo", "attrezzi", "capanna", "caccia", "foresta", "argilla", "cava", "fiume", "carta0", "carta1", "carta2", "carta3", "edif0", "edif1", "edif2", "edif3"]
			for l in ordine:
				for x in az:
					if x["t"] == "attiva" and x["l"] == l:
						return x
		"attrezzi":
			return _attrezzi(m, a, g, az)
		"carta":
			return _paga_meno(az)
		"edif":
			return _paga_piu(az)
		"dado":
			var pref := [6, 5, 4, 3, 2, 1]
			if int(g["campo"]) >= 8:
				pref = [5, 4, 3, 6, 2, 1]
			for v in pref:
				for x in az:
					if x["t"] == "dado" and int(x["v"]) == v:
						return x
		"cibo":
			var p := _paga_meno(az)
			if p["t"] == "paga" and Dati.punti_paga(Motore.conta(p["p"])) <= int(m.S["fame"]) + 6:
				return p
			for x in az:
				if x["t"] == "fame":
					return x
	return az[0]

static func _paga_meno(az: Array) -> Dictionary:
	var best := {}
	var bv := 9999
	for x in az:
		if x["t"] == "paga":
			var v := Dati.punti_paga(Motore.conta(x["p"]))
			if v < bv:
				bv = v
				best = x
	if best.is_empty():
		for x in az:
			if x["t"] in ["lascia", "fame"]:
				return x
	return best

static func _paga_piu(az: Array) -> Dictionary:
	var best := {}
	var bv := -1
	for x in az:
		if x["t"] == "paga":
			var v := Dati.punti_paga(Motore.conta(x["p"]))
			if v > bv:
				bv = v
				best = x
	if best.is_empty():
		for x in az:
			if x["t"] == "lascia":
				return x
	return best

static func _attrezzi(m: Motore, a: Dictionary, g: Dictionary, az: Array) -> Dictionary:
	# usa il minimo di attrezzi che fa guadagnare una risorsa in più
	var val := int(Dati.VALORE[a["ris"]])
	var base := int(a["somma"])
	var best: Dictionary = az[0]
	var bq := int(base / val)
	var bcosto := 0
	for x in az:
		var extra := 0
		for u in x["u"]:
			extra += int(g["attrezzi"][int(u)]) if int(u) < 10 else int(a["unici"][int(u) - 10]) + 1
		var veri := 0
		for u in x["u"]:
			veri += int(g["attrezzi"][int(u)]) if int(u) < 10 else int(a["unici"][int(u) - 10])
		var q := int((base + veri) / val)
		if q > bq or (q == bq and extra < bcosto):
			bq = q
			bcosto = extra
			best = x
	return best

static func _piazza(m: Motore, gi: int, az: Array, rng: RandomNumberGenerator) -> Dictionary:
	var g: Dictionary = m.S["G"][gi]
	var S: Dictionary = m.S
	var lib := int(g["liberi"])
	var tot := m.tot_ris(g)
	var bisogno := int(g["lav"]) - int(g["campo"]) - int(g["cibo"])    # cibo che manca a fine round
	if g["messi"].has("caccia"):
		bisogno = 0
	var servono := clampi(int(ceil(bisogno * 2.0 / 3.5)), 0, lib)
	var avanti: float = S["mazzo"].size() / 3.0 + 1.0     # round rimasti, più o meno
	for p in S["pile"]:
		avanti = minf(avanti, p.size() * 1.6 + 1.0)
	var in_raccolta := 0
	for l in Dati.RACCOLTA:
		in_raccolta += m.quanti(l, gi)
	var val := {}
	var singoli_buoni := 0
	for x in az:
		var l: String = x["l"]
		if val.has(l):
			continue
		var v := -99.0
		if l == "campo":
			v = 1.7 * avanti if int(g["campo"]) < 8 else 1.0
		elif l == "attrezzi":
			v = 1.1 * avanti + 1.0 if m.somma_attrezzi(g) < 10 else 1.0
		elif l == "capanna":
			v = 1.5 * avanti - 4.0 if int(g["cibo"]) + int(g["campo"]) * 2 >= int(g["lav"]) - 2 else 0.5
		elif l.begins_with("carta"):
			var costo := int(l.substr(5)) + 1
			var pagabile := tot + in_raccolta + (lib - 1 - servono) * 0.9 >= costo
			v = (_valore_carta(m, g, int(S["fila"][costo - 1]), avanti) - costo * 2.6) if pagabile else -5.0
		elif l.begins_with("edif"):
			var pg := m.pagamenti_edificio(g, int(S["pile"][int(l.substr(4))].back()))
			if not pg.is_empty():
				var mx := 0
				for p in pg:
					mx = maxi(mx, Dati.punti_paga(Motore.conta(p)) - p.length())
				v = mx * 0.9 + 3.0
		if l != "caccia" and not Dati.RACCOLTA.has(l):
			val[l] = maxf(v, -12.0)
			if v > 4.0:
				singoli_buoni += 1
	var best: Dictionary = az[0]
	var bv := -1e9
	for x in az:
		var l: String = x["l"]
		var n := int(x["n"])
		var v := 0.0
		if val.has(l):
			v = float(val[l]) + 5.0      # i posti singoli vanno presi prima che li prenda un altro
		elif l == "caccia":
			if bisogno > 0:
				v = minf(n, servono) * 5.0 - maxf(0, n - servono) * 1.5 + (3.0 if lib - n <= singoli_buoni else 0.0)
			else:
				v = n * 1.2 - 1.0
			if n == lib and singoli_buoni == 0:
				v += 0.5
		else:
			var r: String = Dati.LUOGHI[l]["ris"]
			var resa := float(n * 3.5 / float(Dati.VALORE[r]))
			var peso := {"l": 3.2, "a": 3.9, "p": 4.6, "o": 5.0}
			v = resa * float(peso[r]) - (1.5 if n == 1 and int(Dati.VALORE[r]) >= 5 else 0.0)
			if r == "l" and tot < 3:
				v += 2.0
			if tot >= 9:
				v *= 0.6
			var tenere := singoli_buoni + servono
			if lib - n < tenere:
				v -= (tenere - (lib - n)) * 5.0
		v += rng.randf() * 0.6
		if v > bv:
			bv = v
			best = x
	return best

static func _valore_carta(m: Motore, g: Dictionary, id: int, avanti := 5.0) -> float:
	var c: Dictionary = Dati.CARTE[id]
	var v := 0.0
	var su: Array = c["su"]
	match str(su[0]):
		"cibo": v = int(su[1]) * 0.9
		"ris": v = int(su[2]) * int(Dati.VALORE[su[1]]) * 0.8
		"lancio": v = 4.0
		"pv": v = 3.0
		"attrezzo": v = 1.0 * avanti
		"campo": v = 1.6 * avanti
		"carta": v = 6.0
		"unico": v = int(su[1]) * 0.6
		"jolly": v = 8.0
		"dadi": v = 4.0
	if c.has("v"):
		var ho := {}
		for x in g["carte"]:
			var cx: Dictionary = Dati.CARTE[int(x)]
			if cx.has("v"):
				ho[cx["v"]] = int(ho.get(cx["v"], 0)) + 1
		if not ho.has(c["v"]):
			v += 2 * ho.size() + 1 + minf(avanti, 4.0)
		else:
			var doppie := 0
			for k in ho:
				if int(ho[k]) > 1:
					doppie += 1
			v += (2 * doppie + 1) if int(ho[c["v"]]) == 1 else 0.0
	else:
		var mm: Array = c["m"]
		var base := {"sciamano": int(g["lav"]) + 1, "attrezzi": m.somma_attrezzi(g) + 2, "contadino": int(g["campo"]) + 2, "costruttore": g["edifici"].size() + 2}
		v += int(mm[1]) * float(base[mm[0]])
	return v
