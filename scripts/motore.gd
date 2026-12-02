class_name Motore
extends RefCounted
## Regole di Stone Age (gioco base, 2-4 giocatori) e Automa per il solitario.
## Lo stato S è tutto serializzabile in JSON; ogni decisione è in S["attesa"], le mosse lecite in azioni().

var S: Dictionary = {}
var ev: Array = []          # eventi dell'ultima mossa, per le animazioni
var rng := RandomNumberGenerator.new()

const FACCE_DADO := ["l", "a", "p", "o", "attrezzo", "campo"]

# ------------------------------------------------------------------ preparazione
func nuova(cfg: Dictionary) -> void:
	var gg: Array = cfg["giocatori"]
	rng.seed = int(cfg.get("seme", randi()))
	S = {"n": gg.size(), "G": [], "occ": {}, "round": 1, "fase": "piazza", "attesa": null, "log": [],
		"fame": int(cfg.get("fame", 10)), "automa_pv": int(cfg.get("automa_pv", 15)), "coda": null, "ultimo": false, "cibo_i": 0}
	for i in gg.size():
		var g: Dictionary = gg[i]
		S["G"].append({"nome": g["nome"], "tipo": g.get("tipo", "umano"), "col": int(g.get("col", i)), "lav": 5, "liberi": 5, "cibo": 12,
			"l": 0, "a": 0, "p": 0, "o": 0, "campo": 0, "attrezzi": [], "usati": [], "unici": [], "carte": [], "edifici": [],
			"pv": 0, "jolly": 0, "messi": [], "fami": 0})
	for l in Dati.ORDINE_LUOGHI:
		S["occ"][l] = []
	var mazzo: Array = range(Dati.CARTE.size())
	_mescola(mazzo)
	S["mazzo"] = mazzo
	S["fila"] = [-1, -1, -1, -1]
	for i in 4:
		S["fila"][i] = S["mazzo"].pop_back()
	var tess: Array = []
	for i in Dati.EDIFICI.size():
		for k in int(Dati.EDIFICI[i][1]):
			tess.append(i)
	_mescola(tess)
	S["pile"] = []
	for i in S["n"]:
		S["pile"].append(tess.slice(i * 7, i * 7 + 7))
	S["primo"] = rng.randi() % S["n"]
	if cfg.has("primo"):
		S["primo"] = int(cfg["primo"])
	var carte_bot: Array = []
	for k in range(1, 11):
		carte_bot.append([k, -1])
		carte_bot.append([k, 1])
	_mescola(carte_bot)
	S["bot"] = {"mazzo": carte_bot, "col": 1, "dir": 1, "nuovo": true}
	_log("Comincia %s." % S["G"][S["primo"]]["nome"])
	_inizio_round()

