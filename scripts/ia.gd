class_name IA
extends RefCounted
## Avversario artificiale: sceglie fra le mosse lecite con i criteri dei giocatori esperti:
## campo e attrezzi presto e nuovi lavoratori solo quando il cibo regge; capanne e carte contano uguale;
## i moltiplicatori si scelgono in base a ciò che la tribù ha già (attrezzi, campo, capanne, lavoratori) e le carte verdi a serie;
## una capanna si prenota anche se manca qualcosa, mandando il resto della tribù a raccogliere proprio quello che manca;
## le risorse che servono per una capanna prenotata non si spendono per le carte;
## guarda anche gli altri: un posto che farebbe molto comodo a un avversario (soprattutto a chi è in testa) vale di più,
## fino a occuparlo solo per toglierglielo, e la pila di capanne che chiude la partita si svuota solo se si è davanti.

## Regolazioni usate nei test per provare stili diversi (in partita restano a zero).
static var PROVA_CAPANNE := 0.0
static var PROVA_CARTE := 0.0
## Parti spente: «domani» (raccogliere per la capanna del round dopo) e «primo» (rimandare i posti del villaggio)
## nelle prove su 600 partite peggioravano il gioco; restano per i test.
static var SPENTI: String = OS.get_environment("SPENTI") if OS.get_environment("SPENTI") != "" else "domani,primo"
static var PROVA_ATTREZZI := 0.0
static var PROVA_CAMPO := 0.0
## Peso in più del campo: provato su 270 partite (+0,6 vince 159 a 111). Si cambia nei test con K_CAMPO.
static var K_CAMPO: float = float(OS.get_environment("K_CAMPO")) if OS.get_environment("K_CAMPO") != "" else 0.6
## Quanto costa ogni cacciatore oltre il cibo che serve, e quanto vale in più il campo per ogni cibo che manca a ogni round.
static var K_OLTRE: float = float(OS.get_environment("K_OLTRE")) if OS.get_environment("K_OLTRE") != "" else 1.5
static var K_FAME: float = float(OS.get_environment("K_FAME")) if OS.get_environment("K_FAME") != "" else 0.0
## Quanto vale in più un nuovo lavoratore per ogni bocca che il campo e le scorte sfamano già senza cacciare.
static var K_AVANZO: float = float(OS.get_environment("K_AVANZO")) if OS.get_environment("K_AVANZO") != "" else 4.0
static var K_CAPANNA: float = float(OS.get_environment("K_CAPANNA")) if OS.get_environment("K_CAPANNA") != "" else 0.0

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
			# prima le raccolte; poi le capanne già pagabili (così le carte non mangiano le loro risorse), poi le carte, poi il resto
			var ordine := ["campo", "attrezzi", "capanna", "caccia", "foresta", "argilla", "cava", "fiume"]
			for l in g["messi"]:
				if str(l).begins_with("edif") and not ordine.has(l) and not m.pagamenti_edificio(g, int(m.S["pile"][int(str(l).substr(4))].back())).is_empty():
					ordine.append(l)
			ordine.append_array(["bott24", "bott26", "bott27", "commerciante", "carta0", "carta1", "carta2", "carta3", "carta4", "edif0", "edif1", "edif2", "edif3", "edif4"])
			for l in ordine:
				for x in az:
					if x["t"] == "attiva" and x["l"] == l:
						return x
		"attrezzi":
			return _attrezzi(m, a, g, az)
		"carta":
			if int(a["slot"]) == 4:
				return _paga_quinta(m, g, az)
			return _con_scambio(m, g, az, _paga_carta(m, g, az))
		"edif":
			return _con_scambio(m, g, az, _paga_piu(m, az))
		"monili":
			return _monili(m, g, a, az)
		"dado":
			var pref := [6, 5, 4, 3, 2, 1]
			if str(m.S["coda"].get("tab", "")) == "esp" if m.S["coda"] != null else false:
				# lavoratore, carta, risorsa a scelta, scambi, denti, cibo
				pref = [6, 4, 3, 5, 2, 1] if int(g["lav"]) < 10 else [4, 3, 5, 2, 1, 6]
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

