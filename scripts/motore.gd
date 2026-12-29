class_name Motore
extends RefCounted
## Regole di Stone Age (gioco base, 2-4 giocatori), espansione «Alla Meta con Stile» (fino a 5, denti e anelli,
## commerciante, lastra degli scambi, quinta carta, nuove carte e capanne), tessere Spielbox e Automa per il solitario.
## Lo stato S è tutto serializzabile in JSON; ogni decisione è in S["attesa"], le mosse lecite in azioni().

var S: Dictionary = {}
var ev: Array = []          # eventi dell'ultima mossa, per le animazioni
var rng := RandomNumberGenerator.new()

const FACCE_DADO := ["l", "a", "p", "o", "attrezzo", "campo"]

# ------------------------------------------------------------------ preparazione
func nuova(cfg: Dictionary) -> void:
	var gg: Array = cfg["giocatori"]
	var seme := int(cfg.get("seme", randi()))
	rng.seed = seme
	S = {"seme": seme, "n": gg.size(), "G": [], "occ": {}, "round": 1, "fase": "piazza", "attesa": null, "log": [],
		"fame": int(cfg.get("fame", 10)), "automa_pv": int(cfg.get("automa_pv", 15)), "coda": null, "ultimo": false, "cibo_i": 0,
		"esp": bool(cfg.get("esp", false)), "sb": bool(cfg.get("sb", false))}
	for i in gg.size():
		var g: Dictionary = gg[i]
		S["G"].append({"nome": g["nome"], "tipo": g.get("tipo", "umano"), "col": int(g.get("col", i)), "lav": 5, "liberi": 5, "cibo": 12,
			"l": 0, "a": 0, "p": 0, "o": 0, "campo": 0, "attrezzi": [], "usati": [], "unici": [], "carte": [], "edifici": [],
			"pv": 0, "jolly": 0, "messi": [], "fami": 0, "d": 1 if S["esp"] else 0, "scambio": 0, "scambiato": false, "jolly1": 0})
	for l in luoghi():
		S["occ"][l] = []
	var mazzo: Array = range(Dati.CARTE.size() if S["esp"] else Dati.CARTE_BASE)
	_mescola(mazzo)
	S["mazzo"] = mazzo
	S["fila"] = []
	for i in n_fila():
		S["fila"].append(S["mazzo"].pop_back())
	var tess: Array = []
	var tipi: Array = range(Dati.EDIFICI_BASE)
	if S["esp"]:
		tipi.append_array(Dati.EDIFICI_ESP)
	if S["sb"]:
		tipi.append_array(Dati.EDIFICI_SB)
	for i in tipi:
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

func esp() -> bool:
	return bool(S.get("esp", false))

## I luoghi del tabellone in ordine di risoluzione (con l'espansione: commerciante, quinta carta, botteghe).
func luoghi() -> Array:
	return Dati.ORDINE_ESP if esp() else Dati.ORDINE_LUOGHI

func n_fila() -> int:
	return 5 if esp() else 4

func villaggio() -> Array:
	return ["attrezzi", "capanna", "campo", "commerciante"] if esp() else Dati.VILLAGGIO

## Quanti posti del villaggio si possono occupare in un round.
func max_villaggio() -> int:
	var n: int = S["n"]
	if esp():
		return 4 if n >= 5 else (3 if n == 4 else 2)
	return 3 if n >= 4 else 2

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

## Risorse a scelta ancora da usare (carte jolly da 2 e da 1).
func jolly_ris(g: Dictionary) -> int:
	return 2 * int(g["jolly"]) + int(g.get("jolly1", 0))

func somma_attrezzi(g: Dictionary) -> int:
	var t := 0
	for v in g["attrezzi"]:
		t += int(v)
	return t

func quanti(l: String, gi: int) -> int:
	return S["occ"][l].count(gi)

func costo_carta(slot: int) -> int:
	return 3 if slot == 4 else slot + 1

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
	return {"l": p.count("l"), "a": p.count("a"), "p": p.count("p"), "o": p.count("o"), "d": p.count("d")}

func _togli(g: Dictionary, p: String) -> void:
	for ch in p:
		g[ch] = int(g[ch]) - 1

func pagamenti_edificio(g: Dictionary, id: int) -> Array:
	var e: Array = Dati.EDIFICI[id]
	if str(e[2]) == "denti":
		var o: Array = []
		for k in range(1, mini(4, int(g.get("d", 0))) + 1):
			o.append("d".repeat(k))
		return o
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
	if int(g.get("d", 0)) < int(c["d"]):
		return []
	return [str(e[2])]

