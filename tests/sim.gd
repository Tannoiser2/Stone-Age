extends SceneTree
## Partite automatiche complete: controlla che le regole non si blocchino e stampa i punteggi.
## Uso: godot --headless --path . -s tests/sim.gd -- [partite]

func _init() -> void:
	var arg := OS.get_cmdline_user_args()
	var quante := int(arg[0]) if arg.size() > 0 else 40
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var errori := 0
	var somme := {}
	for p in quante:
		var esp := OS.get_environment("ESP") != ""
		var sb := OS.get_environment("SB") != ""
		var caso := OS.get_environment("CASO") != ""
		var n := (2 + p % 4) if esp else (2 + p % 3)
		var gg: Array = []
		for i in n:
			gg.append({"nome": "G%d" % i, "tipo": "ia"})
		var solo := p % 5 == 4
		if solo:
			gg = [{"nome": "Tu", "tipo": "ia"}, {"nome": "Automa", "tipo": "automa"}]
			n = 2
		var m := Motore.new()
		m.nuova({"giocatori": gg, "seme": 1000 + p, "esp": esp, "sb": sb})
		var mosse := 0
		while m.S["attesa"] != null and m.S["attesa"]["tipo"] != "fine" and mosse < 6000:
			var az := m.azioni()
			if az.is_empty():
				print("ERRORE nessuna mossa: ", m.S["attesa"])
				errori += 1
				break
			var a: Dictionary = IA.scegli(m, rng) if (p % 4 != 3 and not caso) else (m.mossa_automa() if (m.automa(int(m.S["attesa"].get("g", 0))) and m.S["attesa"]["tipo"] == "piazza") else _a_caso(az, rng))
			if not m.fai(a):
				print("ERRORE mossa rifiutata: ", a, " ", m.S["attesa"])
				errori += 1
				break
			mosse += 1
			# salvataggio e ripresa a metà partita: lo stato deve restare uguale
			if mosse % 97 == 0:
				var j := m.salva()
				var m2 := Motore.new()
				m2.carica(j)
				if m2.salva() != j:
					print("ERRORE salvataggio diverso")
					errori += 1
				m = m2
			_controlla(m)
		if m.S["attesa"] == null or m.S["attesa"]["tipo"] != "fine":
			print("ERRORE partita %d non finita dopo %d mosse: %s" % [p, mosse, m.S["attesa"]])
			errori += 1
			continue
		var cl: Array = m.S["attesa"]["classifica"]
		var t := []
		for c in cl:
			t.append("%s %d" % [c["nome"], c["totale"]])
		print("partita %2d (%d gioc.%s) round %2d mosse %4d: %s" % [p, n, " solo" if solo else "", m.S["round"], mosse, ", ".join(t)])
	print("ERRORI: %d" % errori)
	quit(1 if errori > 0 else 0)

func _a_caso(az: Array, rng: RandomNumberGenerator) -> Dictionary:
	var buone := az.filter(func(x): return not (x["t"] in ["lascia", "fame", "jolly"]))
	if buone.is_empty():
		return az[rng.randi() % az.size()]
	return buone[rng.randi() % buone.size()]

func _controlla(m: Motore) -> void:
	for g in m.S["G"]:
		for r in ["l", "a", "p", "o", "cibo", "liberi", "d"]:
			assert(int(g[r]) >= 0, "valore negativo")
		assert(int(g["lav"]) <= 10 and int(g["campo"]) <= 10 and int(g["scambio"]) <= 10)
		for v in g["attrezzi"]:
			assert(int(v) <= 4)
	for l in Dati.RACCOLTA:
		assert(m.S["occ"][l].size() <= 7)