## Se non si può pagare, uno scambio che lo renda possibile (quello che cede le cose meno preziose).
static func _con_scambio(m: Motore, g: Dictionary, az: Array, scelta: Dictionary) -> Dictionary:
	if scelta.get("t", "") == "paga":
		return scelta
	var best := {}
	var bv := 1e9
	var a: Dictionary = m.S["attesa"]
	for x in az:
		if x["t"] != "scambia":
			continue
		var c := Motore._copia_ris(g)
		Motore.applica_scambio(c, x["dai"], x["prendi"])
		var ok := false
		if a["tipo"] == "carta":
			ok = int(c["l"]) + int(c["a"]) + int(c["p"]) + int(c["o"]) >= int(a["costo"])
		else:
			ok = not m.pagamenti_edificio(c, int(a["id"])).is_empty()
		if ok:
			var costo := 0.0
			for ch in str(x["dai"]):
				costo += 1.0 if ch == "d" else float(Dati.VALORE[ch])
			if costo < bv:
				bv = costo
				best = x
	return best if not best.is_empty() else scelta

## La quinta carta (3 denti): con 6 denti e una carta che vale, si pesca anche quella coperta.
static func _paga_quinta(m: Motore, g: Dictionary, az: Array) -> Dictionary:
	var tre := {}
	for x in az:
		if x["t"] == "paga":
			if str(x["p"]).length() == 6 and (int(g["d"]) >= 8 or int(m.S["mazzo"].size()) < 8):
				return x
			if str(x["p"]).length() == 3:
				tre = x
	if not tre.is_empty():
		return tre
	return _con_scambio(m, g, az, {"t": "lascia"}) if az.any(func(x): return x["t"] == "scambia") else _lascia(az)

static func _lascia(az: Array) -> Dictionary:
	for x in az:
		if x["t"] == "lascia":
			return x
	return az[0]

## Caccia con l'espansione: il cibo che serve a sfamare la tribù, il resto in denti se servono.
static func _monili(m: Motore, g: Dictionary, a: Dictionary, az: Array) -> Dictionary:
	var n := int(a["n"])
	var serve := maxi(0, int(g["lav"]) - int(g["campo"]))
	var avanza := int(g["cibo"]) - serve - 1
	# i denti servono per la quinta carta, per le capanne dei denti e per pagare negli scambi
	var voglio := 3
	for p in m.S["pile"]:
		if not p.is_empty():
			var e: Array = Dati.EDIFICI[int(p.back())]
			if str(e[2]) == "denti":
				voglio = maxi(voglio, 4)
			elif "d" in str(e[2]):
				voglio = maxi(voglio, 1)
	if m.S["fila"].size() > 4 and int(m.S["fila"][4]) >= 0:
		voglio = maxi(voglio, 3)
	var k := clampi(mini(avanza, maxi(0, voglio + 1 - int(g["d"]))), 0, n)
	for x in az:
		if x["t"] == "denti" and int(x["k"]) == k:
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

## Costo fisso della tessera in cima a una pila (vuoto se è a risorse libere).
static func _costo_pila(m: Motore, slot: int) -> Dictionary:
	var e: Array = Dati.EDIFICI[int(m.S["pile"][slot].back())]
	if str(e[2]) in ["var", "17", "denti"]:
		return {}
	return Dati.costo_fisso(e)

## Risorse da tenere da parte per le capanne a costo fisso già prenotate in questo round.
static func _riservate(m: Motore, g: Dictionary) -> Dictionary:
	var r := {"l": 0, "a": 0, "p": 0, "o": 0, "d": 0}
	for l in g["messi"]:
		if str(l).begins_with("edif"):
			var c := _costo_pila(m, int(str(l).substr(4)))
			for k in c:
				r[k] += int(c[k])
	return r