## Punti di una capanna pagata così.
func punti_edificio(id: int, p: String) -> int:
	if str(Dati.EDIFICI[id][2]) == "denti":
		return 4 * p.length()
	if Dati.EDIF_SPECIALI.has(id):
		return int(Dati.EDIF_SPECIALI[id]["pv"])
	return Dati.punti_paga(conta(p))

# ------------------------------------------------------------------ scambi (espansione)
## Gli scambi possibili ora per chi deve pagare: una volta per round, alla casella della lastra.
func scambi(g: Dictionary) -> Array:
	var out: Array = []
	if not esp() or bool(g.get("scambiato", false)):
		return out
	var rp := Dati.rapporto_scambio(int(g.get("scambio", 0)))
	if rp[0] == 0:
		return out
	var tipi := ["l", "a", "p", "o", "d"]
	var dai: Array = _gruppi(tipi, int(rp[0])).filter(func(x): return _ha(g, x))
	var prendi: Array = _gruppi(tipi, int(rp[1]))
	for x in dai:
		for y in prendi:
			if rp[0] == rp[1] and x == y:
				continue
			out.append({"t": "scambia", "dai": x, "prendi": y})
	return out

static func _gruppi(tipi: Array, k: int) -> Array:
	var o: Array = []
	if k == 1:
		for t in tipi:
			o.append(t)
	else:
		for i in tipi.size():
			for j in range(i, tipi.size()):
				o.append(tipi[i] + tipi[j])
	return o

static func _ha(g: Dictionary, x: String) -> bool:
	for ch in ["l", "a", "p", "o", "d"]:
		if x.count(ch) > int(g.get(ch, 0)):
			return false
	return true

static func _copia_ris(g: Dictionary) -> Dictionary:
	return {"l": int(g["l"]), "a": int(g["a"]), "p": int(g["p"]), "o": int(g["o"]), "d": int(g.get("d", 0)), "jolly": int(g["jolly"]), "jolly1": int(g.get("jolly1", 0))}

static func applica_scambio(g: Dictionary, dai: String, prendi: String) -> void:
	for ch in dai:
		g[ch] = int(g[ch]) - 1
	for ch in prendi:
		g[ch] = int(g[ch]) + 1

## Vero se c'è uno scambio dopo il quale verifica(risorse) è vero.
func _con_scambio(g: Dictionary, verifica: Callable) -> bool:
	for s in scambi(g):
		var c := _copia_ris(g)
		applica_scambio(c, s["dai"], s["prendi"])
		if verifica.call(c):
			return true
	return false