func _mescola(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t = a[i]
		a[i] = a[j]
		a[j] = t

func _dado() -> int:
	return rng.randi() % 6 + 1

func _log(t: String) -> void:
	S["log"].append(t)
	while S["log"].size() > 40:
		S["log"].pop_front()

func salva() -> String:
	S["rng"] = str(rng.state)
	return JSON.stringify(S)

func carica(j: String) -> bool:
	var d = JSON.parse_string(j)
	if not (d is Dictionary) or not d.has("G"):
		return false
	S = _interi(d)
	rng.state = int(str(S.get("rng", "1")))
	ev = []
	return true

## Il JSON trasforma gli interi in decimali: li riporta interi.
static func _interi(v):
	if v is float and v == floorf(v):
		return int(v)
	if v is Array:
		for i in v.size():
			v[i] = _interi(v[i])
	elif v is Dictionary:
		for k in v.keys():
			v[k] = _interi(v[k])
	return v

# ------------------------------------------------------------------ utilità
func g_(i: int) -> Dictionary:
	return S["G"][i]

func automa(i: int) -> bool:
	return S["G"][i]["tipo"] == "automa"

func tot_ris(g: Dictionary) -> int:
	return int(g["l"]) + int(g["a"]) + int(g["p"]) + int(g["o"])

func somma_attrezzi(g: Dictionary) -> int:
	var t := 0
	for v in g["attrezzi"]:
		t += int(v)
	return t

func quanti(l: String, gi: int) -> int:
	return S["occ"][l].count(gi)

func costo_carta(slot: int) -> int:
	return slot + 1

## Tutti i modi di pagare k risorse con quelle del giocatore: testi come "llap".
func _combina(g: Dictionary, k: int, tipi := 0) -> Array:
	var out: Array = []
	for nl in range(0, mini(k, int(g["l"])) + 1):
		for na in range(0, mini(k - nl, int(g["a"])) + 1):
			for np in range(0, mini(k - nl - na, int(g["p"])) + 1):
				var no := k - nl - na - np
				if no > int(g["o"]):
					continue
				if tipi > 0 and (int(nl > 0) + int(na > 0) + int(np > 0) + int(no > 0)) != tipi:
					continue
				out.append("l".repeat(nl) + "a".repeat(na) + "p".repeat(np) + "o".repeat(no))
	return out

static func conta(p: String) -> Dictionary:
	return {"l": p.count("l"), "a": p.count("a"), "p": p.count("p"), "o": p.count("o")}

func _togli(g: Dictionary, p: String) -> void:
	for ch in p:
		g[ch] = int(g[ch]) - 1

func pagamenti_edificio(g: Dictionary, id: int) -> Array:
	var e: Array = Dati.EDIFICI[id]
	if str(e[2]) == "var":
		return _combina(g, int(e[3]), int(e[4]))
	if str(e[2]) == "17":
		var out: Array = []
		for k in range(1, 8):
			out.append_array(_combina(g, k))
		return out
	var c := Dati.costo_fisso(e)
	for r in Dati.RIS:
		if int(g[r]) < c[r]:
			return []
	return [str(e[2])]

# ------------------------------------------------------------------ round
func _inizio_round() -> void:
	for i in S["n"]:
		var g: Dictionary = S["G"][i]
		g["liberi"] = g["lav"]
		g["messi"] = []
		g["usati"] = []
		for k in g["attrezzi"].size():
			g["usati"].append(false)
	for l in S["occ"]:
		S["occ"][l] = []
	S["fase"] = "piazza"
	S["turno"] = S["primo"]
	S["bot"]["nuovo"] = true
	S["attesa"] = {"tipo": "piazza", "g": S["primo"]}
	ev.append({"e": "round", "n": S["round"]})

func _posti_piazza(gi: int) -> Array:
	var g: Dictionary = S["G"][gi]
	var out: Array = []
	var lib := int(g["liberi"])
	var n: int = S["n"]
	var villaggio_pieni := 0
	for v in Dati.VILLAGGIO:
		if not S["occ"][v].is_empty():
			villaggio_pieni += 1
	for l in Dati.ORDINE_LUOGHI:
		if g["messi"].has(l):
			continue
		var occ: Array = S["occ"][l]
		if l == "caccia":
			out.append([l, 1, lib])
		elif Dati.RACCOLTA.has(l):
			var liberi_qui := 7 - occ.size()
			if liberi_qui <= 0:
				continue
			if n < 4:
				var diversi := {}
				for x in occ:
					diversi[x] = true
				if diversi.size() >= (1 if n == 2 else 2):
					continue
			out.append([l, 1, mini(lib, liberi_qui)])
		elif Dati.VILLAGGIO.has(l):
			if not occ.is_empty() or (n < 4 and villaggio_pieni >= 2):
				continue
			if l == "capanna":
				if lib >= 2 and int(g["lav"]) < 10:
					out.append([l, 2, 2])
			else:
				out.append([l, 1, 1])
		elif l.begins_with("carta"):
			if occ.is_empty() and int(S["fila"][int(l.substr(5))]) >= 0:
				out.append([l, 1, 1])
		elif l.begins_with("edif"):
			var k := int(l.substr(4))
			if occ.is_empty() and k < S["pile"].size() and not S["pile"][k].is_empty():
				out.append([l, 1, 1])
	if out.is_empty():
		out.append(["caccia", lib, lib])   # tutto occupato: il resto va a caccia
	return out

## Elenco [luogo, minimo, massimo] per chi deve piazzare (per l'interfaccia).
func posti() -> Array:
	var a = S["attesa"]
	if a == null or a["tipo"] != "piazza":
		return []
	return _posti_piazza(int(a["g"]))

func azioni() -> Array:
	var a = S["attesa"]
	var out: Array = []
	if a == null:
		return out
	var gi := int(a.get("g", 0))
	match str(a["tipo"]):
		"piazza":
			for p in _posti_piazza(gi):
				for k in range(int(p[1]), int(p[2]) + 1):
					out.append({"t": "piazza", "l": p[0], "n": k})
		"attiva":
			for l in S["G"][gi]["messi"]:
				out.append({"t": "attiva", "l": l})
		"attrezzi":
			var disp: Array = a["disp"]
			for mask in (1 << disp.size()):
				var u: Array = []
				for b in disp.size():
					if mask & (1 << b):
						u.append(disp[b])
				out.append({"t": "attrezzi", "u": u})
		"carta":
			for p in _combina(S["G"][gi], int(a["costo"])):
				out.append({"t": "paga", "p": p})
			out.append({"t": "lascia"})
		"edif":
			for p in pagamenti_edificio(S["G"][gi], int(a["id"])):
				out.append({"t": "paga", "p": p})
			out.append({"t": "lascia"})
		"dado":
			var visti := {}
			for v in a["dadi"]:
				if not visti.has(v):
					visti[v] = true
					out.append({"t": "dado", "v": v})
		"cibo":
			for p in _combina(S["G"][gi], int(a["manca"])):
				out.append({"t": "paga", "p": p})
			out.append({"t": "fame"})
	if str(a["tipo"]) in ["attiva", "carta", "edif", "cibo"] and int(S["G"][gi]["jolly"]) > 0:
		for i in 4:
			for j in range(i, 4):
				out.append({"t": "jolly", "r": Dati.RIS[i] + Dati.RIS[j]})
	return out

func lecita(m: Dictionary) -> bool:
	var j := JSON.stringify(_interi(m.duplicate(true)))
	for a in azioni():
		if JSON.stringify(a) == j:
			return true
	return false

# ------------------------------------------------------------------ mosse
func fai(m: Dictionary) -> bool:
	if not lecita(m):
		return false
	m = _interi(m.duplicate(true))
	var a: Dictionary = S["attesa"]
	var gi := int(a.get("g", 0))
	var g: Dictionary = S["G"][gi]
	# storia della partita, per poterla rivedere e studiare
	if not S.has("storia"):
		S["storia"] = []
	S["storia"].append([int(S["round"]), gi, str(a["tipo"]), m, [int(g["l"]), int(g["a"]), int(g["p"]), int(g["o"]), int(g["cibo"])]])
	S["attesa"] = null
	match str(m["t"]):
		"piazza":
			var l: String = m["l"]
			var n := int(m["n"])
			for k in n:
				S["occ"][l].append(gi)
			g["liberi"] = int(g["liberi"]) - n
			if not g["messi"].has(l):
				g["messi"].append(l)
			ev.append({"e": "piazza", "g": gi, "l": l, "n": n})
			_log("%s: %d a %s." % [g["nome"], n, Dati.LUOGHI[l]["nome"]])
			_prossimo_piazza()
		"attiva":
			_risolvi(gi, str(m["l"]))
		"attrezzi":
			var extra := 0
			for u in m["u"]:
				u = int(u)
				if u < 10:
					extra += int(g["attrezzi"][u])
					g["usati"][u] = true
				else:
					extra += int(a["unici"][u - 10])
					g["unici"].erase(int(a["unici"][u - 10]))
			_raccogli(gi, str(a["ris"]), int(a["somma"]) + extra, extra)
			if str(a["l"]) != "carta":
				_ritorna(gi, str(a["l"]))
		"paga":
			var p: String = m["p"]
			if a["tipo"] == "carta":
				_togli(g, p)
				_prendi_carta(gi, int(a["slot"]), p)
				_ritorna(gi, str(a["l"]))
			elif a["tipo"] == "edif":
				_togli(g, p)
				_prendi_edificio(gi, int(a["slot"]), Dati.punti_paga(conta(p)))
				_ritorna(gi, str(a["l"]))
			else:
				_togli(g, p)
				ev.append({"e": "cibo", "g": gi, "come": "risorse"})
				_log("%s sfama la tribù pagando %d risorse." % [g["nome"], p.length()])
				S["cibo_i"] = int(S["cibo_i"]) + 1
		"lascia":
			ev.append({"e": "lascia", "g": gi, "l": a["l"]})
			_log("%s rinuncia a %s." % [g["nome"], Dati.LUOGHI[a["l"]]["nome"]])
			_ritorna(gi, str(a["l"]))
		"dado":
			S["coda"]["dadi"].erase(int(m["v"]))
			_applica_dado(gi, int(m["v"]))
		"fame":
			_fame(gi)
			S["cibo_i"] = int(S["cibo_i"]) + 1
		"jolly":
			g["jolly"] = int(g["jolly"]) - 1
			for ch in str(m["r"]):
				g[ch] = int(g[ch]) + 1
			ev.append({"e": "preso", "g": gi, "ris": str(m["r"])})
			_log("%s usa la carta delle 2 risorse a scelta." % g["nome"])
			S["attesa"] = a
			# le opzioni di pagamento possono essere cambiate: resta la stessa decisione
			return true
	_continua()
	return true

func _prossimo_piazza() -> void:
	var n: int = S["n"]
	for k in range(1, n + 1):
		var i: int = (int(S["turno"]) + k) % n
		if int(S["G"][i]["liberi"]) > 0:
			S["turno"] = i
			S["attesa"] = {"tipo": "piazza", "g": i}
			return
	S["fase"] = "azioni"
	S["turno"] = S["primo"]
	S["azioni_fatti"] = 0
	ev.append({"e": "fase", "f": "azioni"})

func _ritorna(gi: int, l: String) -> void:
	var occ: Array = S["occ"][l]
	while occ.has(gi):
		occ.erase(gi)
	S["G"][gi]["messi"].erase(l)
	ev.append({"e": "torna", "g": gi, "l": l})

func _attrezzi_liberi(g: Dictionary) -> Array:
	var d: Array = []
	for k in g["attrezzi"].size():
		if not g["usati"][k]:
			d.append(k)
	for k in g["unici"].size():
		d.append(10 + k)
	return d

func _tira_per(gi: int, l: String, ris: String, n: int) -> void:
	var g: Dictionary = S["G"][gi]
	var dadi: Array = []
	var somma := 0
	for k in n:
		var d := _dado()
		dadi.append(d)
		somma += d
	ev.append({"e": "dadi", "g": gi, "l": l, "d": dadi, "ris": ris})
	var disp := _attrezzi_liberi(g)
	# se nemmeno tutti gli attrezzi insieme cambiano il raccolto, non si chiede nulla
	var massimo := 0
	for u in disp:
		massimo += int(g["attrezzi"][u]) if u < 10 else int(g["unici"][u - 10])
	var val := int(Dati.VALORE[ris])
	if disp.is_empty() or automa(gi) or int((somma + massimo) / val) == int(somma / val):
		_raccogli(gi, ris, somma, 0)
		if l != "carta":
			_ritorna(gi, l)
	else:
		S["attesa"] = {"tipo": "attrezzi", "g": gi, "l": l, "ris": ris, "dadi": dadi, "somma": somma, "disp": disp, "unici": g["unici"].duplicate()}

func _raccogli(gi: int, ris: String, somma: int, extra: int) -> void:
	var g: Dictionary = S["G"][gi]
	var n := int(somma / int(Dati.VALORE[ris]))
	if automa(gi):
		if ris != "cibo":
			g["pv"] = int(g["pv"]) + n * int(Dati.VALORE[ris])
		return
	g[ris] = int(g[ris]) + n
	ev.append({"e": "raccolto", "g": gi, "ris": ris, "n": n, "somma": somma, "extra": extra})
	_log("%s ottiene %d %s (totale %d%s)." % [g["nome"], n, Dati.NOME_RIS[ris], somma, (", di cui %d di attrezzi" % extra) if extra > 0 else ""])

func _piu_attrezzo(gi: int) -> void:
	var g: Dictionary = S["G"][gi]
	var a: Array = g["attrezzi"]
	if a.size() < 3:
		a.append(1)
		g["usati"].append(false)
	else:
		var m := 0
		for k in 3:
			if int(a[k]) < int(a[m]):
				m = k
		if int(a[m]) < 4:
			a[m] = int(a[m]) + 1
	ev.append({"e": "attrezzo", "g": gi})

func _piu_campo(gi: int) -> void:
	var g: Dictionary = S["G"][gi]
	g["campo"] = mini(10, int(g["campo"]) + 1)
	ev.append({"e": "campo", "g": gi})

func _risolvi(gi: int, l: String) -> void:
	var g: Dictionary = S["G"][gi]
	var n := quanti(l, gi)
	ev.append({"e": "attiva", "g": gi, "l": l, "n": n})
	if l == "caccia" or Dati.RACCOLTA.has(l):
		if automa(gi):
			_ritorna(gi, l)
		else:
			_tira_per(gi, l, str(Dati.LUOGHI[l]["ris"]), n)
	elif l == "attrezzi":
		_piu_attrezzo(gi)
		_log("%s riceve un attrezzo." % g["nome"])
		_ritorna(gi, l)
	elif l == "campo":
		_piu_campo(gi)
		_log("%s migliora il campo: cibo %d a ogni round." % [g["nome"], g["campo"]])
		_ritorna(gi, l)
	elif l == "capanna":
		g["lav"] = mini(10, int(g["lav"]) + 1)
		ev.append({"e": "nato", "g": gi})
		_log("%s ha un nuovo lavoratore: ora sono %d." % [g["nome"], g["lav"]])
		_ritorna(gi, l)
	elif l.begins_with("carta"):
		var slot := int(l.substr(5))
		if automa(gi):
			_prendi_carta(gi, slot, "")
			_ritorna(gi, l)
		elif tot_ris(g) + 2 * int(g["jolly"]) >= costo_carta(slot):
			S["attesa"] = {"tipo": "carta", "g": gi, "l": l, "slot": slot, "id": S["fila"][slot], "costo": costo_carta(slot)}
		else:
			ev.append({"e": "lascia", "g": gi, "l": l})
			_log("%s non può pagare la carta." % g["nome"])
			_ritorna(gi, l)
	elif l.begins_with("edif"):
		var slot := int(l.substr(4))
		var id: int = S["pile"][slot].back()
		if automa(gi):
			_prendi_edificio(gi, slot, int(S["automa_pv"]))
			_ritorna(gi, l)
		elif not (str(Dati.EDIFICI[id][2]) in ["var", "17"]) and not pagamenti_edificio(g, id).is_empty():
			# costo fisso e risorse giuste: la capanna si prende senza chiedere niente
			var p: String = pagamenti_edificio(g, id)[0]
			_togli(g, p)
			_prendi_edificio(gi, slot, Dati.punti_paga(conta(p)))
			_ritorna(gi, l)
		elif not pagamenti_edificio(g, id).is_empty() or int(g["jolly"]) > 0:
			S["attesa"] = {"tipo": "edif", "g": gi, "l": l, "slot": slot, "id": id}
		else:
			ev.append({"e": "lascia", "g": gi, "l": l})
			_log("%s non può pagare la capanna." % g["nome"])
			_ritorna(gi, l)

func _prendi_edificio(gi: int, slot: int, pv: int) -> void:
	var g: Dictionary = S["G"][gi]
	var id: int = S["pile"][slot].pop_back()
	g["edifici"].append(id)
	g["pv"] = int(g["pv"]) + pv
	ev.append({"e": "edif", "g": gi, "id": id, "slot": slot, "pv": pv})
	_log("%s costruisce una capanna: %d punti." % [g["nome"], pv])

func _prendi_carta(gi: int, slot: int, pagato: String) -> void:
	var g: Dictionary = S["G"][gi]
	var id: int = S["fila"][slot]
	S["fila"][slot] = -1
	g["carte"].append(id)
	ev.append({"e": "carta", "g": gi, "id": id, "slot": slot})
	_log("%s prende una carta Civiltà." % g["nome"])
	var su: Array = Dati.CARTE[id]["su"]
	var bot := automa(gi)
	match str(su[0]):
		"cibo":
			if bot: g["pv"] = int(g["pv"]) + int(su[1])
			else: g["cibo"] = int(g["cibo"]) + int(su[1])
		"ris":
			if bot: g["pv"] = int(g["pv"]) + int(su[2]) * int(Dati.VALORE[su[1]])
			else: g[su[1]] = int(g[su[1]]) + int(su[2])
		"pv":
			g["pv"] = int(g["pv"]) + int(su[1])
		"attrezzo":
			_piu_attrezzo(gi)
		"campo":
			_piu_campo(gi)
		"carta":
			if not S["mazzo"].is_empty():
				g["carte"].append(S["mazzo"].pop_back())
				_log("%s pesca una carta Civiltà coperta." % g["nome"])
		"unico":
			if bot: g["pv"] = int(g["pv"]) + int(su[1])
			else: g["unici"].append(int(su[1]))
		"jolly":
			if bot: g["pv"] = int(g["pv"]) + 4
			else: g["jolly"] = int(g["jolly"]) + 1
		"lancio":
			_tira_per(gi, "carta", str(su[1]), 2)
		"dadi":
			var dadi: Array = []
			for k in S["n"]:
				dadi.append(_dado())
			var ordine: Array = []
			for k in S["n"]:
				ordine.append((gi + k) % int(S["n"]))
			S["coda"] = {"dadi": dadi, "ordine": ordine}
			ev.append({"e": "dadi_carta", "g": gi, "d": dadi.duplicate()})
			_log("%s tira i dadi della carta: %s." % [g["nome"], ", ".join(dadi.map(func(x): return str(x)))])

func _applica_dado(gi: int, v: int) -> void:
	var g: Dictionary = S["G"][gi]
	var f: String = FACCE_DADO[v - 1]
	ev.append({"e": "dado", "g": gi, "v": v})
	if f == "attrezzo":
		_piu_attrezzo(gi)
		_log("%s sceglie il dado %d: un attrezzo." % [g["nome"], v])
	elif f == "campo":
		_piu_campo(gi)
		_log("%s sceglie il dado %d: +1 al campo." % [g["nome"], v])
	elif automa(gi):
		g["pv"] = int(g["pv"]) + int(Dati.VALORE[f])
		_log("%s prende il dado %d: %d punti." % [g["nome"], v, Dati.VALORE[f]])
	else:
		g[f] = int(g[f]) + 1
		_log("%s sceglie il dado %d: 1 %s." % [g["nome"], v, Dati.NOME_RIS[f]])

func _fame(gi: int) -> void:
	var g: Dictionary = S["G"][gi]
	g["pv"] = int(g["pv"]) - int(S["fame"])
	g["fami"] = int(g["fami"]) + 1
	ev.append({"e": "cibo", "g": gi, "come": "fame"})
	_log("%s non sfama la tribù: perde %d punti." % [g["nome"], S["fame"]])

# ------------------------------------------------------------------ avanzamento
func _continua() -> void:
	var guardia := 0
	while S["attesa"] == null and guardia < 500:
		guardia += 1
		if S["coda"] != null:
			var c: Dictionary = S["coda"]
			if c["ordine"].is_empty():
				S["coda"] = null
				continue
			var gi: int = c["ordine"].pop_front()
			if automa(gi) or c["dadi"].size() == 1:
				var v: int = c["dadi"].max()
				c["dadi"].erase(v)
				_applica_dado(gi, v)
			else:
				S["attesa"] = {"tipo": "dado", "g": gi, "dadi": c["dadi"]}
			continue
		match str(S["fase"]):
			"piazza":
				return
			"azioni":
				var gi: int = S["turno"]
				var messi: Array = S["G"][gi]["messi"]
				if messi.is_empty():
					S["azioni_fatti"] = int(S["azioni_fatti"]) + 1
					if int(S["azioni_fatti"]) >= int(S["n"]):
						S["fase"] = "cibo"
						S["cibo_i"] = 0
						ev.append({"e": "fase", "f": "cibo"})
					else:
						S["turno"] = (gi + 1) % int(S["n"])
				elif automa(gi) or messi.size() == 1:
					_risolvi(gi, _ordinati(messi)[0])
				else:
					S["attesa"] = {"tipo": "attiva", "g": gi}
			"cibo":
				var k := int(S["cibo_i"])
				if k >= int(S["n"]):
					_fine_round()
					continue
				var gi: int = (int(S["primo"]) + k) % int(S["n"])
				_sfama(gi)
			"fine":
				return

func _ordinati(messi: Array) -> Array:
	var o: Array = []
	for l in Dati.ORDINE_LUOGHI:
		if messi.has(l):
			o.append(l)
	return o

func _sfama(gi: int) -> void:
	var g: Dictionary = S["G"][gi]
	if automa(gi):
		S["cibo_i"] = int(S["cibo_i"]) + 1
		return
	if not S.get("cibo_dato", false):
		g["cibo"] = int(g["cibo"]) + int(g["campo"])
	S["cibo_dato"] = false
	var serve := int(g["lav"])
	if int(g["cibo"]) >= serve:
		g["cibo"] = int(g["cibo"]) - serve
		ev.append({"e": "cibo", "g": gi, "come": "ok"})
		S["cibo_i"] = int(S["cibo_i"]) + 1
		return
	var manca := serve - int(g["cibo"])
	if tot_ris(g) + 2 * int(g["jolly"]) < manca:
		g["cibo"] = 0
		_fame(gi)
		S["cibo_i"] = int(S["cibo_i"]) + 1
		return
	g["cibo"] = 0
	S["attesa"] = {"tipo": "cibo", "g": gi, "manca": manca}

func _fine_round() -> void:
	for p in S["pile"]:
		if p.is_empty():
			_fine("Una pila di capanne è finita.")
			return
	var resto: Array = []
	for c in S["fila"]:
		if int(c) >= 0:
			resto.append(c)
	while resto.size() < 4 and not S["mazzo"].is_empty():
		resto.append(S["mazzo"].pop_back())
	if resto.size() < 4:
		while resto.size() < 4:
			resto.append(-1)
		S["fila"] = resto
		_fine("Le carte Civiltà non bastano più.")
		return
	S["fila"] = resto
	S["primo"] = (int(S["primo"]) + 1) % int(S["n"])
	S["round"] = int(S["round"]) + 1
	_inizio_round()

# ------------------------------------------------------------------ fine e punteggi
func punteggio(gi: int) -> Dictionary:
	var g: Dictionary = S["G"][gi]
	var verdi := {}
	var molt := {"sciamano": 0, "attrezzi": 0, "contadino": 0, "costruttore": 0}
	for id in g["carte"]:
		var c: Dictionary = Dati.CARTE[int(id)]
		if c.has("v"):
			verdi[c["v"]] = int(verdi.get(c["v"], 0)) + 1
		else:
			molt[c["m"][0]] += int(c["m"][1])
	var serie1 := verdi.size()
	var serie2 := 0
	for k in verdi:
		if int(verdi[k]) > 1:
			serie2 += 1
	var d := {"percorso": int(g["pv"]), "risorse": tot_ris(g) + 2 * int(g["jolly"]), "verdi": serie1 * serie1 + serie2 * serie2,
		"sciamani": molt["sciamano"] * int(g["lav"]), "attrezzi": molt["attrezzi"] * somma_attrezzi(g),
		"contadini": molt["contadino"] * int(g["campo"]), "costruttori": molt["costruttore"] * g["edifici"].size(),
		"n_verdi": serie1, "molt": molt}
	if automa(gi):
		d["risorse"] = 0
	d["totale"] = d["percorso"] + d["risorse"] + d["verdi"] + d["sciamani"] + d["attrezzi"] + d["contadini"] + d["costruttori"]
	d["spareggio"] = int(g["campo"]) + somma_attrezzi(g) + int(g["lav"])
	return d

func _fine(motivo: String) -> void:
	S["fase"] = "fine"
	var cl: Array = []
	for i in S["n"]:
		var p := punteggio(i)
		p["g"] = i
		p["nome"] = S["G"][i]["nome"]
		cl.append(p)
	cl.sort_custom(func(a, b): return a["totale"] > b["totale"] if a["totale"] != b["totale"] else a["spareggio"] > b["spareggio"])
	S["attesa"] = {"tipo": "fine", "classifica": cl, "motivo": motivo}
	ev.append({"e": "fine"})
	_log("Fine della partita. %s Vince %s con %d punti." % [motivo, cl[0]["nome"], cl[0]["totale"]])

# ------------------------------------------------------------------ Automa
## La mossa dell'Automa (solo piazzamento): segue la griglia e la carta pescata.
func mossa_automa() -> Dictionary:
	var a: Dictionary = S["attesa"]
	var gi := int(a["g"])
	var g: Dictionary = S["G"][gi]
	var b: Dictionary = S["bot"]
	if b["nuovo"]:
		if b["mazzo"].is_empty():
			for k in range(1, 11):
				b["mazzo"].append([k, -1])
				b["mazzo"].append([k, 1])
			_mescola(b["mazzo"])
		var c: Array = b["mazzo"].pop_back()
		b["col"] = int(c[0])
		b["dir"] = int(c[1])
		b["nuovo"] = false
		ev.append({"e": "bot_carta", "n": b["col"], "dir": b["dir"]})
	else:
		b["col"] = _giro(int(b["col"]) + int(b["dir"]))
	var lecite := azioni()
	for passo in 10:
		var m := _da_cella(Dati.cella_automa(int(g["liberi"]), int(b["col"])))
		for x in lecite:
			if x["l"] == m["l"] and int(x["n"]) == int(m["n"]):
				return x
		b["col"] = _giro(int(b["col"]) + int(b["dir"]))
	return {"t": "piazza", "l": "caccia", "n": int(g["liberi"])} if not g["messi"].has("caccia") else lecite[0]

func _giro(c: int) -> int:
	return ((c - 1) % 10 + 10) % 10 + 1

func _da_cella(c: String) -> Dictionary:
	var k := int(c.substr(1)) if c.length() > 1 else 1
	match c[0]:
		"C": return {"l": "caccia", "n": k}
		"L": return {"l": "foresta", "n": k}
		"A": return {"l": "argilla", "n": k}
		"P": return {"l": "cava", "n": k}
		"O": return {"l": "fiume", "n": k}
		"T": return {"l": "attrezzi", "n": 1}
		"F": return {"l": "campo", "n": 1}
		"H": return {"l": "capanna", "n": 2}
		"E": return {"l": "edif%d" % (k - 1), "n": 1}
	return {"l": "carta%d" % (k - 1), "n": 1}