## Paga la carta con le risorse meno preziose, senza toccare quelle che servono per una capanna prenotata.
static func _paga_carta(m: Motore, g: Dictionary, az: Array) -> Dictionary:
	# si riservano solo le risorse delle capanne prenotate che oggi si possono davvero pagare
	var ris := {"l": 0, "a": 0, "p": 0, "o": 0, "d": 0}
	var tengo := g.duplicate()
	for l in g["messi"]:
		if str(l).begins_with("edif"):
			var cf := _costo_pila(m, int(str(l).substr(4)))
			var basta := not cf.is_empty()
			for k in cf:
				if int(tengo[k]) < int(cf[k]):
					basta = false
			if basta:
				for k in cf:
					ris[k] += int(cf[k])
					tengo[k] = int(tengo[k]) - int(cf[k])
	var avanti := stima_round(m)
	var vale := _valore_carta(m, g, int(m.S["attesa"]["id"]), avanti)
	var multa := 20.0 if vale < 12.0 else 2.0       # una carta da molti punti vale più della capanna
	var best := {}
	var bv := 9999.0
	for x in az:
		if x["t"] == "paga":
			var c := Motore.conta(x["p"])
			var v := float(Dati.punti_paga(c))
			for k in c:
				var libere := int(g[k]) - int(ris[k])
				if int(c[k]) > maxi(0, libere):
					v += (int(c[k]) - maxi(0, libere)) * multa
			if v < bv:
				bv = v
				best = x
	# piuttosto che perdere la capanna si rinuncia alla carta
	if best.is_empty() or bv >= 20.0:
		for x in az:
			if x["t"] == "lascia":
				return x
	return best

static func _paga_piu(m: Motore, az: Array) -> Dictionary:
	var best := {}
	var bv := -1
	var id := int(m.S["attesa"]["id"])
	for x in az:
		if x["t"] == "paga":
			var v := m.punti_edificio(id, x["p"])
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
	var val := int(a.get("div", 0)) if int(a.get("div", 0)) > 0 else int(Dati.VALORE[a["ris"]])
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

## Round che restano, più o meno: il mazzo delle carte Civiltà e la pila di capanne più bassa.
static func stima_round(m: Motore) -> float:
	var avanti: float = m.S["mazzo"].size() / 3.0 + 1.0
	for p in m.S["pile"]:
		avanti = minf(avanti, p.size() * 1.6 + 1.0)
	return avanti