# ------------------------------------------------------------------ round
func _inizio_round() -> void:
	for i in S["n"]:
		var g: Dictionary = S["G"][i]
		g["liberi"] = g["lav"]
		g["messi"] = []
		g["usati"] = []
		g["scambiato"] = false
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
	var vill := villaggio()
	for v in vill:
		if not S["occ"][v].is_empty():
			villaggio_pieni += 1
	for l in luoghi():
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
		elif vill.has(l):
			if not occ.is_empty() or villaggio_pieni >= max_villaggio():
				continue
			if l == "capanna":
				if lib >= 2 and int(g["lav"]) < 10:
					out.append([l, 2, 2])
			elif l == "commerciante":
				if lib >= 2:
					out.append([l, 2, 2])
			else:
				out.append([l, 1, 1])
		elif l.begins_with("bott"):
			if occ.is_empty() and g["edifici"].has(int(Dati.BOTTEGHE[l][0])):
				out.append([l, 1, mini(lib, 3)])
		elif l.begins_with("carta"):
			var sl := int(l.substr(5))
			if occ.is_empty() and sl < S["fila"].size() and int(S["fila"][sl]) >= 0:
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
			var g: Dictionary = S["G"][gi]
			if int(a["slot"]) == 4:
				if int(g["d"]) >= 3:
					out.append({"t": "paga", "p": "ddd"})
				if int(g["d"]) >= 6 and not S["mazzo"].is_empty():
					out.append({"t": "paga", "p": "dddddd"})
			else:
				for p in _combina(g, int(a["costo"])):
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
		"monili":
			for k in range(0, int(a["n"]) + 1):
				out.append({"t": "denti", "k": k})
	if str(a["tipo"]) in ["attiva", "carta", "edif", "cibo"] and int(S["G"][gi]["jolly"]) > 0:
		for i in 4:
			for j in range(i, 4):
				out.append({"t": "jolly", "r": Dati.RIS[i] + Dati.RIS[j]})
	if str(a["tipo"]) in ["attiva", "carta", "edif", "cibo"] and int(S["G"][gi].get("jolly1", 0)) > 0:
		for r in Dati.RIS:
			out.append({"t": "jolly1", "r": r})
	if str(a["tipo"]) in ["carta", "edif"]:
		out.append_array(scambi(S["G"][gi]))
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
	S["storia"].append([int(S["round"]), gi, str(a["tipo"]), m, [int(g["l"]), int(g["a"]), int(g["p"]), int(g["o"]), int(g["cibo"]), int(g.get("d", 0))]])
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
			_raccogli(gi, str(a["ris"]), int(a["somma"]) + extra, extra, int(a.get("div", 0)))
			if str(a["l"]) != "carta":
				_ritorna(gi, str(a["l"]))
		"paga":
			var p: String = m["p"]
			if a["tipo"] == "carta":
				_togli(g, p)
				_prendi_carta(gi, int(a["slot"]), p)
				if int(a["slot"]) == 4 and p.length() == 6 and not S["mazzo"].is_empty():
					g["carte"].append(S["mazzo"].pop_back())
					ev.append({"e": "carta_extra", "g": gi})
					_log("%s paga altri 3 denti e pesca una carta Civiltà coperta." % g["nome"])
				_ritorna(gi, str(a["l"]))
			elif a["tipo"] == "edif":
				_togli(g, p)
				var id: int = S["pile"][int(a["slot"])].back()
				_prendi_edificio(gi, int(a["slot"]), punti_edificio(id, p))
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
			_applica_dado(gi, int(m["v"]), str(S["coda"].get("tab", "")))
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
		"jolly1":
			g["jolly1"] = int(g["jolly1"]) - 1
			g[str(m["r"])] = int(g[str(m["r"])]) + 1
			ev.append({"e": "preso", "g": gi, "ris": str(m["r"])})
			_log("%s usa la risorsa a scelta: 1 %s." % [g["nome"], Dati.NOME_RIS[str(m["r"])]])
			S["attesa"] = a
			return true
		"scambia":
			applica_scambio(g, str(m["dai"]), str(m["prendi"]))
			g["scambiato"] = true
			ev.append({"e": "scambiato", "g": gi, "dai": str(m["dai"]), "prendi": str(m["prendi"])})
			_log("%s scambia %s con %s." % [g["nome"], nomi_merce(str(m["dai"])), nomi_merce(str(m["prendi"]))])
			S["attesa"] = a
			return true
		"denti":
			var k := int(m["k"])
			g["cibo"] = int(g["cibo"]) - k
			g["d"] = int(g["d"]) + k
			if k > 0:
				ev.append({"e": "monili", "g": gi, "k": k})
				_log("%s tiene %d dent%s invece del cibo." % [g["nome"], k, "e" if k == 1 else "i"])
	_continua()
	return true

## «lla» -> «2 Legno, 1 Argilla»; d = denti.
static func nomi_merce(x: String) -> String:
	var parti: Array = []
	for ch in ["l", "a", "p", "o", "d"]:
		var k := x.count(ch)
		if k > 0:
			parti.append("%d %s" % [k, ("dent" + ("e" if k == 1 else "i")) if ch == "d" else Dati.NOME_RIS[ch]])
	return ", ".join(parti)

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
	# tessere Spielbox: segheria, fornace e fabbrica di pietre producono all'inizio della seconda fase
	for i in S["n"]:
		var g: Dictionary = S["G"][i]
		for id in g["edifici"]:
			var sp: Dictionary = Dati.EDIF_SPECIALI.get(int(id), {})
			if str(sp.get("eff", "")).begins_with("prod_") and not automa(i):
				var r := str(sp["eff"]).substr(5)
				g[r] = int(g[r]) + 1
				ev.append({"e": "prodotto", "g": i, "ris": r})
				_log("%s: %s produce 1 %s." % [g["nome"], sp["nome"], Dati.NOME_RIS[r]])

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