static func _piazza(m: Motore, gi: int, az: Array, rng: RandomNumberGenerator) -> Dictionary:
	var g: Dictionary = m.S["G"][gi]
	var S: Dictionary = m.S
	var lib := int(g["liberi"])
	var tot := m.tot_ris(g)
	var bisogno := int(g["lav"]) - int(g["campo"]) - int(g["cibo"])    # cibo che manca a fine round
	if g["messi"].has("caccia"):
		bisogno = 0
	var servono := clampi(int(ceil(bisogno * 2.0 / 3.5)), 0, lib)
	var avanti := stima_round(m)
	var in_raccolta := 0
	for l in Dati.RACCOLTA:
		in_raccolta += m.quanti(l, gi)
	var ris := _riservate(m, g)
	var libere_tot := 0
	for k in ris:
		libere_tot += maxi(0, int(g[k]) - int(ris[k]))
	# cosa manca per le capanne già prenotate: lì vanno i raccoglitori
	var manca := {"l": 0, "a": 0, "p": 0, "o": 0, "d": 0}
	for k in ris:
		manca[k] = maxi(0, int(ris[k]) - int(g[k]))
	var luogo_di := {"l": "foresta", "a": "argilla", "p": "cava", "o": "fiume", "d": "caccia"}
	for k in manca:
		if g["messi"].has(luogo_di[k]):
			manca[k] = 0
	# nel round dopo sceglierò prima degli altri (o quasi): preparo oggi le risorse per la capanna migliore
	var domani := {"l": 0, "a": 0, "p": 0, "o": 0, "d": 0}
	if pos_prossimo(m, gi) <= (0 if int(S["n"]) <= 3 else 1) and S["mazzo"].size() > 4 and not "domani" in SPENTI:
		var migliore := -1.0
		for slot in S["pile"].size():
			if S["pile"][slot].is_empty() or not S["occ"].get("edif%d" % slot, []).is_empty():
				continue
			var cf := _costo_pila(m, slot)
			if cf.is_empty():
				continue
			var mancano_d := 0
			for k in cf:
				mancano_d += maxi(0, int(cf[k]) + int(ris[k]) - int(g[k]))
			var id_d := int(S["pile"][slot].back())
			var pt := float(m.punti_edificio(id_d, str(Dati.EDIFICI[id_d][2])))
			if mancano_d >= 1 and mancano_d <= 4 and pt > migliore:
				migliore = pt
				for k in domani:
					domani[k] = maxi(0, int(cf.get(k, 0)) + int(ris[k]) - int(g[k]))
	var molt: Dictionary = m.punteggio(gi)["molt"]
	var rit := ritardo_sviluppo(m, g, avanti) if not "svil" in SPENTI else {"lav": 0.0, "campo": 0.0, "attrezzi": 0.0}
	var primo_dopo := pos_prossimo(m, gi) == 0 and not "primo" in SPENTI
	# gli attrezzi ancora da usare in questo round si sommano al tiro: con molti attrezzi si raccoglie molto di più
	var attr_liberi := 0
	for u in g["attrezzi"].size():
		if u >= g["usati"].size() or not bool(g["usati"][u]):
			attr_liberi += int(g["attrezzi"][u])
	var val := {}
	var singoli_buoni := 0
	for x in az:
		var l: String = x["l"]
		if val.has(l):
			continue
		var v := -99.0
		if l == "campo":
			v = ((1.7 + K_CAMPO) * avanti if int(g["campo"]) < 8 else 1.0) + (int(molt["contadino"]) if int(g["campo"]) < 10 else 0) + float(rit["campo"]) * 1.6 + PROVA_CAMPO
			# con più bocche da sfamare il campo rende di più
			if int(g["lav"]) - int(g["campo"]) >= 5:
				v += 2.0
			# ogni livello di campo risparmia cacciatori in tutti i round che restano
			if int(g["campo"]) < 10:
				v += K_FAME * clampf(float(int(g["lav"]) - int(g["campo"])) / 3.0, 0.0, 2.0) * minf(avanti, 6.0) / 3.0
		elif l == "attrezzi":
			v = (1.1 * avanti + 1.0 if m.somma_attrezzi(g) < 10 else 1.0) + (int(molt["attrezzi"]) if m.somma_attrezzi(g) < 12 else 0) + PROVA_ATTREZZI * (1.0 if m.somma_attrezzi(g) < 12 else 0.0) + float(rit["attrezzi"]) * 0.9
		elif l == "capanna":
			# nuovi lavoratori quando il cibo regge: prima un po' di campo, come consigliano i giocatori esperti
			var regge: bool = int(g["cibo"]) + int(g["campo"]) * 2 >= int(g["lav"]) - 2 and (int(g["campo"]) >= 1 or int(g["cibo"]) >= 10)
			v = (1.5 * avanti - 4.0 if regge else 0.5) + (int(molt["sciamano"]) if int(g["lav"]) < 10 and (regge or avanti < 3.0) else 0)
			# una tribù rimasta piccola non cresce più: il cibo che manca si recupera con la caccia e il campo
			if int(g["lav"]) < 10:
				v += float(rit["lav"]) * (2.2 if regge else 1.4)
			if int(g["lav"]) < 10:
				v += K_CAPANNA
				# il campo e le scorte sfamano più lavoratori di quelli che ci sono: un lavoratore in più non costa cibo
				var avanzo: float = int(g["campo"]) + float(int(g["cibo"])) / maxf(avanti, 1.0) - int(g["lav"])
				if avanzo >= 1.0 and avanti >= 2.0:
					v += K_AVANZO * minf(avanzo, 3.0)
			if lib < 2:
				v = -99.0
		elif l == "carta4":
			# la quinta carta si paga con 3 denti
			v = (_valore_carta(m, g, int(S["fila"][4]), avanti) - 3.0 + PROVA_CARTE) if int(g["d"]) >= 3 else -5.0
		elif l.begins_with("carta"):
			var costo := int(l.substr(5)) + 1
			var pagabile := libere_tot + in_raccolta + (lib - 1 - servono) * 0.9 >= costo
			var id_c := int(S["fila"][costo - 1])
			v = (_valore_carta(m, g, id_c, avanti) - costo * _peso_risorsa(avanti) + PROVA_CARTE - _attesa_carta(m, gi, id_c, costo, avanti)) if pagabile else -5.0
		elif l == "commerciante":
			# due denti e due caselle sulla lastra: scambi migliori e punti per i commercianti
			var sc := int(g["scambio"])
			var passi := mini(2, 10 - sc)
			v = 2.0 + passi * (float(molt["commerciante"]) + 0.4 * minf(avanti, 5.0) / 5.0) + (2.5 if sc < 4 else (1.0 if sc < 9 else 0.0)) - 1.5
		elif l.begins_with("edif"):
			var slot := int(l.substr(4))
			var fretta := 3.0 if avanti < 3.5 else 0.0          # verso la fine i punti sicuri valgono di più
			var cf := _costo_pila(m, slot)
			if not cf.is_empty():
				# costo fisso: quante risorse mancano, tolte quelle già impegnate per altre capanne
				var mancano := 0
				var lavoratori := 0.0
				var raggiungibile := true
				for k in cf:
					var d := maxi(0, int(cf[k]) + int(ris[k]) - int(g[k]))
					mancano += d
					if d > 0:
						lavoratori += maxf(1.0, ceil((d * float(Dati.VALORE.get(k, 2)) - attr_liberi * 0.7) / 3.5 + 1.0))
						# il luogo deve essere ancora libero per me
						var presente := false
						for y in az:
							if y["l"] == luogo_di[k]:
								presente = true
						if not presente and not g["messi"].has(luogo_di[k]):
							raggiungibile = false
						if g["messi"].has(luogo_di[k]):
							lavoratori -= maxf(1.0, ceil((d * float(Dati.VALORE.get(k, 2)) - attr_liberi * 0.7) / 3.5 + 1.0))     # ci sono già andato
				var id_e := int(S["pile"][slot].back())
				var punti := m.punti_edificio(id_e, str(Dati.EDIFICI[id_e][2])) + _bonus_edificio(id_e, avanti)
				if S["pile"][slot].size() <= 2:
					# questa pila sta per finire e chiude la partita: conviene solo a chi è davanti
					var miei := int(m.punteggio(gi)["totale"])
					var altri := -9999
					for i in int(S["n"]):
						if i != gi:
							altri = maxi(altri, int(m.punteggio(i)["totale"]))
					fretta += 4.0 if miei >= altri else -4.0
				if mancano == 0:
					v = (punti - 3) * 1.0 + 5.0 + fretta
				elif raggiungibile and mancano <= 2 + int(attr_liberi / 4) and lavoratori + 1 <= lib - 1 - servono:
					v = (punti - 3) * 0.75 + 1.0 + fretta - lavoratori * 0.8
			else:
				var id_v := int(S["pile"][slot].back())
				var pg := m.pagamenti_edificio(g, id_v)
				if not pg.is_empty():
					var mx := 0
					for p in pg:
						mx = maxi(mx, m.punti_edificio(id_v, p) + int(_bonus_edificio(id_v, avanti)) - p.length())
					# le tessere a risorse libere rendono solo se pagate bene: meglio aspettare di avere pietra e oro
					v = mx * 0.9 + 3.0 + fretta if (mx >= 12 or avanti < 4.0) else mx * 0.5
		if l.begins_with("edif") and v > -99.0:
			v += int(molt["costruttore"]) + 1.5 + PROVA_CAPANNE      # ogni capanna vale anche per i costruttori
		if primo_dopo and l in ["campo", "attrezzi"] and v > 0.0 and int(S["n"]) >= 3:
			v -= 1.5          # nel round dopo comincio io: questo posto lo posso prendere allora
		if l != "caccia" and not Dati.RACCOLTA.has(l):
			# quanto farebbe comodo quel posto a un avversario: toglierglielo vale una parte del suo guadagno
			var danno := _valore_per_avversari(m, gi, l, avanti)
			if danno > 0.0:
				v = (v + danno * 0.4) if v > -99.0 else (danno * 0.55 - 5.0)     # anche solo per bloccare, se ne vale un lavoratore
			val[l] = maxf(v, -12.0)
			if v > 4.0:
				singoli_buoni += 1
	# quanti ne posso mettere al massimo in ogni luogo, e quali luoghi mi servono davvero
	var massimo := {}
	for x in az:
		massimo[x["l"]] = maxi(int(massimo.get(x["l"], 0)), int(x["n"]))
	var best: Dictionary = az[0]
	var bv := -1e9
	for x in az:
		var l: String = x["l"]
		var n := int(x["n"])
		var v := 0.0
		# niente lavoratori avanzati mandati a vuoto: se dopo questo non resta un altro posto utile, qui vanno tutti quelli che ci stanno
		var altri_utili := 0
		for l2 in massimo:
			if l2 != l and (not val.has(l2) or float(val[l2]) > 0.0):
				altri_utili += 1
		if not val.has(l) and altri_utili == 0 and n < mini(lib, int(massimo[l])):
			v -= 10.0
		if val.has(l):
			v += float(val[l]) + 5.0      # i posti singoli vanno presi prima che li prenda un altro
		elif l == "caccia":
			if bisogno > 0:
				v += minf(n, servono) * 5.0 - maxf(0, n - servono) * K_OLTRE + (3.0 if lib - n <= singoli_buoni else 0.0)
			else:
				v += n * 1.2 - 1.0
			if n == lib and singoli_buoni == 0:
				v += 0.5
		elif l.begins_with("bott"):
			# bottega: legno a 2 e oro a 5, solo per chi la possiede
			var rb: String = Dati.BOTTEGHE[l][1]
			v += (n * 3.5 + attr_liberi * 0.4) / (5.0 if rb == "o" else 2.0) * (5.0 if rb == "o" else 3.2) - 1.0
			if int(manca[rb]) > 0:
				v += 8.0
		else:
			var r: String = Dati.LUOGHI[l]["ris"]
			var resa := float((n * 3.5 + attr_liberi * 0.6) / float(Dati.VALORE[r]))
			var peso := {"l": 3.2, "a": 3.9, "p": 4.6, "o": 5.0}
			v += resa * float(peso[r]) - (1.5 if n == 1 and int(Dati.VALORE[r]) >= 5 else 0.0)
			if r == "l" and tot < 3:
				v += 2.0
			if tot >= 9:
				v *= 0.6
			# le risorse per la capanna che prenderò per primo nel round dopo
			if int(domani[r]) > 0 and int(manca[r]) == 0:
				v += 4.0 + minf(float(domani[r]), float(n)) * 1.2
			# raccogliere quello che manca per una capanna prenotata viene prima di tutto
			if int(manca[r]) > 0:
				var giusti := maxi(1, int(ceil((int(manca[r]) * float(Dati.VALORE[r]) - attr_liberi * 0.7) / 3.5 + 1.0)))
				v += 14.0 - absf(n - giusti) * 3.0 if n >= giusti else 6.0 + n
			var tenere := singoli_buoni + servono
			if lib - n < tenere:
				v -= (tenere - (lib - n)) * 5.0
		v += rng.randf() * 0.6
		if v > bv:
			bv = v
			best = x
	return best

## Il guadagno più alto che un avversario (con lavoratori ancora da piazzare) avrebbe da quel posto.
## Chi è in testa conta di più: è lui che va fermato.
static func _valore_per_avversari(m: Motore, gi: int, l: String, avanti: float) -> float:
	var S: Dictionary = m.S
	var capo := -1
	var pmax := -9999
	for i in int(S["n"]):
		var t := int(m.punteggio(i)["totale"])
		if t > pmax:
			pmax = t
			capo = i
	var best := 0.0
	for i in int(S["n"]):
		if i == gi:
			continue
		var o: Dictionary = S["G"][i]
		if int(o["liberi"]) <= 0 or o["tipo"] == "automa":
			continue
		var v := 0.0
		if l.begins_with("edif"):
			var slot := int(l.substr(4))
			var pg := m.pagamenti_edificio(o, int(S["pile"][slot].back()))
			for p in pg:
				v = maxf(v, float(Dati.punti_paga(Motore.conta(p)) - p.length()))
			# chi è in testa di molto: anche se oggi non la può pagare, con i lavoratori liberi e gli attrezzi raccoglie quello che manca
			var cf := _costo_pila(m, slot)
			if v <= 0.0 and not cf.is_empty() and int(o["liberi"]) >= 3 and i == capo and pmax - int(m.punteggio(gi)["totale"]) >= 12:
				var manca := 0
				for k in cf:
					manca += maxi(0, int(cf[k]) - int(o[k]))
				if manca <= 1 + int(m.somma_attrezzi(o) / 5):
					v = Dati.punti_paga(cf) * 0.6
		elif l.begins_with("carta"):
			var costo := int(l.substr(5)) + 1
			if m.tot_ris(o) >= costo:
				v = _valore_carta(m, o, int(S["fila"][costo - 1]), avanti) - costo * _peso_risorsa(avanti)
		elif l == "campo":
			v = 1.2 * avanti if int(o["campo"]) < 8 else 0.0
		elif l == "attrezzi":
			v = 0.8 * avanti if m.somma_attrezzi(o) < 10 else 0.0
		elif l == "capanna":
			v = 1.0 * avanti - 4.0 if int(o["liberi"]) >= 2 and int(o["lav"]) < 10 else 0.0
		if i == capo:
			v *= 1.35 + clampf((pmax - int(m.punteggio(gi)["totale"])) / 60.0, 0.0, 0.6)
		best = maxf(best, v)
	return best