func _tira_per(gi: int, l: String, ris: String, n: int, div := 0) -> void:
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
	var val := div if div > 0 else int(Dati.VALORE[ris])
	if disp.is_empty() or automa(gi) or int((somma + massimo) / val) == int(somma / val):
		_raccogli(gi, ris, somma, 0, div)
		if l != "carta":
			_ritorna(gi, l)
	else:
		S["attesa"] = {"tipo": "attrezzi", "g": gi, "l": l, "ris": ris, "dadi": dadi, "somma": somma, "disp": disp, "unici": g["unici"].duplicate(), "div": div}

func _raccogli(gi: int, ris: String, somma: int, extra: int, div := 0) -> void:
	var g: Dictionary = S["G"][gi]
	var n := int(somma / (div if div > 0 else int(Dati.VALORE[ris])))
	if automa(gi):
		if ris != "cibo":
			g["pv"] = int(g["pv"]) + n * int(Dati.VALORE[ris])
		return
	g[ris] = int(g[ris]) + n
	ev.append({"e": "raccolto", "g": gi, "ris": ris, "n": n, "somma": somma, "extra": extra})
	_log("%s ottiene %d %s (totale %d%s)." % [g["nome"], n, Dati.NOME_RIS[ris], somma, (", di cui %d di attrezzi" % extra) if extra > 0 else ""])
	# espansione: nella zona di caccia si possono prendere denti al posto del cibo
	if ris == "cibo" and esp() and n > 0:
		S["attesa"] = {"tipo": "monili", "g": gi, "n": n}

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
	elif l.begins_with("bott"):
		var r: String = Dati.BOTTEGHE[l][1]
		_tira_per(gi, l, r, n, 5 if r == "o" else 2)
	elif l == "commerciante":
		g["scambio"] = mini(10, int(g["scambio"]) + 2)
		g["d"] = int(g["d"]) + 2
		ev.append({"e": "scambio", "g": gi, "n": 2})
		_log("%s va dal commerciante: 2 denti, casella %d sulla lastra degli scambi." % [g["nome"], g["scambio"]])
		_ritorna(gi, l)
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
		elif _puo_pagare_carta(g, slot):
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
		elif not (str(Dati.EDIFICI[id][2]) in ["var", "17", "denti"]) and not pagamenti_edificio(g, id).is_empty():
			# costo fisso e risorse giuste: la capanna si prende senza chiedere niente
			var p: String = pagamenti_edificio(g, id)[0]
			_togli(g, p)
			_prendi_edificio(gi, slot, punti_edificio(id, p))
			_ritorna(gi, l)
		elif not pagamenti_edificio(g, id).is_empty() or jolly_ris(g) > 0 or _con_scambio(g, func(c): return not pagamenti_edificio(c, id).is_empty()):
			S["attesa"] = {"tipo": "edif", "g": gi, "l": l, "slot": slot, "id": id}
		else:
			ev.append({"e": "lascia", "g": gi, "l": l})
			_log("%s non può pagare la capanna." % g["nome"])
			_ritorna(gi, l)

func _puo_pagare_carta(g: Dictionary, slot: int) -> bool:
	if slot == 4:
		return int(g["d"]) >= 3 or _con_scambio(g, func(c): return int(c["d"]) >= 3)
	var k := costo_carta(slot)
	return tot_ris(g) + jolly_ris(g) >= k or _con_scambio(g, func(c): return int(c["l"]) + int(c["a"]) + int(c["p"]) + int(c["o"]) + 2 * int(c["jolly"]) + int(c["jolly1"]) >= k)

func _prendi_edificio(gi: int, slot: int, pv: int) -> void:
	var g: Dictionary = S["G"][gi]
	var id: int = S["pile"][slot].pop_back()
	g["edifici"].append(id)
	g["pv"] = int(g["pv"]) + pv
	ev.append({"e": "edif", "g": gi, "id": id, "slot": slot, "pv": pv})
	_log("%s costruisce una capanna: %d punti." % [g["nome"], pv])
	if automa(gi):
		return
	var sp: Dictionary = Dati.EDIF_SPECIALI.get(id, {})
	match str(sp.get("eff", "")):
		"carta":
			if not S["mazzo"].is_empty():
				g["carte"].append(S["mazzo"].pop_back())
				ev.append({"e": "carta_extra", "g": gi})
				_log("%s pesca una carta Civiltà coperta." % g["nome"])
		"dadi":
			_dadi_premio(gi, "esp")
		"lav":
			g["lav"] = mini(10, int(g["lav"]) + 1)
			ev.append({"e": "nato", "g": gi})
			_log("%s ha un nuovo lavoratore: ora sono %d." % [g["nome"], g["lav"]])
		"attrezzo":
			_piu_attrezzo(gi)
		"campo":
			_piu_campo(gi)