## Quanto varranno a fine partita le quattro cose che i moltiplicatori contano: lavoratori, attrezzi, campo, capanne.
## Quanto valgono in punti gli effetti delle tessere speciali dell'espansione e di Spielbox.
static func _bonus_edificio(id: int, avanti: float) -> float:
	var sp: Dictionary = Dati.EDIF_SPECIALI.get(id, {})
	match str(sp.get("eff", "")):
		"carta": return 5.0
		"dadi": return 4.0
		"lav": return 1.2 * avanti
		"attrezzo": return 1.0 * avanti
		"campo": return 1.6 * avanti
		"prod_l", "prod_a", "prod_p": return 1.0 * avanti * (1.5 if sp["eff"] != "prod_l" else 1.0)
		"bott_l", "bott_o": return 1.5 * avanti
	return 0.0

static func _finale(m: Motore, g: Dictionary, avanti: float) -> Dictionary:
	var r := maxf(0.0, avanti - 1.0)
	return {"commerciante": minf(10.0, int(g.get("scambio", 0)) + r * 0.5),
		"sciamano": minf(10.0, int(g["lav"]) + r * 0.35),
		"attrezzi": minf(12.0, m.somma_attrezzi(g) + r * 0.6),
		"contadino": minf(10.0, int(g["campo"]) + r * 0.4),
		"costruttore": g["edifici"].size() + r * 0.75}

## Quanto vale una risorsa spesa: a fine partita ogni risorsa vale un punto, all'inizio vale molto di più.
## Posizione nel giro del round successivo (0 = primo): il primo giocatore passa a sinistra a ogni round.
static func pos_prossimo(m: Motore, gi: int) -> int:
	var n := int(m.S["n"])
	return (gi - (int(m.S["primo"]) + 1) + n * 2) % n

## Chi può portarmi via una cosa prima che io la prenda: chi ha ancora lavoratori in questo round
## o chi nel round dopo piazza prima di me.
static func minaccia(m: Motore, gi: int, i: int) -> bool:
	if i == gi or m.automa(i):
		return false
	return int(m.S["G"][i]["liberi"]) > 0 or pos_prossimo(m, i) < pos_prossimo(m, gi)

## Lo sviluppo che serve per arrivare a fine partita con una tribù forte:
## lavoratori, campo e attrezzi in base ai round già giocati e a quelli che restano.
static func ritardo_sviluppo(m: Motore, g: Dictionary, avanti: float) -> Dictionary:
	var r := float(m.S["round"])
	var lav_vuoti := clampf(5.0 + r * 0.75, 5.0, 9.0)
	var campo_voluto := clampf(r * 0.8, 0.0, 7.0)
	var attr_voluti := clampf(r * 0.9, 0.0, 8.0)
	var utile := clampf((avanti - 2.0) / 3.0, 0.0, 1.0)        # negli ultimi round non conviene più investire
	# interviene solo quando la tribù è rimasta davvero indietro (sotto 7 lavoratori dopo il terzo round)
	var lav := maxf(0.0, lav_vuoti - int(g["lav"])) if int(g["lav"]) <= 6 and r >= 3.0 else 0.0
	return {"lav": lav * utile, "campo": 0.0, "attrezzi": 0.0}