## Un dado per giocatore: a turno, da chi l'ha tirato, ognuno ne sceglie uno (tab "esp": facce dell'espansione).
func _dadi_premio(gi: int, tab := "") -> void:
	var g: Dictionary = S["G"][gi]
	var dadi: Array = []
	for k in S["n"]:
		dadi.append(_dado())
	var ordine: Array = []
	for k in S["n"]:
		ordine.append((gi + k) % int(S["n"]))
	S["coda"] = {"dadi": dadi, "ordine": ordine, "tab": tab}
	ev.append({"e": "dadi_carta", "g": gi, "d": dadi.duplicate(), "tab": tab})
	_log("%s tira i dadi: %s." % [g["nome"], ", ".join(dadi.map(func(x): return str(x)))])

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
			_dadi_premio(gi)
		"dadi2":
			_dadi_premio(gi, "esp")
		"ris2":
			for ch in str(su[1]):
				if bot: g["pv"] = int(g["pv"]) + int(Dati.VALORE[ch])
				else: g[ch] = int(g[ch]) + 1
		"jolly1":
			if bot: g["pv"] = int(g["pv"]) + 2
			else: g["jolly1"] = int(g["jolly1"]) + 1
		"scambio":
			g["scambio"] = mini(10, int(g["scambio"]) + 1)
			g["d"] = int(g["d"]) + 2
			ev.append({"e": "scambio", "g": gi, "n": 1})

func _applica_dado(gi: int, v: int, tab := "") -> void:
	var g: Dictionary = S["G"][gi]
	if tab == "esp":
		_applica_dado_esp(gi, v)
		return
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

func _applica_dado_esp(gi: int, v: int) -> void:
	var g: Dictionary = S["G"][gi]
	var f: String = Dati.FACCE_ESP[v - 1]
	ev.append({"e": "dado", "g": gi, "v": v, "tab": "esp"})
	_log("%s sceglie il dado %d: %s." % [g["nome"], v, Dati.NOMI_FACCE_ESP[f]])
	if automa(gi):
		g["pv"] = int(g["pv"]) + 3
		return
	match f:
		"cibo2": g["cibo"] = int(g["cibo"]) + 2
		"denti2": g["d"] = int(g["d"]) + 2
		"jolly1": g["jolly1"] = int(g["jolly1"]) + 1
		"carta":
			if not S["mazzo"].is_empty():
				g["carte"].append(S["mazzo"].pop_back())
				ev.append({"e": "carta_extra", "g": gi})
		"scambio":
			g["scambio"] = mini(10, int(g["scambio"]) + 1)
			ev.append({"e": "scambio", "g": gi, "n": 1})
		"lav":
			g["lav"] = mini(10, int(g["lav"]) + 1)
			ev.append({"e": "nato", "g": gi})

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
				_applica_dado(gi, v, str(c.get("tab", "")))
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
	for l in luoghi():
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
	if tot_ris(g) + jolly_ris(g) < manca:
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
	var nf := n_fila()
	for c in S["fila"]:
		if int(c) >= 0:
			resto.append(c)
	while resto.size() < nf and not S["mazzo"].is_empty():
		resto.append(S["mazzo"].pop_back())
	if resto.size() < nf:
		while resto.size() < nf:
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
	var molt := {"sciamano": 0, "attrezzi": 0, "contadino": 0, "costruttore": 0, "commerciante": 0}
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
	var d := {"percorso": int(g["pv"]), "risorse": tot_ris(g) + jolly_ris(g), "verdi": serie1 * serie1 + serie2 * serie2,
		"commercianti": molt["commerciante"] * int(g.get("scambio", 0)),
		"sciamani": molt["sciamano"] * int(g["lav"]), "attrezzi": molt["attrezzi"] * somma_attrezzi(g),
		"contadini": molt["contadino"] * int(g["campo"]), "costruttori": molt["costruttore"] * g["edifici"].size(),
		"n_verdi": serie1, "molt": molt}
	if automa(gi):
		d["risorse"] = 0
	d["totale"] = d["percorso"] + d["risorse"] + d["verdi"] + d["sciamani"] + d["attrezzi"] + d["contadini"] + d["costruttori"] + d["commercianti"]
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