## Le carte care scendono di prezzo nei round seguenti: se agli altri non interessano molto, conviene aspettare.
## Restituisce quanto vale l'attesa (da togliere al valore della carta presa adesso).
static func _attesa_carta(m: Motore, gi: int, id: int, costo: int, avanti: float) -> float:
	if costo < 3 or avanti < 2.2:
		return 0.0
	# contano solo gli avversari che arrivano alla carta prima di me
	var interesse := 0.0
	for i in m.S["n"]:
		if (minaccia(m, gi, i) if not "attesa" in SPENTI else (i != gi and not m.automa(i))):
			interesse = maxf(interesse, _valore_carta(m, m.S["G"][i], id, avanti))
	var resta := clampf(1.0 - (interesse - 4.0) / 10.0, 0.15, 0.9)
	if pos_prossimo(m, gi) == 0 and not "attesa" in SPENTI:
		resta = maxf(resta, 0.6)          # sarò il primo: se resta sul tavolo è mia, e costerà meno
	return _peso_risorsa(avanti) * (costo - 2) * resta

static func _peso_risorsa(avanti: float) -> float:
	return lerpf(1.2, 2.6, clampf((avanti - 1.0) / 2.0, 0.0, 1.0))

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
		"dadi2": v = 4.0
		"ris2": v = 8.0
		"jolly1": v = 4.0
		"scambio": v = 2.0 + 0.5 * minf(avanti, 6.0)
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
		var base := _finale(m, g, avanti)
		v += int(mm[1]) * float(base[mm[0]])
		# chi ha già figure di quel tipo continuerà a far crescere quella cosa: specializzarsi rende
		for x in g["carte"]:
			var cx: Dictionary = Dati.CARTE[int(x)]
			if cx.has("m") and cx["m"][0] == mm[0]:
				v += 0.8
	return v
