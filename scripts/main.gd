extends Control
## Stone Age - schermata principale: menu, tavolo 3D/2D, pannelli dei giocatori, scelte, stanza online con i telefoni.

const CHIAVE := "stoneage_partita"
const LARG_LATO := 388.0
const ALT_SU := 74.0             # barra in alto: round, fasi, carte rimaste, comandi
const ALT_GIU := 176.0           # barra di stato in basso: racconto, tiro dei dadi, scelte
const FASI := {"piazza": "1. Piazzare i lavoratori", "azioni": "2. Usare i lavoratori", "cibo": "3. Sfamare la tribù", "fine": "Fine"}
const NOMI_BREVI := {"caccia": "Caccia", "foresta": "Foresta", "argilla": "Argilla", "cava": "Pietra", "fiume": "Oro", "attrezzi": "Attrezzi", "capanna": "Nuovo lavoratore", "campo": "Campo",
	"carta0": "Carta da 1", "carta1": "Carta da 2", "carta2": "Carta da 3", "carta3": "Carta da 4", "edif0": "Capanna 1", "edif1": "Capanna 2", "edif2": "Capanna 3", "edif3": "Capanna 4", "commerciante": "Commerciante", "carta4": "Quinta carta", "edif4": "Capanna 5", "bott24": "Bottega oro", "bott26": "Bottega legno", "bott27": "Bottega legno"}
const FASI_BREVI := {"piazza": "1. Piazzare", "azioni": "2. Usare", "cibo": "3. Sfamare", "fine": "Fine"}
const PREMI_DADO := ["1 Legno", "1 Argilla", "1 Pietra", "1 Oro", "1 attrezzo", "+1 cibo a round"]

var m: Motore = null
var rete: Rete
var tavolo: Tavolo
var strato_gioco: Control
var strato_menu: Control
var strato_dialogo: Control
var box_sx: VBoxContainer
var box_dx: VBoxContainer

var box_su: HBoxContainer
var box_azioni: HBoxContainer
var racc_dadi: UI.DadiRotolanti
var tiro: HBoxContainer                # il tiro di dadi nella barra di stato
var racc_somma: Label
var racc_freccia: Control
var racc_ris: HBoxContainer
var lab_messaggio: Label
var lab_avviso: Label
var scheda: PanelContainer            # carta o tessera da pagare, sopra la barra in basso
var modo := "locale"                  # locale | tv | ospite
var remoti := {}                      # posto -> uid
var lobby := {}                       # uid -> nome
var mio_uid := ""
var contatore := 0
var ultimo_n := -1
var codice_stanza := ""
var url_stanza := ""
var qr_dati := ""
var occupato := false
var remota_in_coda = null
var partita_id := 0
var veloce := false
var luogo_scelto := ""
var paga := {"l": 0, "a": 0, "p": 0, "o": 0}
var attrezzi_scelti: Array = []
var scelta_jolly := false
var avviso_fino := 0.0
var scelte := {"n": 3, "tipi": ["umano", "ia", "ia", "ia", "ia"], "diff": 15, "ia_tv": 0, "host_gioca": false, "due_d": false, "esp": false, "sb": false}
var scambio_dai := ""                  # scambio in corso: cosa si cede (vuoto = si sceglie ancora)
var scelta_scambio := false
var scelta_jolly1 := false
var rng := RandomNumberGenerator.new()
## Le mosse che si possono annullare: lo stato prima di ogni scelta fatta da un umano a questo schermo.
## Lo stato contiene anche il generatore dei dadi, quindi rifacendo la stessa mossa esce lo stesso tiro.
var annullabili: Array = []

func _ready() -> void:
	UI.prepara()
	theme = UI.tema()
	rng.randomize()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	tavolo = Tavolo.new()
	add_child(tavolo)
	tavolo.luogo_toccato.connect(_luogo)
	tavolo.mazzo_toccato.connect(func(g: int):
		if strato_gioco.visible and strato_dialogo.get_child_count() == 0:
			_villaggio(g))
	rete = Rete.new()
	add_child(rete)
	rete.evento.connect(_evento_rete)
	_costruisci_gioco()
	strato_menu = Control.new()
	strato_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	strato_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(strato_menu)
	strato_dialogo = Control.new()
	strato_dialogo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	strato_dialogo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(strato_dialogo)
	var p := rete.parametri()
	if str(p.get("s", "")).length() == 4:
		_menu_entra(str(p["s"]).to_upper())
	else:
		_menu()

func _unhandled_input(e: InputEvent) -> void:
	if strato_gioco.visible and strato_dialogo.get_child_count() == 0:
		tavolo.ingresso(e)

func _process(_d: float) -> void:
	pass

# ================================================================== struttura
func _costruisci_gioco() -> void:
	strato_gioco = Control.new()
	strato_gioco.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	strato_gioco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strato_gioco.visible = false
	add_child(strato_gioco)
	# barra in alto: round, fasi di gioco, carte rimaste e comandi
	var su := UI.pannello(UI.PANNELLO, UI.BORDO, 6)
	su.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	su.offset_bottom = ALT_SU
	strato_gioco.add_child(su)
	box_su = UI.riga(12)
	su.add_child(box_su)
	# barra di stato in basso: racconto e tiro dei dadi sopra, scelte del giocatore sotto
	var giu := UI.pannello(UI.PANNELLO, UI.BORDO, 6)
	giu.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	giu.offset_top = -ALT_GIU
	strato_gioco.add_child(giu)
	var righe := UI.colonna(4)
	giu.add_child(righe)
	var racconto := PanelContainer.new()
	racconto.add_theme_stylebox_override("panel", UI.lastra(Color(0.80, 0.70, 0.52), Color(0.2, 0.12, 0.05), 6, 0.2))
	racconto.custom_minimum_size.y = 84
	racconto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	righe.add_child(racconto)
	var rr := UI.riga(14)
	racconto.add_child(rr)
	lab_avviso = UI.testo("", 30, Color(0.2, 0.11, 0.04), true)
	lab_avviso.custom_minimum_size = Vector2(400, 40)
	lab_avviso.clip_text = true
	lab_avviso.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rr.add_child(lab_avviso)
	# il tiro: i dadi entrano da destra rotolando, poi il totale, la freccia e quello che si ottiene
	tiro = UI.riga(10)
	tiro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tiro.size_flags_stretch_ratio = 1.6
	tiro.visible = false
	rr.add_child(tiro)
	racc_dadi = UI.DadiRotolanti.new()
	racc_dadi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	racc_dadi.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tiro.add_child(racc_dadi)
	racc_somma = UI.testo("", 32, Color(0.2, 0.11, 0.04), true)
	racc_somma.custom_minimum_size.x = 70
	tiro.add_child(racc_somma)
	racc_freccia = UI.Icona.new()
	racc_freccia.tipo = "freccia"
	racc_freccia.custom_minimum_size = Vector2(60, 44)
	racc_freccia.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	racc_freccia.visible = false
	tiro.add_child(racc_freccia)
	racc_ris = UI.riga(3)
	racc_ris.custom_minimum_size.x = 10
	tiro.add_child(racc_ris)
	var bordo := Control.new()
	bordo.custom_minimum_size.x = 12
	tiro.add_child(bordo)
	var scelte_riga := UI.riga(14)
	scelte_riga.custom_minimum_size.y = 60
	righe.add_child(scelte_riga)
	lab_messaggio = UI.testo("", 26, UI.OCRA, true)
	lab_messaggio.custom_minimum_size = Vector2(560, 34)
	lab_messaggio.clip_text = true
	scelte_riga.add_child(lab_messaggio)
	box_azioni = UI.riga(8)
	box_azioni.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scelte_riga.add_child(box_azioni)
	# le plance dei giocatori ai lati del tabellone: due a sinistra, due a destra
	box_sx = UI.colonna(8)
	box_dx = UI.colonna(8)
	for lato in [[box_sx, Control.PRESET_LEFT_WIDE], [box_dx, Control.PRESET_RIGHT_WIDE]]:
		var b: VBoxContainer = lato[0]
		b.set_anchors_and_offsets_preset(lato[1])
		b.offset_top = ALT_SU + 8
		b.offset_bottom = -ALT_GIU - 8
		if lato[1] == Control.PRESET_LEFT_WIDE:
			b.offset_left = 6
			b.offset_right = LARG_LATO
		else:
			b.offset_right = -6
			b.offset_left = -LARG_LATO
		strato_gioco.add_child(b)
	# scheda della carta o della tessera
	scheda = UI.pannello(UI.PANNELLO, UI.OCRA, 14)
	scheda.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	scheda.grow_horizontal = Control.GROW_DIRECTION_BOTH
	scheda.grow_vertical = Control.GROW_DIRECTION_BEGIN
	scheda.offset_bottom = -ALT_GIU - 10
	scheda.visible = false
	strato_gioco.add_child(scheda)

## Il racconto nella barra di stato: cosa sta succedendo, a chiunque tocchi.
func avviso(t: String, _sec := 1.6, _dadi: Array = []) -> void:
	lab_avviso.text = t
	tiro.visible = false

## Il riquadro del tiro: i dadi entrano da destra e rotolano verso sinistra; fermi, compare il totale.
func mostra_tiro(titolo: String, dadi: Array, _col := Color.WHITE, somma := -1) -> float:
	lab_avviso.text = titolo
	scheda.visible = false
	tiro.visible = true
	racc_freccia.visible = false
	racc_somma.text = ""
	UI.svuota(racc_ris)
	racc_dadi.lancia(dadi, 50 if dadi.size() <= 7 else 40, 0.95 / (3.0 if veloce else 1.0))
	var id := racc_dadi.get_instance_id()
	var n_tiro := Time.get_ticks_msec()
	racc_dadi.set_meta("tiro", n_tiro)
	if somma >= 0:
		get_tree().create_timer(racc_dadi.tempo_totale()).timeout.connect(func():
			if is_instance_id_valid(id) and racc_dadi.get_meta("tiro", 0) == n_tiro and tiro.visible:
				racc_somma.text = "= %d" % somma)
	return racc_dadi.tempo_totale()

## Dopo il tiro: la freccia e le risorse ottenute, una per una.
func racconta_raccolto(ris: String, n: int, somma: int, extra: int) -> void:
	tiro.visible = true
	racc_freccia.visible = true
	racc_somma.text = "= %d" % somma
	UI.svuota(racc_ris)
	if extra > 0:
		lab_avviso.text += " (+%d di attrezzi)" % extra
	if n <= 0:
		lab_avviso.text += ": niente"
		racc_ris.add_child(UI.testo("niente", 30, Color(0.55, 0.12, 0.08), true))
		return
	lab_avviso.text += ": %d %s" % [n, Dati.NOME_RIS[ris]]
	if ris == "cibo":
		for v in Tavolo.tagli_cibo(n):
			racc_ris.add_child(UI.immagine("res://assets/img/gettoni/cibo%d.png" % v, Vector2(50, 50)))
	else:
		for k in mini(n, 8):
			var ic := UI.Icona.new()
			ic.tipo = ris
			ic.custom_minimum_size = Vector2(44, 44)
			racc_ris.add_child(ic)
	racc_ris.add_child(UI.testo(" %d %s" % [n, Dati.NOME_RIS[ris]], 30, Color(0.2, 0.11, 0.04), true))

func attendi(sec: float) -> void:
	if sec > 0.01:
		await get_tree().create_timer(sec / (3.0 if veloce else 1.0)).timeout

# ================================================================== menu
func _pagina_menu(titolo: String, larg := 900.0) -> VBoxContainer:
	UI.svuota(strato_menu)
	UI.svuota(strato_dialogo)
	strato_gioco.visible = false
	strato_menu.visible = true
	tavolo.fermo_camera = true
	tavolo.margini = Vector4(0, 0, 0, 0)
	tavolo.evidenzia([])
	if m == null:
		tavolo.dist = 30.0
		tavolo.incl = 0.62
		tavolo.bersaglio = Vector3(0, 0, 0.5)
		if tavolo.due_d:
			tavolo.imposta_2d(false)
	var velo := ColorRect.new()
	velo.color = Color(0.06, 0.04, 0.02, 0.55)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	strato_menu.add_child(velo)
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	strato_menu.add_child(centro)
	var p := UI.pannello(Color(0.18, 0.12, 0.07, 0.93), UI.OCRA, 26)
	p.custom_minimum_size.x = larg
	centro.add_child(p)
	var v := UI.colonna(12)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(v)
	var t := UI.testo(titolo, 72 if titolo == "Stone Age" else 46, UI.OCRA, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	return v

func _centra(n: Control) -> Control:
	n.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return n

func _menu() -> void:
	m = null
	annullabili.clear()
	partita_id += 1
	modo = "locale"
	var v := _pagina_menu("Stone Age", 760)
	var s := UI.testo("La tribù, la caccia, il villaggio", 26, UI.CREMA)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(s)
	if rete.carica(CHIAVE) != "":
		v.add_child(_centra(UI.bottone("Riprendi la partita", _riprendi, 520, 28, UI.VERDE.lightened(0.25))))
	v.add_child(_centra(UI.bottone("Solitario contro l'Automa", _menu_solitario, 520, 28)))
	v.add_child(_centra(UI.bottone("Partita su questo schermo", _menu_locale, 520, 28)))
	v.add_child(_centra(UI.bottone("Tavolo sulla TV con i telefoni", _menu_tv, 520, 28)))
	v.add_child(_centra(UI.bottone("Entra in una partita online", func(): _menu_entra(""), 520, 28)))
	v.add_child(_centra(UI.bottone("Regole in breve", func(): _regole(0), 520, 26, UI.CREMA)))

func _scelta(v: VBoxContainer, titolo: String, voci: Array, attuale, quando: Callable) -> void:
	var r := UI.riga(10)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	var l := UI.testo(titolo, 24)
	l.custom_minimum_size.x = 250
	r.add_child(l)
	for vo in voci:
		var b := UI.bottone(str(vo[0]), func(): quando.call(vo[1]), 150, 22, UI.OCRA if vo[1] == attuale else UI.GRIGIO)
		r.add_child(b)
	v.add_child(r)

func _menu_solitario() -> void:
	_ridisegna_menu = _menu_solitario
	var v := _pagina_menu("Solitario")
	v.add_child(UI.paragrafo("Tu contro l'Automa di Ricardo Norton, con le regole per due giocatori. L'Automa segue la sua griglia: non raccoglie risorse e non mangia, ma prende carte, capanne e attrezzi senza pagare.", 820, 22))
	_scelta(v, "Difficoltà", [["Facile", 10], ["Normale", 15], ["Difficile", 20]], scelte["diff"], func(x): scelte["diff"] = x; _menu_solitario())
	v.add_child(UI.paragrafo("Punti dell'Automa per ogni capanna: %d." % scelte["diff"], 820, 20, UI.GRIGIO))
	_vista_e_via(v, func(): _avvia({"giocatori": [{"nome": "Tu", "tipo": "umano", "col": 0}, {"nome": "Automa", "tipo": "automa", "col": 1}], "automa_pv": scelte["diff"], "seme": rng.randi()}, "locale"))

func _vista_e_via(v: VBoxContainer, via: Callable, attivo := true) -> void:
	_scelta(v, "Alla Meta con Stile", [["No", false], ["Sì", true]], scelte["esp"], func(x):
		scelte["esp"] = x
		if not x:
			scelte["n"] = mini(int(scelte["n"]), 4)
		_ridisegna_menu.call())
	_scelta(v, "Tessere Spielbox", [["No", false], ["Sì", true]], scelte["sb"], func(x): scelte["sb"] = x; _ridisegna_menu.call())
	_scelta(v, "Tavolo", [["3D", false], ["2D", true]], scelte["due_d"], func(x): scelte["due_d"] = x; _ridisegna_menu.call())
	var r := UI.riga(14)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_child(UI.bottone("Indietro", func(): rete.chiudi(); _menu(), 220, 26, UI.CREMA))
	var b := UI.bottone("Comincia", via, 340, 30)
	b.disabled = not attivo
	r.add_child(b)
	v.add_child(r)

var _ridisegna_menu: Callable = func(): pass

func _menu_locale() -> void:
	_ridisegna_menu = _menu_locale
	var v := _pagina_menu("Partita su questo schermo")
	var quanti := [["2", 2], ["3", 3], ["4", 4]]
	if scelte["esp"]:
		quanti.append(["5", 5])
	_scelta(v, "Giocatori", quanti, scelte["n"], func(x): scelte["n"] = x; _menu_locale())
	for i in int(scelte["n"]):
		var idx: int = i
		_scelta(v, "Tribù dei %s" % Dati.NOMI_COLORI[i], [["Persona", "umano"], ["IA", "ia"]], scelte["tipi"][i], func(x): scelte["tipi"][idx] = x; _menu_locale())
	v.add_child(UI.paragrafo("Le persone giocano a turno sullo stesso schermo; le tribù IA giocano da sole.", 820, 20, UI.GRIGIO))
	_vista_e_via(v, func():
		var gg: Array = []
		for i in int(scelte["n"]):
			gg.append({"nome": Dati.NOMI_COLORI[i], "tipo": scelte["tipi"][i], "col": i})
		_avvia({"giocatori": gg, "seme": rng.randi()}, "locale"))

func _menu_tv() -> void:
	lobby = {}
	codice_stanza = ""
	qr_dati = ""
	m = null
	if not rete.web:
		var v := _pagina_menu("Tavolo con i telefoni")
		v.add_child(UI.paragrafo("La stanza online funziona nella versione web del gioco, dal browser della TV, dell'iPad o del computer.", 820, 22))
		v.add_child(_centra(UI.bottone("Indietro", _menu, 220, 26, UI.CREMA)))
		return
	rete.avvia("")
	_lobby()

func _lobby() -> void:
	_ridisegna_menu = _lobby
	var v := _pagina_menu("Tavolo con i telefoni", 1100)
	if codice_stanza == "":
		v.add_child(UI.testo("Apro la stanza...", 26))
		v.add_child(_centra(UI.bottone("Indietro", func(): rete.chiudi(); _menu(), 220, 26, UI.CREMA)))
		return
	var r := UI.riga(30)
	v.add_child(r)
	var q := UI.QR.new()
	q.dati = qr_dati
	q.custom_minimum_size = Vector2(320, 320)
	r.add_child(q)
	var c := UI.colonna(6)
	r.add_child(c)
	c.add_child(UI.paragrafo("Inquadra il codice con il telefono: sul telefono hai la tua tribù e le tue scelte, il tabellone resta qui. Codice della stanza:", 660, 22))
	c.add_child(UI.testo(codice_stanza, 80, UI.OCRA, true))
	var nomi: Array = []
	for uid in lobby:
		nomi.append(str(lobby[uid]))
	c.add_child(UI.paragrafo("Entrati: %s" % (", ".join(nomi) if not nomi.is_empty() else "nessuno, per ora"), 660, 24, UI.OCRA))
	var umani: int = lobby.size() + (1 if scelte["host_gioca"] else 0)
	_scelta(v, "Gioco anch'io da qui", [["No", false], ["Sì", true]], scelte["host_gioca"], func(x): scelte["host_gioca"] = x; _lobby())
	var mx := 5 if scelte["esp"] else 4
	var voci: Array = []
	for k in range(0, mx):
		if umani + k <= mx:
			voci.append([str(k), k])
	scelte["ia_tv"] = mini(int(scelte["ia_tv"]), maxi(0, mx - umani))
	_scelta(v, "Tribù guidate dall'IA", voci, scelte["ia_tv"], func(x): scelte["ia_tv"] = x; _lobby())
	var tot: int = umani + int(scelte["ia_tv"])
	_vista_e_via(v, _avvia_tv, lobby.size() >= 1 and tot >= 2 and tot <= mx)

func _avvia_tv() -> void:
	var gg: Array = []
	remoti = {}
	if scelte["host_gioca"]:
		gg.append({"nome": "Tavolo", "tipo": "umano", "col": 0})
	for uid in lobby:
		remoti[gg.size()] = uid
		gg.append({"nome": str(lobby[uid]), "tipo": "umano", "col": gg.size()})
	for k in int(scelte["ia_tv"]):
		gg.append({"nome": "IA %s" % Dati.NOMI_COLORI[gg.size()], "tipo": "ia", "col": gg.size()})
	_avvia({"giocatori": gg, "seme": rng.randi()}, "tv")

func _menu_entra(codice: String) -> void:
	var v := _pagina_menu("Entra in una partita online")
	if not rete.web:
		v.add_child(UI.paragrafo("Per entrare in una stanza serve la versione web del gioco.", 820, 22))
		v.add_child(_centra(UI.bottone("Indietro", _menu, 220, 26, UI.CREMA)))
		return
	v.add_child(UI.paragrafo("Con il gioco completo vedi anche il tabellone. Chi vuole solo le proprie scelte usa il telefono con il codice QR.", 820, 22))
	var stato := UI.testo("Stanza: %s" % (codice if codice != "" else "da scrivere"), 30, UI.OCRA, true)
	stato.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(stato)
	v.add_child(_centra(UI.bottone("Scrivi il codice", func():
		var c := rete.chiedi("Codice della stanza (4 lettere)", codice).to_upper().strip_edges()
		_menu_entra(c.substr(0, 4)), 420, 26, UI.CREMA)))
	var r := UI.riga(14)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_child(UI.bottone("Indietro", func(): rete.chiudi(); _menu(), 220, 26, UI.CREMA))
	var b := UI.bottone("Entra", func():
		var nome := rete.chiedi("Il tuo nome", rete.carica("stoneage_nome")).strip_edges()
		if nome == "":
			return
		rete.salva("stoneage_nome", nome)
		modo = "ospite"
		ultimo_n = -1
		rete.entra(codice, nome)
		var w := _pagina_menu("Stanza %s" % codice)
		w.add_child(UI.paragrafo("Sei dentro. La partita comincia quando chi ospita preme Comincia.", 820, 24))
		w.add_child(_centra(UI.bottone("Esci", func(): rete.chiudi(); _menu(), 220, 26, UI.CREMA))), 340, 30)
	b.disabled = codice.length() != 4
	r.add_child(b)
	v.add_child(r)

const REGOLE := [
	["Il round", "Ogni round ha tre fasi.\n\n1. Piazzare: a turno ognuno mette uno o più lavoratori in UN luogo. Si continua finché tutti i lavoratori sono piazzati. Non si può tornare in un luogo dove si è già piazzato nello stesso round.\n\n2. Usare: cominciando dal primo giocatore, ognuno riprende tutti i suoi lavoratori nell'ordine che vuole e fa l'azione di ogni luogo.\n\n3. Sfamare: ogni tribù riceve il cibo del suo campo e paga 1 cibo per lavoratore. Chi non ne ha abbastanza paga la differenza in risorse, oppure perde 10 punti."],
	["I luoghi", "Caccia (senza limite), Foresta, Cava di argilla, Cava di pietra, Fiume (7 posti ciascuno): tira un dado per lavoratore e dividi il totale per 2 (cibo), 3 (legno), 4 (argilla), 5 (pietra), 6 (oro). Gli attrezzi si sommano al tiro, ognuno una volta per round.\n\nCampo (1): +1 cibo a ogni round. Fabbricante di attrezzi (1): un attrezzo in più. Capanna (2 lavoratori): un lavoratore in più dal prossimo round.\n\nCarte Civiltà (1): costano 1, 2, 3 o 4 risorse a scelta. Tessere Capanna (1): paga le risorse indicate e prendi i punti.\n\nIn 2 e 3 giocatori: solo due fra Campo, Attrezzi e Capanna si possono occupare in un round; in ogni luogo di raccolta (non la caccia) possono stare al massimo 1 tribù (in 2) o 2 tribù (in 3)."],
	["Carte e fine", "Ogni carta dà subito il premio in alto e a fine partita i punti in basso.\n\nCarte verdi: numero di culture diverse moltiplicato per se stesso (8 culture = 64 punti); i doppioni formano una seconda serie.\n\nCarte color sabbia: le figure disegnate moltiplicano i contadini per il livello del cibo, i fabbricanti per la somma degli attrezzi, i costruttori per le capanne costruite, gli sciamani per i lavoratori.\n\nLa partita finisce subito quando non ci sono più carte per riempire i 4 posti, oppure alla fine del round in cui una pila di capanne si esaurisce. Ogni risorsa rimasta vale 1 punto. In parità vince chi ha di più fra cibo a round, attrezzi e lavoratori."],
	["Alla Meta con Stile", "Espansione per 2-5 giocatori; tutto il resto resta come nel gioco base.\n\nMonili: denti e anelli (un anello vale 3 denti; qui si contano solo i denti). Non sono risorse né cibo e a fine partita non valgono punti. Ogni tribù comincia con 1 dente.\n\nCaccia: per ogni 2 del tiro prendi 1 cibo oppure 1 dente, come preferisci.\n\nCommerciante (2 lavoratori): 2 denti e due caselle avanti sulla lastra degli scambi.\n\nQuinta carta: si paga con 3 denti; con altri 3 denti peschi anche una carta coperta, che conta solo a fine partita.\n\nScambi, una volta per round mentre paghi una carta o una capanna: caselle 1-3 cedi 2 cose per 1, caselle 4-8 una per una, caselle 9-10 una per 2 (denti e risorse valgono uguale).\n\nIn 4 si possono occupare solo 3 fra Attrezzi, Campo, Capanna e Commerciante; in 2 e 3 solo 2. Le pile di capanne sono tante quanti i giocatori e la partita finisce anche quando non ci sono carte per i 5 posti."],
	["Nuove carte e capanne", "Carte verdi: la nona cultura è la Gioielleria (9 culture = 81 punti). Carte sabbia: i Commercianti moltiplicano la casella raggiunta sulla lastra degli scambi.\n\nNuovi premi: dadi dell'espansione (1 = 2 cibo, 2 = 2 denti, 3 = una risorsa a scelta, 4 = una carta coperta, 5 = +1 sulla lastra, 6 = un lavoratore), +1 sulla lastra con 2 denti, oro e pietra, 5 cibo, una risorsa a scelta.\n\nCapanne nuove: 4 punti per dente (da 1 a 4 denti); capanna con carta coperta; capanna della festa con un dado a testa; botteghe del legno (1 legno ogni 2) e dell'oro (1 oro ogni 5), dove dal round dopo puoi mandare fino a 3 tuoi lavoratori.\n\nTessere Spielbox (opzione a parte): Segheria, Fornace e Fabbrica di pietre danno 1 risorsa all'inizio della seconda fase di ogni round; Asilo un lavoratore, Laboratorio un attrezzo, Serra +1 al campo."],
	["Ordine di turno", "Ogni round ha un primo giocatore, il capo tribù. Nella barra in alto, accanto a «Turno», le tribù sono in fila nell'ordine del round: la prima, segnata con 1°, è il capo; quella con il bordo chiaro è quella che sta giocando adesso.\n\nFase 1: a partire dal capo, ognuno a turno mette i lavoratori in un solo luogo, poi passa al successivo; si fanno più giri finché tutti hanno piazzato tutti i lavoratori. Chi ha finito salta il turno.\n\nFase 2: sempre a partire dal capo, ognuno usa tutti i suoi luoghi, nell'ordine che preferisce, prima di passare al successivo.\n\nFase 3: tutti sfamano la tribù.\n\nAl round dopo il capo passa alla tribù successiva nella fila. Per questo conviene guardare chi sarà primo: chi comincia sceglie per primo fra Campo, Attrezzi, Capanna e le carte."],
	["Come si gioca qui", "Tocca un luogo evidenziato dall'anello giallo per mandarci i lavoratori; se servono, scegli quanti. Nella fase 2 tocca i tuoi luoghi (o i pulsanti in basso) per farli lavorare.\n\nTavolo 3D: trascina per spostarti, rotella o pizzico con due dita per lo zoom, tasto destro o rotazione con due dita per girare. Il pulsante 2D mostra il tabellone piatto dall'alto.\n\nTocca il riquadro di una tribù a sinistra per vedere le sue carte, le capanne e i punti previsti.\n\nCon la TV: apri la stanza, i giocatori inquadrano il codice QR e decidono dal telefono; chi ha un computer o un iPad può entrare con il gioco completo."],
]

func _regole(pag: int) -> void:
	var v := _pagina_menu("Regole: %s" % REGOLE[pag][0], 1200)
	var t := UI.paragrafo(REGOLE[pag][1], 1120, 23)
	t.custom_minimum_size.y = 470
	v.add_child(t)
	var r := UI.riga(14)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_child(UI.bottone("Chiudi", func():
		if m != null:
			_torna_al_gioco()
		else:
			_menu(), 220, 26, UI.CREMA))
	if pag > 0:
		r.add_child(UI.bottone("Indietro", func(): _regole(pag - 1), 220, 26))
	if pag < REGOLE.size() - 1:
		r.add_child(UI.bottone("Avanti", func(): _regole(pag + 1), 220, 26))
	v.add_child(r)

func _torna_al_gioco() -> void:
	UI.svuota(strato_menu)
	strato_menu.visible = false
	strato_gioco.visible = true
	tavolo.fermo_camera = false
	tavolo.margini = _margini(tavolo.due_d)
	tavolo.vista_iniziale()
	_ridisegna()

# ================================================================== rete
func _evento_rete(e: Dictionary) -> void:
	match str(e.get("e", "")):
		"stanza":
			codice_stanza = str(e.get("codice", ""))
			url_stanza = str(e.get("url", ""))
			mio_uid = str(e.get("uid", ""))
			qr_dati = rete.qr(url_stanza)
			if m == null:
				_lobby()
			else:
				_pubblica([])
				_ridisegna()
		"dentro":
			mio_uid = str(e.get("uid", ""))
		"entra":
			if m == null and modo != "ospite":
				lobby[e["uid"]] = str(e.get("nome", "Giocatore"))
				_lobby()
		"esce":
			if m == null and lobby.has(e["uid"]):
				lobby.erase(e["uid"])
				_lobby()
		"azione":
			_azione_remota(e)
		"stato":
			if modo == "ospite":
				_stato_remoto(str(e.get("j", "")))
		"errore":
			var v := _pagina_menu("Collegamento")
			v.add_child(UI.paragrafo("Non riesco a collegarmi: %s" % str(e.get("msg", "")), 820, 22))
			v.add_child(_centra(UI.bottone("Indietro", func(): rete.chiudi(); _menu(), 220, 26, UI.CREMA)))

func _azione_remota(e: Dictionary) -> void:
	var p = JSON.parse_string(str(e.get("p", "")))
	if not (p is Dictionary) or m == null or m.S["attesa"] == null or modo == "ospite":
		return
	var att: Dictionary = m.S["attesa"]
	if int(p.get("n", -1)) != contatore or att["tipo"] == "fine":
		return
	if occupato:
		# il telefono ha risposto mentre le miniature si muovono ancora: la mossa aspetta la fine dell'animazione
		remota_in_coda = e
		return
	if str(remoti.get(int(att["g"]), "")) != str(e.get("uid", "")):
		return
	var a = Motore._interi(p.get("a", {}))
	if a is Dictionary and m.fai(a):
		annullabili.clear()      # un altro giocatore ha scelto dal telefono: le mosse di prima non si toccano più
		_dopo_mossa()

func _stato_remoto(j: String) -> void:
	var d = JSON.parse_string(j)
	if not (d is Dictionary) or not d.has("S"):
		return
	var n := int(d.get("n", 0))
	if n == ultimo_n:
		return
	var prima := m == null
	if prima:
		m = Motore.new()
	m.carica(JSON.stringify(d["S"]))
	contatore = n
	ultimo_n = n
	remoti = {}
	for uid in d.get("posti", {}):
		remoti[int(d["posti"][uid])] = uid
	if prima:
		partita_id += 1
		tavolo.imposta_2d(false)
		tavolo.prepara(m.S)
		_torna_al_gioco()
	else:
		var id := partita_id
		occupato = true
		await _anima(Motore._interi(d.get("ev", [])))
		if id != partita_id:
			return
		occupato = false
		_ridisegna()

func _pubblica(eventi: Array) -> void:
	if modo != "tv" or not rete.web or m == null:
		return
	var posti := {}
	for g in remoti:
		posti[remoti[g]] = g
	# il punteggio di ognuno con le carte che ha adesso: ogni telefono mostra solo il suo
	var punti: Array = []
	for i in m.S["n"]:
		var pt: Dictionary = m.punteggio(i)
		pt["n_attrezzi"] = m.somma_attrezzi(m.S["G"][i])
		punti.append(pt)
	rete.stato({"n": contatore, "S": m.S, "posti": posti, "att": _menu_telefono(), "ev": eventi, "punti": punti})

## La decisione in corso descritta per la pagina dei telefoni.
func _menu_telefono() -> Dictionary:
	var att: Dictionary = m.S["attesa"]
	if att["tipo"] == "fine":
		return {"tipo": "fine", "classifica": att["classifica"], "motivo": att["motivo"]}
	var gi := int(att["g"])
	var g: Dictionary = m.S["G"][gi]
	var d := {"tipo": att["tipo"], "g": gi, "uid": str(remoti.get(gi, "")), "chi": g["nome"], "titolo": _titolo(att), "jolly": int(g["jolly"]) > 0 and att["tipo"] in ["attiva", "carta", "edif", "cibo"],
		"jolly1": int(g.get("jolly1", 0)) > 0 and att["tipo"] in ["attiva", "carta", "edif", "cibo"]}
	if att["tipo"] == "carta" and int(att.get("slot", 0)) == 4:
		var op: Array = []
		for a in m.azioni():
			if a["t"] == "paga":
				op.append({"t": "Prendi la carta (3 denti)" if str(a["p"]).length() == 3 else "Prendi e pesca una carta coperta (6 denti)", "a": a, "img": "carte/c%d.jpg" % int(att["id"])})
			elif a["t"] == "scambia":
				op.append({"t": "Scambia: cedi %s, ricevi %s" % [Motore.nomi_merce(a["dai"]), Motore.nomi_merce(a["prendi"])], "a": a})
		op.append({"t": "Rinuncia", "a": {"t": "lascia"}})
		d["tipo"] = "scelta"
		d["op"] = op
		return d
	match str(att["tipo"]):
		"piazza":
			var pp: Array = []
			for p in m.posti():
				pp.append({"l": p[0], "nome": Dati.LUOGHI[p[0]]["nome"], "min": p[1], "max": p[2], "img": _img_luogo(str(p[0]))})
			d["posti"] = pp
		"attiva":
			var op: Array = []
			for l in m._ordinati(g["messi"]):
				op.append({"t": "%s (%d)" % [Dati.LUOGHI[l]["nome"], m.quanti(l, gi)], "a": {"t": "attiva", "l": l}, "img": _img_luogo(l)})
			d["op"] = op
		"attrezzi":
			var at: Array = []
			for u in att["disp"]:
				at.append({"u": u, "v": int(g["attrezzi"][u]) if int(u) < 10 else int(att["unici"][int(u) - 10]), "unico": int(u) >= 10})
			d["dadi"] = att["dadi"]
			d["somma"] = att["somma"]
			d["ris"] = Dati.NOME_RIS[att["ris"]]
			d["val"] = Dati.VALORE[att["ris"]]
			d["attr"] = at
		"carta", "edif", "cibo":
			var op: Array = []
			for a in m.azioni():
				if a["t"] == "paga":
					op.append(a["p"])
			d["opzioni"] = op
			d["ho"] = {"l": g["l"], "a": g["a"], "p": g["p"], "o": g["o"]}
			if m.esp() and att["tipo"] == "edif":
				d["ho"]["d"] = g["d"]
			# gli scambi dal telefono: elenco pronto da toccare
			var sc: Array = []
			for x in m.scambi(g):
				sc.append({"t": "Cedi %s, ricevi %s" % [Motore.nomi_merce(x["dai"]), Motore.nomi_merce(x["prendi"])], "a": x})
			if att["tipo"] != "cibo" and sc.size() <= 40:
				d["scambi"] = sc
			if att["tipo"] == "carta":
				d["img"] = "carte/c%d.jpg" % int(att["id"])
				d["testo"] = Dati.testo_carta(int(att["id"]))
				d["no"] = "Rinuncia alla carta"
			elif att["tipo"] == "edif":
				d["img"] = "edifici/e%d.jpg" % int(Dati.EDIFICI[int(att["id"])][0])
				d["testo"] = Dati.testo_edificio(int(att["id"]))
				d["no"] = "Rinuncia alla capanna"
			else:
				d["testo"] = "Mancano %d cibo: paga altrettante risorse oppure perdi %d punti." % [att["manca"], m.S["fame"]]
				d["no"] = "Perdi %d punti" % int(m.S["fame"])
		"dado":
			var op: Array = []
			var esp_tab: bool = m.S["coda"] != null and str(m.S["coda"].get("tab", "")) == "esp"
			for a in m.azioni():
				if a["t"] == "dado":
					op.append({"t": "Dado %d: %s" % [a["v"], Dati.NOMI_FACCE_ESP[Dati.FACCE_ESP[int(a["v"]) - 1]] if esp_tab else PREMI_DADO[int(a["v"]) - 1]], "a": a})
			d["op"] = op
		"monili":
			var op: Array = []
			for a in m.azioni():
				op.append({"t": "Solo cibo" if int(a["k"]) == 0 else "%d dent%s e %d cibo" % [int(a["k"]), "e" if int(a["k"]) == 1 else "i", int(att["n"]) - int(a["k"])], "a": a})
			d["op"] = op
	return d

func _img_luogo(l: String) -> String:
	if l.begins_with("carta"):
		return "carte/c%d.jpg" % int(m.S["fila"][int(l.substr(5))])
	if l.begins_with("edif"):
		return "edifici/e%d.jpg" % int(Dati.EDIFICI[int(m.S["pile"][int(l.substr(4))].back())][0])
	return ""

# ================================================================== partita
func _avvia(cfg: Dictionary, come: String) -> void:
	modo = come
	if not cfg.has("esp"):
		cfg["esp"] = scelte["esp"] and cfg["giocatori"].size() <= 5
		cfg["sb"] = scelte["sb"]
	if cfg["giocatori"].size() > 4:
		cfg["esp"] = true
	m = Motore.new()
	m.nuova(cfg)
	contatore = 0
	_entra_in_gioco()
	_dopo_mossa()

func _riprendi() -> void:
	var d = JSON.parse_string(rete.carica(CHIAVE))
	if not (d is Dictionary) or not d.has("S"):
		rete.salva(CHIAVE, "")
		_menu()
		return
	m = Motore.new()
	if not m.carica(str(d["S"])):
		m = null
		rete.salva(CHIAVE, "")
		_menu()
		return
	modo = str(d.get("modo", "locale"))
	remoti = {}
	for k in d.get("remoti", {}):
		remoti[int(k)] = str(d["remoti"][k])
	contatore = int(d.get("n", 0))
	scelte["due_d"] = bool(d.get("due_d", false))
	m.ev = []
	if modo == "tv" and rete.web:
		rete.avvia(str(d.get("codice", "")))
	_entra_in_gioco()
	_dopo_mossa()

func _entra_in_gioco() -> void:
	partita_id += 1
	annullabili.clear()
	occupato = false
	luogo_scelto = ""
	UI.svuota(strato_menu)
	strato_menu.visible = false
	UI.svuota(strato_dialogo)
	strato_gioco.visible = true
	tavolo.fermo_camera = false
	tavolo.margini = _margini(bool(scelte["due_d"]))
	tavolo.velocita = 2.5 if veloce else 1.0
	tavolo.imposta_2d(bool(scelte["due_d"]))
	tavolo.prepara(m.S)
	tavolo.vista_iniziale()

func _salva() -> void:
	if m == null or modo == "ospite":
		return
	if m.S["attesa"] != null and m.S["attesa"]["tipo"] == "fine":
		rete.salva(CHIAVE, "")
		return
	var rem := {}
	for g in remoti:
		rem[str(g)] = remoti[g]
	var j := JSON.stringify({"S": m.salva(), "modo": modo, "remoti": rem, "n": contatore, "codice": codice_stanza, "due_d": tavolo.due_d})
	rete.salva(CHIAVE, j)
	if contatore % 6 == 0:
		rete.salva_remoto(j)

func _umano_qui(gi: int) -> bool:
	if m.S["G"][gi]["tipo"] != "umano":
		return false
	if modo == "ospite":
		return str(remoti.get(gi, "")) == mio_uid
	return not remoti.has(gi)

func _fai(a: Dictionary) -> void:
	scelta_scambio = false
	scelta_jolly1 = false
	scambio_dai = ""
	if occupato or m == null:
		return
	if modo == "ospite":
		if m.lecita(a):
			rete.azione("a", {"n": contatore, "a": a})
			occupato = true
			lab_messaggio.text = "Scelta inviata..."
			UI.svuota(box_azioni)
			scheda.visible = false
			tavolo.evidenzia([])
			var n_prima := contatore
			await get_tree().create_timer(5.0).timeout
			if contatore == n_prima and modo == "ospite":
				occupato = false
				_ridisegna()
		return
	var prima := m.salva()
	var chi := int(m.S["attesa"]["g"])
	if m.fai(a):
		# chi annulla torna solo alle proprie mosse: se ha scelto un altro giocatore umano, quelle di prima restano
		if not annullabili.is_empty() and int(annullabili.back()["g"]) != chi:
			annullabili.clear()
		annullabili.append({"S": prima, "g": chi})
		if annullabili.size() > 60:
			annullabili.pop_front()
		_dopo_mossa()

## Torna a prima dell'ultima scelta fatta a questo schermo (anche se nel frattempo hanno giocato le IA).
func _annulla_mossa() -> void:
	if annullabili.is_empty() or m == null or modo == "ospite":
		return
	var e: Dictionary = annullabili.pop_back()
	partita_id += 1          # ferma le animazioni e le mosse delle IA ancora in corso
	occupato = false
	remota_in_coda = null
	luogo_scelto = ""
	scelta_jolly = false
	scelta_jolly1 = false
	scelta_scambio = false
	scambio_dai = ""
	m.carica(str(e["S"]))
	contatore += 1
	tiro.visible = false
	tavolo.prepara(m.S)
	tavolo.aggiorna(m.S, false)
	_salva()
	_pubblica([])
	avviso("Mossa annullata", 1.2)
	_ridisegna()

func _puo_annullare() -> bool:
	return not annullabili.is_empty() and m != null and modo != "ospite" and m.S["attesa"] != null and m.S["attesa"]["tipo"] != "fine"

func _dopo_mossa() -> void:
	var id := partita_id
	occupato = true
	remota_in_coda = null
	contatore += 1
	luogo_scelto = ""
	scelta_jolly = false
	var eventi: Array = m.ev.duplicate(true)
	m.ev.clear()
	_salva()
	_pubblica(eventi)
	UI.svuota(box_azioni)
	scheda.visible = false
	tavolo.evidenzia([])
	await _anima(eventi)
	if id != partita_id or m == null:
		return
	occupato = false
	_ridisegna()
	var att: Dictionary = m.S["attesa"]
	if att["tipo"] == "fine":
		_fine()
		return
	if remota_in_coda != null:
		var e: Dictionary = remota_in_coda
		remota_in_coda = null
		_azione_remota(e)
		return
	var gi := int(att["g"])
	if m.S["G"][gi]["tipo"] != "umano":
		await attendi(0.5)
		if id != partita_id or m == null or occupato:
			return
		var a := IA.scegli(m, rng)
		if m.fai(a):
			_dopo_mossa.call_deferred()

func _anima(eventi: Array) -> void:
	var id := partita_id
	for e in eventi:
		if id != partita_id or m == null:
			return
		var gi := int(e.get("g", 0))
		var nome: String = str(m.S["G"][gi]["nome"]) if gi < int(m.S["n"]) else ""
		match str(e["e"]):
			"round":
				tavolo.aggiorna(m.S, true)
				avviso("Round %d: comincia %s" % [int(e["n"]), m.S["G"][int(m.S["primo"])]["nome"]], 1.4)
				await attendi(0.9)
			"fase":
				avviso(FASI[str(e["f"])], 1.4)
				await attendi(0.7)
			"bot_carta":
				avviso("Automa: carta %d, freccia a %s" % [int(e["n"]), "sinistra" if int(e["dir"]) < 0 else "destra"], 1.3)
				await attendi(0.6)
			"piazza":
				var d := tavolo.manda(gi, str(e["l"]), int(e["n"]))
				avviso("%s: %d a %s" % [nome, int(e["n"]), NOMI_BREVI[str(e["l"])]], d + 0.4)
				_pannelli()
				await attendi(d * (1.0 if not veloce else 3.0) + 0.15)
			"attiva":
				var d := tavolo.lavora(gi, str(e["l"]))
				avviso("%s: %s" % [nome, Dati.LUOGHI[str(e["l"])]["nome"]], d + 0.3)
				await attendi(d * (1.0 if not veloce else 3.0))
			"dadi":
				var somma := 0
				for x in e["d"]:
					somma += int(x)
				var dur := mostra_tiro("%s tira per %s" % [nome, Dati.NOME_RIS[str(e["ris"])]], e["d"], Dati.COLORI[int(m.S["G"][gi]["col"])].lightened(0.45), somma)
				await get_tree().create_timer(dur).timeout
				await attendi(0.6)
			"raccolto":
				if str(e["ris"]) == "cibo" and int(e["n"]) > 0:
					tavolo.caccia_riuscita()
				racconta_raccolto(str(e["ris"]), int(e["n"]), int(e["somma"]), int(e["extra"]))
				_pannelli()
				await attendi(1.9)
			"torna":
				var d := tavolo.richiama(gi, str(e["l"]))
				tavolo.aggiorna(m.S, true)
				_pannelli()
				await attendi(minf(d, 0.8) * (1.0 if not veloce else 3.0))
			"carta":
				avviso("%s prende una carta Civiltà" % nome, 1.5)
				tavolo.esulta(gi)
				await attendi(0.8)
			"edif":
				avviso("%s costruisce una capanna: +%d punti" % [nome, int(e["pv"])], 1.6)
				tavolo.esulta(gi)
				await attendi(0.9)
			"lascia":
				avviso("%s rinuncia" % nome, 1.0)
				await attendi(0.4)
			"nato":
				avviso("%s: un nuovo lavoratore" % nome, 1.4)
				await attendi(0.6)
			"attrezzo":
				avviso("%s: un attrezzo in più" % nome, 1.2)
				await attendi(0.5)
			"campo":
				avviso("%s: campo migliorato" % nome, 1.2)
				await attendi(0.5)
			"dadi_carta":
				var dur := mostra_tiro("%s tira i dadi: uno a testa" % nome, e["d"], Dati.COLORI[int(m.S["G"][gi]["col"])].lightened(0.45))
				await get_tree().create_timer(dur).timeout
				await attendi(0.9)
			"dado":
				var premio: String = Dati.NOMI_FACCE_ESP[Dati.FACCE_ESP[int(e["v"]) - 1]] if str(e.get("tab", "")) == "esp" else PREMI_DADO[int(e["v"]) - 1]
				avviso("%s prende il dado %d: %s" % [nome, int(e["v"]), premio], 1.5)
				await attendi(0.9)
			"scambio":
				avviso("%s: +%d sulla lastra degli scambi (casella %d)" % [nome, int(e["n"]), int(m.S["G"][gi]["scambio"])], 1.3)
				tavolo.aggiorna(m.S, true)
				await attendi(0.6)
			"monili":
				avviso("%s tiene %d dent%s invece del cibo" % [nome, int(e["k"]), "e" if int(e["k"]) == 1 else "i"], 1.3)
				tavolo.aggiorna(m.S, true)
				await attendi(0.6)
			"scambiato":
				avviso("%s scambia %s con %s" % [nome, Motore.nomi_merce(str(e["dai"])), Motore.nomi_merce(str(e["prendi"]))], 1.4)
				tavolo.aggiorna(m.S, true)
				await attendi(0.6)
			"prodotto":
				avviso("%s: 1 %s dalla sua capanna" % [nome, Dati.NOME_RIS[str(e["ris"])]], 1.0)
				await attendi(0.3)
			"carta_extra":
				avviso("%s pesca una carta Civiltà coperta" % nome, 1.2)
				await attendi(0.5)
			"cibo":
				var come: String = str(e["come"])
				avviso("%s %s" % [nome, "sfama la tribù" if come == "ok" else ("paga in risorse" if come == "risorse" else "resta senza cibo: -%d punti" % int(m.S["fame"]))], 1.3)
				_pannelli()
				await attendi(0.6 if come == "ok" else 1.1)
	if id == partita_id and m != null:
		tavolo.aggiorna(m.S, true)

# ================================================================== disegno
func _ridisegna() -> void:
	if m == null:
		return
	_barra_su()
	_pannelli()
	_scelte()

func _barra_su() -> void:
	UI.svuota(box_su)
	# con l'ordine di turno la barra è piena: niente titolo e nomi delle fasi brevi
	var largo := get_viewport_rect().size.x >= 2100
	var r := UI.testo("Round %d" % int(m.S["round"]), 30, UI.CREMA, true)
	r.custom_minimum_size.x = 130
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box_su.add_child(r)
	for f in ["piazza", "azioni", "cibo"]:
		var attiva: bool = m.S["fase"] == f
		var p := UI.pannello(UI.OCRA if attiva else Color(0.3, 0.22, 0.14), UI.BORDO, 8)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var t := UI.testo(FASI[f] if largo else FASI_BREVI[f], 27, UI.SCURO if attiva else UI.GRIGIO)
		t.add_theme_font_override("font", UI.font_grassetto)
		p.add_child(t)
		box_su.add_child(p)
	# ordine di turno del round: chi è il primo (con il segnalino del capo) e chi sta giocando adesso
	var ordine := UI.riga(3)
	ordine.add_child(UI.testo("Turno:", 22, UI.CREMA, true))
	var n_g := int(m.S["n"])
	var ora := int(m.S["attesa"].get("g", -1)) if m.S["attesa"] != null else -1
	for k in n_g:
		var gi := (int(m.S["primo"]) + k) % n_g
		var col: Color = Dati.COLORI[int(m.S["G"][gi]["col"])]
		var tocca: bool = gi == ora and m.S["fase"] != "fine"
		var pc := PanelContainer.new()
		pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := UI.riquadro(col.lightened(0.1) if tocca else col.darkened(0.25), Color(1.0, 0.92, 0.5) if tocca else col.darkened(0.6), 4 if tocca else 2, 8, 0)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 3
		sb.content_margin_bottom = 3
		pc.add_theme_stylebox_override("panel", sb)
		var nome: String = str(m.S["G"][gi]["nome"])
		var etichetta := ("1° " if k == 0 else "") + (nome.substr(0, 8) if n_g <= 4 else nome.substr(0, 5))
		var t := UI.testo(etichetta, 22, Color(1, 1, 1) if col.get_luminance() < 0.55 else UI.SCURO, true)
		pc.add_child(t)
		ordine.add_child(pc)
	box_su.add_child(ordine)
	var carte := UI.riga(6)
	var ic := UI.Icona.new()
	ic.tipo = "carta"
	ic.custom_minimum_size = Vector2(36, 36)
	carte.add_child(ic)
	carte.add_child(UI.testo(str(m.S["mazzo"].size()), 40, UI.OCRA, true))
	carte.add_child(UI.testo("carte rimaste", 24, UI.CREMA, true))
	box_su.add_child(carte)
	var vuoto := Control.new()
	vuoto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vuoto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box_su.add_child(vuoto)
	if modo == "tv" and codice_stanza != "":
		box_su.add_child(UI.testo("Stanza %s" % codice_stanza, 24, UI.OCRA, true))
	box_su.add_child(UI.bottone("3D" if tavolo.due_d else "2D", func():
		tavolo.margini = _margini(not tavolo.due_d)
		tavolo.imposta_2d(not tavolo.due_d)
		_pannelli()
		_scelte()
		_barra_su(), 80, 20, UI.CREMA))
	box_su.add_child(UI.bottone("Veloce" if not veloce else "Normale", func():
		veloce = not veloce
		tavolo.velocita = 2.5 if veloce else 1.0
		_barra_su(), 120, 20, UI.CREMA))
	box_su.add_child(UI.bottone("Vista", func(): tavolo.vista_iniziale(), 90, 20, UI.CREMA))
	box_su.add_child(UI.bottone("Regole", func(): _regole(0), 110, 20, UI.CREMA))
	box_su.add_child(UI.bottone("Menu", _chiedi_menu, 100, 20, UI.CREMA))

## Larghezza delle plance ai lati: più strette sugli schermi quasi quadrati (iPad), così il tabellone resta grande.
## In 3D il tabellone e i villaggi usano tutta la larghezza; in 2D ai lati ci sono le plance dei giocatori.
func _margini(due_d: bool) -> Vector4:
	return Vector4(_lato() if due_d else 0.0, ALT_SU, _lato() if due_d else 0.0, ALT_GIU)

func _lato() -> float:
	var vp := get_viewport_rect().size
	return clampf((vp.x - 1200.0) / 2.0, 250.0, LARG_LATO)

func _pannelli() -> void:
	if m == null:
		return
	UI.svuota(box_sx)
	UI.svuota(box_dx)
	if not tavolo.due_d:
		return        # in 3D le stesse cose si vedono nei villaggi
	box_sx.offset_right = _lato()
	box_dx.offset_left = -_lato()
	var att = m.S["attesa"]
	var di_turno := int(att.get("g", -1)) if att != null and att["tipo"] != "fine" else -1
	var n := int(m.S["n"])
	for i in n:
		var g: Dictionary = m.S["G"][i]
		var col: Color = Dati.COLORI[int(g["col"])]
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UI.riquadro(Color(0.26, 0.18, 0.11) if i == di_turno else Color(0.2, 0.135, 0.08), col if i == di_turno else col.darkened(0.4), 6 if i == di_turno else 3, 12, 6))
		p.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var idx: int = i
		p.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				_villaggio(idx))
		var v := UI.colonna(4)
		p.add_child(v)
		var r1 := UI.riga(6)
		var nome := UI.testo(str(g["nome"]) + (" (capo)" if int(m.S["primo"]) == i else ""), 27, col.lightened(0.5), true)
		nome.custom_minimum_size.x = 150
		nome.clip_text = true
		nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r1.add_child(nome)
		r1.add_child(UI.gettone("campo", "+%d" % int(g["campo"]), 23, 26))
		r1.add_child(UI.gettone("pv", str(int(g["pv"])), 30, 30, UI.OCRA))
		v.add_child(r1)
		var pl := Plancia.new()
		pl.g = g
		pl.colore = col
		pl.esp = m.esp()
		pl.in_piazzamento = m.S["fase"] == "piazza"
		# con tre tribù per lato la plancia si accorcia, così le carte restano dentro lo schermo
		var per_lato := int(ceil(n / 2.0))
		var alt_max := (1080.0 - ALT_SU - ALT_GIU) / per_lato - 110.0
		pl.custom_minimum_size = Vector2(_lato() - 30, minf((_lato() - 30) * 950.0 / 1400.0, alt_max))
		v.add_child(pl)
		# sotto la plancia: le carte Civiltà prese, in piccolo
		var carte: Array = g["carte"].duplicate()
		carte.sort_custom(func(a, b): return _ordine_carta(int(a)) < _ordine_carta(int(b)))
		var per_riga := 9
		var lc := (_lato() - 30 - (per_riga - 1) * 3) / per_riga
		var gr := GridContainer.new()
		gr.columns = per_riga
		gr.add_theme_constant_override("h_separation", 3)
		gr.add_theme_constant_override("v_separation", 3)
		gr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for k in mini(carte.size(), per_riga * (1 if per_lato >= 3 else 2)):
			gr.add_child(UI.immagine("res://assets/img/carte/c%d.jpg" % int(carte[k]), Vector2(lc, lc * 1.5)))
		v.add_child(gr)
		(box_sx if i < int(ceil(n / 2.0)) else box_dx).add_child(p)


## La plancia del giocatore con il disegno originale e sopra le sue cose: lavoratori, cibo, risorse, attrezzi, capanne, carte.
class Plancia extends Control:
	var g: Dictionary
	var esp := false
	var colore := Color.WHITE
	var in_piazzamento := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _numero(pos: Vector2, t: String, px: int, col := Color.WHITE) -> void:
		var f := UI.font_grassetto
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var o := pos - Vector2(w / 2.0, -px * 0.35)
		draw_string_outline(f, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, maxi(4, px / 4), Color(0.08, 0.05, 0.02))
		draw_string(f, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)

	func _draw() -> void:
		var tex := UI.img("res://assets/img/plancia.jpg")
		# la plancia intera, centrata, con le sue proporzioni
		var k := minf(size.x / 1200.0, size.y / 815.0)
		var o := Vector2((size.x - 1200 * k) / 2.0, 0)
		draw_texture_rect(tex, Rect2(o, Vector2(1200, 815) * k), false)
		var px := int(clampf(100.0 * k, 20.0, 46.0))
		# lavoratori attorno al fuoco: pieni quelli liberi, vuoti quelli già al lavoro
		var lav := int(g["lav"])
		var liberi := int(g["liberi"]) if in_piazzamento else lav
		for i in lav:
			var c := o + Vector2(250 + (i % 5) * 62, 95 + int(i / 5) * 78) * k
			if i < liberi:
				draw_circle(c, 29 * k, Color(0.08, 0.05, 0.02))
				draw_circle(c, 24 * k, colore)
			else:
				draw_arc(c, 24 * k, 0, TAU, 20, colore.darkened(0.15), 7 * k, true)
		# cibo e risorse sopra i loro disegni
		var dove := {"cibo": 300, "l": 405, "a": 505, "p": 610, "o": 720}
		for r in dove:
			var n := int(g[r])
			_numero(o + Vector2(dove[r], 300) * k, str(n), px, Color(1, 1, 1) if n > 0 else Color(0.75, 0.7, 0.6))
		# attrezzi nei tre riquadri a sinistra (grigi se già usati in questo round)
		for i in g["attrezzi"].size():
			var usato: bool = g["usati"][i] if i < g["usati"].size() else false
			var c := o + Vector2(112, 95 + i * 160) * k
			draw_rect(Rect2(c - Vector2(52, 52) * k, Vector2(104, 104) * k), Color(0.35, 0.33, 0.3) if usato else Color(0.86, 0.6, 0.2))
			draw_rect(Rect2(c - Vector2(52, 52) * k, Vector2(104, 104) * k), Color(0.2, 0.12, 0.05), false, 2.0)
			_numero(c, str(int(g["attrezzi"][i])), px, Color(0.75, 0.75, 0.75) if usato else Color.WHITE)
		for i in g["unici"].size():
			_numero(o + Vector2(215, 420 + i * 60) * k, "+%d" % int(g["unici"][i]), int(px * 0.8), Color(1, 0.9, 0.5))
		# capanne costruite sugli archi in basso
		var ed: Array = g["edifici"]
		for i in mini(ed.size(), 5):
			var t := UI.img("res://assets/img/edifici/e%d.jpg" % int(Dati.EDIFICI[int(ed[i])][0]))
			draw_texture_rect(t, Rect2(o + Vector2(58 + i * 232, 545) * k, Vector2(168, 214) * k), false)
		if ed.size() > 5:
			_numero(o + Vector2(1140, 760) * k, "+%d" % (ed.size() - 5), px, Color(1, 0.9, 0.5))
		# carte Civiltà: il dorso con il numero
		var nc: int = g["carte"].size()
		if nc > 0:
			draw_texture_rect(UI.img("res://assets/img/carte/dorso.jpg"), Rect2(o + Vector2(735, 20) * k, Vector2(100, 150) * k), false)
			_numero(o + Vector2(785, 95) * k, str(nc), px)
		if int(g["jolly"]) > 0:
			_numero(o + Vector2(785, 215) * k, "2 a scelta", int(px * 0.6), Color(0.7, 1, 0.6))
		if int(g.get("jolly1", 0)) > 0:
			_numero(o + Vector2(785, 262) * k, "%d a scelta" % int(g["jolly1"]), int(px * 0.6), Color(0.7, 1, 0.6))
		if g.has("scambio") and (int(g["d"]) > 0 or int(g["scambio"]) > 0 or esp):
			# denti e casella degli scambi, in alto a destra
			var ic := o + Vector2(1010, 80) * k
			draw_colored_polygon(PackedVector2Array([ic + Vector2(-14, -40) * k, ic + Vector2(8, -42) * k, ic + Vector2(22, 0) * k, ic + Vector2(10, 40) * k, ic + Vector2(-6, 44) * k, ic + Vector2(0, 0) * k]), Color(0.95, 0.92, 0.84))
			_numero(ic + Vector2(80, 0) * k, str(int(g["d"])), px)
			var sc := o + Vector2(1010, 200) * k
			draw_rect(Rect2(sc - Vector2(40, 32) * k, Vector2(80, 64) * k), Color(0.62, 0.62, 0.64))
			draw_rect(Rect2(sc - Vector2(40, 32) * k, Vector2(80, 64) * k), Color(0.2, 0.12, 0.05), false, 2.0)
			_numero(sc + Vector2(80, 0) * k, str(int(g["scambio"])), px, Color(1, 0.9, 0.5))

func _titolo(att: Dictionary) -> String:
	var gi := int(att.get("g", 0))
	var nome: String = str(m.S["G"][gi]["nome"])
	match str(att["tipo"]):
		"piazza": return "%s: manda i lavoratori in un luogo (%d liberi)" % [nome, int(m.S["G"][gi]["liberi"])]
		"attiva": return "%s: scegli quale luogo usare" % nome
		"attrezzi": return "%s: tiro per %s, totale %d. Usi gli attrezzi?" % [nome, Dati.NOME_RIS[str(att["ris"])], int(att["somma"])]
		"carta": return ("%s: la quinta carta costa 3 denti" % nome) if int(att["slot"]) == 4 else "%s: paga %d risorse per la carta" % [nome, int(att["costo"])]
		"monili": return "%s: %d cibo dalla caccia. Quanti denti al posto del cibo?" % [nome, int(att["n"])]
		"edif": return "%s: paga la capanna" % nome
		"dado": return "%s: scegli un dado" % nome
		"cibo": return "%s: mancano %d cibo" % [nome, int(att["manca"])]
	return ""

func _scelte() -> void:
	UI.svuota(box_azioni)
	scheda.visible = false
	tavolo.evidenzia([])
	if m == null or m.S["attesa"] == null or str(m.S["attesa"]["tipo"]) != "attrezzi":
		tiro.visible = false
	if m == null or m.S["attesa"] == null:
		return
	var att: Dictionary = m.S["attesa"]
	if att["tipo"] == "fine":
		lab_messaggio.text = "Partita finita"
		box_azioni.add_child(UI.bottone("Punteggi", _fine, 220, 24))
		return
	if _puo_annullare():
		box_azioni.add_child(UI.bottone("Annulla mossa", _annulla_mossa, 200, 21, UI.CREMA.darkened(0.15)))
	var gi := int(att["g"])
	var g: Dictionary = m.S["G"][gi]
	lab_messaggio.text = _titolo(att)
	lab_messaggio.add_theme_color_override("font_color", Dati.COLORI[int(g["col"])].lightened(0.45))
	if not _umano_qui(gi):
		var come := "dal telefono" if remoti.has(gi) and modo == "tv" else ("in attesa" if g["tipo"] == "umano" else "sta pensando")
		box_azioni.add_child(UI.testo("Tocca a %s (%s)." % [g["nome"], come], 22, UI.GRIGIO))
		return
	if scelta_jolly:
		_scelte_jolly()
		return
	if scelta_jolly1:
		_scelte_jolly1()
		return
	if scelta_scambio:
		_scelte_scambio(g)
		return
	match str(att["tipo"]):
		"piazza":
			var pp := m.posti()
			tavolo.evidenzia(pp.map(func(x): return x[0]), luogo_scelto)
			if luogo_scelto == "":
				box_azioni.add_child(UI.testo("Tocca sul tabellone un luogo con l'anello giallo.", 22))
			else:
				for p in pp:
					if p[0] == luogo_scelto:
						var et := UI.testo("%s: quanti?" % NOMI_BREVI[luogo_scelto], 24, UI.CREMA)
						et.custom_minimum_size.x = 190
						box_azioni.add_child(et)
						for k in range(int(p[1]), int(p[2]) + 1):
							var n: int = k
							box_azioni.add_child(UI.bottone(str(k), func(): _fai({"t": "piazza", "l": luogo_scelto, "n": n}), 64, 26))
						box_azioni.add_child(UI.bottone("Annulla", func(): luogo_scelto = ""; _scelte(), 130, 22, UI.CREMA))
		"attiva":
			var messi: Array = m._ordinati(g["messi"])
			tavolo.evidenzia(messi)
			for l in messi:
				var ll: String = l
				box_azioni.add_child(UI.bottone("%s (%d)" % [NOMI_BREVI[l], m.quanti(l, gi)], func(): _fai({"t": "attiva", "l": ll}), 150, 21))
			_bottone_jolly(g)
		"attrezzi":
			_scelte_attrezzi(att, g)
		"carta":
			if int(att["slot"]) == 4:
				_scheda_quinta(att, g)
			else:
				_scheda_paga(att, g, "res://assets/img/carte/c%d.jpg" % int(att["id"]), Dati.testo_carta(int(att["id"])), "Prendi la carta", "Rinuncia", {"t": "lascia"}, false)
		"monili":
			for a in m.azioni():
				var k := int(a["k"])
				var aa: Dictionary = a
				var b := UI.bottone("", func(): _fai(aa), 96 if k > 0 else 140, 22, UI.OCRA if k == 0 else UI.CREMA)
				var h := UI.riga(4)
				h.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
				h.grow_horizontal = Control.GROW_DIRECTION_BOTH
				h.grow_vertical = Control.GROW_DIRECTION_BOTH
				h.mouse_filter = Control.MOUSE_FILTER_IGNORE
				if k == 0:
					var t := UI.testo("Solo cibo", 22, UI.SCURO, true)
					h.add_child(t)
				else:
					h.add_child(UI.gettone("d", str(k), 24, 30, UI.SCURO))
				b.add_child(h)
				box_azioni.add_child(b)
		"edif":
			_scheda_paga(att, g, "res://assets/img/edifici/e%d.jpg" % int(Dati.EDIFICI[int(att["id"])][0]), Dati.testo_edificio(int(att["id"])), "Costruisci", "Rinuncia", {"t": "lascia"}, true)
		"cibo":
			_scheda_paga(att, g, "", "Mancano %d cibo. Paga altrettante risorse, oppure perdi %d punti." % [int(att["manca"]), int(m.S["fame"])], "Paga con le risorse", "Perdi %d punti" % int(m.S["fame"]), {"t": "fame"}, false)
		"dado":
			_scheda_dadi(att)

## La finestra dei dadi della carta: accanto a ogni dado il premio che dà.
func _scheda_dadi(att: Dictionary) -> void:
	UI.svuota(scheda)
	scheda.visible = true
	var v := UI.colonna(8)
	scheda.add_child(v)
	v.add_child(UI.testo("Dadi della carta: scegline uno", 28, UI.OCRA, true))
	var esp_tab: bool = m.S["coda"] != null and str(m.S["coda"].get("tab", "")) == "esp"
	var icone := ["cibo", "d", "jolly", "carta", "scambio", "lav"] if esp_tab else ["l", "a", "p", "o", "attrezzo", "campo"]
	var premi: Array = []
	for f in Dati.FACCE_ESP:
		premi.append(Dati.NOMI_FACCE_ESP[f])
	if not esp_tab:
		premi = PREMI_DADO
	var scelti := {}
	for a in m.azioni():
		if a["t"] == "dado":
			scelti[int(a["v"])] = a
	var conta := {}
	for d in att["dadi"]:
		conta[int(d)] = int(conta.get(int(d), 0)) + 1
	var valori: Array = conta.keys()
	valori.sort()
	for d in valori:
		var az: Dictionary = scelti[d]
		var r := UI.riga(14)
		var dd := UI.Dadi.new()
		var facce: Array = []
		for k in int(conta[d]):
			facce.append(d)
		dd.imposta(facce, 52)
		dd.custom_minimum_size.x = 190
		r.add_child(dd)
		var ic := UI.Icona.new()
		ic.tipo = icone[d - 1]
		ic.custom_minimum_size = Vector2(52, 52)
		r.add_child(ic)
		var t := UI.testo(premi[d - 1], 26)
		t.custom_minimum_size.x = 250
		r.add_child(t)
		r.add_child(UI.bottone("Prendi", func(): _fai(az), 150, 24))
		v.add_child(r)

func _bottone_jolly(g: Dictionary) -> void:
	if int(g["jolly"]) > 0:
		box_azioni.add_child(UI.bottone("Usa le 2 risorse a scelta", func(): scelta_jolly = true; _scelte(), 290, 21, UI.VERDE.lightened(0.25)))
	if int(g.get("jolly1", 0)) > 0:
		box_azioni.add_child(UI.bottone("Usa la risorsa a scelta", func(): scelta_jolly1 = true; _scelte(), 270, 21, UI.VERDE.lightened(0.25)))
	var att: Dictionary = m.S["attesa"]
	if att["tipo"] in ["carta", "edif"] and not m.scambi(g).is_empty():
		var rp := Dati.rapporto_scambio(int(g["scambio"]))
		box_azioni.add_child(UI.bottone("Scambia (%d per %d)" % [rp[0], rp[1]], func(): scelta_scambio = true; scambio_dai = ""; _scelte(), 230, 21, UI.OCRA.lightened(0.2)))

## Pulsante con le icone di un gruppo di merci («lla» = 2 legno e 1 argilla; d = dente).
func _bottone_merce(x: String, azione: Callable, larg := 110) -> Button:
	var b := UI.bottone("", azione, larg, 22, UI.CREMA)
	var h := UI.riga(2)
	h.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	h.grow_horizontal = Control.GROW_DIRECTION_BOTH
	h.grow_vertical = Control.GROW_DIRECTION_BOTH
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for ch in x:
		var ic := UI.Icona.new()
		ic.tipo = ch
		ic.custom_minimum_size = Vector2(32, 32)
		h.add_child(ic)
	b.add_child(h)
	return b

func _scelte_jolly1() -> void:
	lab_messaggio.text = "Risorsa a scelta: quale prendi?"
	for r in Dati.RIS:
		var rr: String = r
		box_azioni.add_child(_bottone_merce(r, func(): scelta_jolly1 = false; _fai({"t": "jolly1", "r": rr}), 80))
	box_azioni.add_child(UI.bottone("Annulla", func(): scelta_jolly1 = false; _scelte(), 120, 21, UI.GRIGIO))

## Lo scambio in due passi: prima cosa cedi, poi cosa ricevi.
func _scelte_scambio(g: Dictionary) -> void:
	var sc := m.scambi(g)
	if sc.is_empty():
		scelta_scambio = false
		_scelte()
		return
	if scambio_dai == "":
		lab_messaggio.text = "Scambio: cosa cedi?"
		var visti := {}
		for x in sc:
			if not visti.has(x["dai"]):
				visti[x["dai"]] = true
				var d: String = x["dai"]
				box_azioni.add_child(_bottone_merce(d, func(): scambio_dai = d; _scelte(), 60 + 36 * d.length()))
	else:
		lab_messaggio.text = "Cedi %s: cosa ricevi?" % Motore.nomi_merce(scambio_dai)
		for x in sc:
			if x["dai"] == scambio_dai:
				var xx: Dictionary = x
				box_azioni.add_child(_bottone_merce(x["prendi"], func(): scelta_scambio = false; scambio_dai = ""; _fai(xx), 60 + 36 * str(x["prendi"]).length()))
	box_azioni.add_child(UI.bottone("Annulla", func(): scelta_scambio = false; scambio_dai = ""; _scelte(), 120, 21, UI.GRIGIO))

## La quinta carta: 3 denti, oppure 6 per pescarne anche una coperta.
func _scheda_quinta(att: Dictionary, g: Dictionary) -> void:
	UI.svuota(scheda)
	scheda.visible = true
	var r := UI.riga(16)
	scheda.add_child(r)
	r.add_child(UI.immagine("res://assets/img/carte/c%d.jpg" % int(att["id"]), Vector2(250, 375)))
	var c := UI.colonna(8)
	r.add_child(c)
	c.add_child(UI.paragrafo(Dati.testo_carta(int(att["id"])), 380, 22))
	c.add_child(UI.gettone("d", "Hai %d denti" % int(g["d"]), 24, 32))
	c.add_child(UI.paragrafo("Con altri 3 denti peschi anche una carta coperta: conta solo a fine partita.", 380, 20, UI.GRIGIO))
	for a in m.azioni():
		if a["t"] == "paga":
			var aa: Dictionary = a
			box_azioni.add_child(UI.bottone("Prendi la carta (3 denti)" if str(a["p"]).length() == 3 else "Prendi e pesca (6 denti)", func(): _fai(aa), 300, 22))
	box_azioni.add_child(UI.bottone("Rinuncia", func(): _fai({"t": "lascia"}), 180, 22, UI.CREMA))
	_bottone_jolly(g)

func _scelte_jolly() -> void:
	lab_messaggio.text = "Carta delle 2 risorse: quali prendi?"
	for i in 4:
		for j in range(i, 4):
			var r: String = Dati.RIS[i] + Dati.RIS[j]
			var b := UI.bottone("", func(): scelta_jolly = false; _fai({"t": "jolly", "r": r}), 92, 22, UI.CREMA)
			var h := UI.riga(2)
			h.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
			h.grow_horizontal = Control.GROW_DIRECTION_BOTH
			h.grow_vertical = Control.GROW_DIRECTION_BOTH
			for ch in r:
				var ic := UI.Icona.new()
				ic.tipo = ch
				ic.custom_minimum_size = Vector2(32, 32)
				h.add_child(ic)
			b.add_child(h)
			box_azioni.add_child(b)
	box_azioni.add_child(UI.bottone("Annulla", func(): scelta_jolly = false; _scelte(), 120, 21, UI.GRIGIO))

func _scelte_attrezzi(att: Dictionary, g: Dictionary) -> void:
	var extra := 0
	for u in attrezzi_scelti:
		extra += int(g["attrezzi"][u]) if int(u) < 10 else int(att["unici"][int(u) - 10])
	for u in att["disp"]:
		var uu: int = int(u)
		var v: int = int(g["attrezzi"][uu]) if uu < 10 else int(att["unici"][uu - 10])
		var acceso: bool = attrezzi_scelti.has(uu)
		box_azioni.add_child(UI.bottone("+%d%s" % [v, " una volta" if uu >= 10 else ""], func():
			if attrezzi_scelti.has(uu):
				attrezzi_scelti.erase(uu)
			else:
				attrezzi_scelti.append(uu)
			_scelte(), 150 if uu >= 10 else 76, 22, UI.OCRA if acceso else UI.GRIGIO))
	var tot := int(att["somma"]) + extra
	var val := int(Dati.VALORE[str(att["ris"])])
	var esito := UI.testo("Totale %d: %d %s" % [tot, int(tot / val), Dati.NOME_RIS[str(att["ris"])]], 24, UI.OCRA)
	esito.custom_minimum_size.x = 210
	box_azioni.add_child(esito)
	box_azioni.add_child(UI.bottone("Conferma", func():
		var u: Array = []
		for x in att["disp"]:
			if attrezzi_scelti.has(int(x)):
				u.append(int(x))
		attrezzi_scelti = []
		_fai({"t": "attrezzi", "u": u}), 170, 24))

func _scheda_paga(att: Dictionary, g: Dictionary, immagine: String, testo: String, si: String, no: String, azione_no: Dictionary, massimo: bool) -> void:
	var opzioni: Array = []
	for a in m.azioni():
		if a["t"] == "paga":
			opzioni.append(str(a["p"]))
	var chiave := "%d_%s_%d_%d" % [contatore, att["tipo"], int(g["jolly"]), Motore.conta("").size()]
	if scheda.get_meta("chiave", "") != chiave:
		scheda.set_meta("chiave", chiave)
		paga = {"l": 0, "a": 0, "p": 0, "o": 0, "d": 0}
		if not opzioni.is_empty():
			var scelta: String = opzioni[0]
			for o in opzioni:
				var vo: int = Dati.punti_paga(Motore.conta(str(o))) + str(o).count("d") * 4
				var vs: int = Dati.punti_paga(Motore.conta(scelta)) + scelta.count("d") * 4
				if (massimo and vo > vs) or (not massimo and vo < vs):
					scelta = o
			paga = Motore.conta(scelta)
	UI.svuota(scheda)
	scheda.visible = true
	var r := UI.riga(16)
	scheda.add_child(r)
	if immagine != "":
		r.add_child(UI.immagine(immagine, Vector2(250, 375) if att["tipo"] == "carta" else Vector2(250, 318)))
	var c := UI.colonna(8)
	r.add_child(c)
	c.add_child(UI.paragrafo(testo, 380, 22))
	var attuale := "l".repeat(paga["l"]) + "a".repeat(paga["a"]) + "p".repeat(paga["p"]) + "o".repeat(paga["o"]) + "d".repeat(paga.get("d", 0))
	var tipi := Dati.RIS.duplicate()
	if m.esp() and att["tipo"] == "edif":
		tipi.append("d")
	for rr in tipi:
		if int(g.get(rr, 0)) <= 0:
			continue
		var riga := UI.riga(8)
		var res: String = rr
		riga.add_child(UI.bottone("-", func(): paga[res] = maxi(0, paga[res] - 1); _scelte(), 54, 24, UI.CREMA))
		var gt := UI.gettone(rr, "%d di %d" % [paga[rr], int(g[rr])], 24, 30)
		gt.custom_minimum_size.x = 130
		riga.add_child(gt)
		riga.add_child(UI.bottone("+", func(): paga[res] = mini(int(g[res]), paga[res] + 1); _scelte(), 54, 24, UI.CREMA))
		c.add_child(riga)
	var ok: bool = opzioni.has(attuale)
	if att["tipo"] == "edif" and ok:
		c.add_child(UI.testo("Vale %d punti" % m.punti_edificio(int(att["id"]), attuale), 24, UI.OCRA))
	elif not ok:
		c.add_child(UI.paragrafo("Scegli le risorse giuste con + e -." if not opzioni.is_empty() else "Non hai le risorse che servono.", 380, 20, UI.ARGILLA.lightened(0.3)))
	var b := UI.bottone(si, func(): _fai({"t": "paga", "p": attuale}), 250, 24)
	b.disabled = not ok
	box_azioni.add_child(b)
	box_azioni.add_child(UI.bottone(no, func(): _fai(azione_no), 220, 22, UI.CREMA))
	_bottone_jolly(g)

func _luogo(l: String) -> void:
	if occupato or m == null or m.S["attesa"] == null:
		return
	var att: Dictionary = m.S["attesa"]
	if att["tipo"] == "fine" or not _umano_qui(int(att["g"])):
		return
	if att["tipo"] == "piazza":
		for p in m.posti():
			if p[0] == l:
				if int(p[1]) == int(p[2]):
					_fai({"t": "piazza", "l": l, "n": int(p[1])})
				else:
					luogo_scelto = l
					_scelte()
	elif att["tipo"] == "attiva":
		_fai({"t": "attiva", "l": l})

# ================================================================== finestre
func _velo() -> Control:
	UI.svuota(strato_dialogo)
	var velo := ColorRect.new()
	velo.color = Color(0.05, 0.03, 0.02, 0.6)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	strato_dialogo.add_child(velo)
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	strato_dialogo.add_child(centro)
	return centro

func _chiedi_menu() -> void:
	var p := UI.pannello(UI.PANNELLO, UI.OCRA, 24)
	_velo().add_child(p)
	var v := UI.colonna(12)
	p.add_child(v)
	v.add_child(UI.testo("Tornare al menu?", 40, UI.OCRA, true))
	v.add_child(UI.paragrafo("La partita resta salvata: la ritrovi con Riprendi la partita.", 560, 22))
	var r := UI.riga(12)
	r.add_child(UI.bottone("Torna al menu", func(): rete.chiudi(); _menu(), 270, 24, UI.CREMA))
	r.add_child(UI.bottone("Continua a giocare", func(): UI.svuota(strato_dialogo), 290, 24))
	v.add_child(r)

const COL_VOCI := {"percorso": Color(0.62, 0.40, 0.18), "risorse": Color(0.55, 0.57, 0.62), "verdi": Color(0.36, 0.62, 0.25),
	"contadini": Color(0.90, 0.75, 0.30), "attrezzi": Color(0.80, 0.42, 0.14), "costruttori": Color(0.72, 0.52, 0.28), "sciamani": Color(0.60, 0.36, 0.66),
	"commercianti": Color(0.30, 0.62, 0.72)}
const NOMI_VOCI := {"percorso": "Percorso", "risorse": "Risorse", "verdi": "Carte verdi", "contadini": "Contadini", "attrezzi": "Fabbricanti", "costruttori": "Costruttori", "sciamani": "Sciamani", "commercianti": "Commercianti"}

## Un riquadro della scheda: titolo colorato, carte di quel tipo, conto con le icone, punti in grande.
func _tessera_punti(titolo: String, col: Color, carte: Array, conto: Array, punti: int, larg: float) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.riquadro(Color(0.14, 0.09, 0.05), col, 4, 14, 10))
	p.custom_minimum_size = Vector2(larg, 300)
	var v := UI.colonna(6)
	p.add_child(v)
	var t := UI.testo(titolo, 26, col.lightened(0.45), true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.custom_minimum_size.x = larg - 24
	v.add_child(t)
	# le carte, sovrapposte quanto serve per stare nel riquadro
	var zona := Control.new()
	zona.custom_minimum_size = Vector2(larg - 24, 126)
	zona.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(zona)
	var lc := 84.0
	var passo := minf(lc + 4, (larg - 24 - lc) / maxf(1.0, carte.size() - 1)) if carte.size() > 1 else 0.0
	var x0 := (larg - 24 - (lc + passo * (carte.size() - 1))) / 2.0
	for i in carte.size():
		var im := UI.immagine("res://assets/img/carte/c%d.jpg" % int(carte[i]), Vector2(lc, 126))
		im.position = Vector2(x0 + i * passo, 0)
		im.size = Vector2(lc, 126)
		zona.add_child(im)
	if carte.is_empty():
		var n := UI.testo("nessuna carta", 19, UI.GRIGIO)
		n.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		n.grow_horizontal = Control.GROW_DIRECTION_BOTH
		zona.add_child(n)
	# il conto: "3 x [icona] 4"
	var r := UI.riga(6)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	for pezzo in conto:
		if pezzo is String and pezzo.begins_with("@"):
			var ic := UI.Icona.new()
			ic.tipo = pezzo.substr(1)
			ic.colore = col.lightened(0.3)
			ic.custom_minimum_size = Vector2(30, 30)
			r.add_child(ic)
		else:
			var l := UI.testo(str(pezzo), 24, UI.CREMA)
			l.add_theme_font_override("font", UI.font_grassetto)
			r.add_child(l)
	v.add_child(r)
	var pt := UI.testo("%d punti" % punti, 34, UI.OCRA if punti > 0 else UI.GRIGIO)
	pt.add_theme_font_override("font", UI.font_grassetto)
	pt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(pt)
	return p

func _villaggio(gi: int) -> void:
	if m == null:
		return
	var g: Dictionary = m.S["G"][gi]
	var col: Color = Dati.COLORI[int(g["col"])]
	var p := UI.pannello(UI.PANNELLO, col, 20)
	_velo().add_child(p)
	var v := UI.colonna(12)
	p.add_child(v)
	var testa := UI.riga(20)
	var tit := UI.testo("Le carte di %s" % g["nome"], 44, col.lightened(0.5), true)
	tit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tit.custom_minimum_size.x = 500
	testa.add_child(tit)
	testa.add_child(UI.bottone("Chiudi", func(): UI.svuota(strato_dialogo), 180, 24))
	v.add_child(testa)
	var pt := m.punteggio(gi)
	var mo: Dictionary = pt["molt"]
	var per_tipo := {"verdi": [], "contadino": [], "attrezzi": [], "costruttore": [], "sciamano": [], "commerciante": []}
	var carte: Array = g["carte"].duplicate()
	carte.sort_custom(func(a, b): return _ordine_carta(int(a)) < _ordine_carta(int(b)))
	for id in carte:
		var c: Dictionary = Dati.CARTE[int(id)]
		per_tipo["verdi" if c.has("v") else str(c["m"][0])].append(int(id))
	var riga := UI.riga(10)
	var nv := int(pt["n_verdi"])
	var doppie: int = per_tipo["verdi"].size() - nv
	var conto_v: Array = ["%d culture: %d x %d" % [nv, nv, nv]]
	if doppie > 0:
		conto_v = ["%d x %d, più i doppioni" % [nv, nv]]
	var lt := 228 if m.esp() else 258
	riga.add_child(_tessera_punti("Carte verdi", COL_VOCI["verdi"], per_tipo["verdi"], conto_v, int(pt["verdi"]), 360 if m.esp() else 400))
	riga.add_child(_tessera_punti("Contadini", COL_VOCI["contadini"], per_tipo["contadino"], [str(int(mo["contadino"])), "x", "@campo", str(int(g["campo"]))], int(pt["contadini"]), lt))
	riga.add_child(_tessera_punti("Fabbricanti", COL_VOCI["attrezzi"], per_tipo["attrezzi"], [str(int(mo["attrezzi"])), "x", "@attrezzo", str(m.somma_attrezzi(g))], int(pt["attrezzi"]), lt))
	riga.add_child(_tessera_punti("Costruttori", COL_VOCI["costruttori"], per_tipo["costruttore"], [str(int(mo["costruttore"])), "x", "@capanna", str(g["edifici"].size())], int(pt["costruttori"]), lt))
	riga.add_child(_tessera_punti("Sciamani", COL_VOCI["sciamani"], per_tipo["sciamano"], [str(int(mo["sciamano"])), "x", "@lav", str(int(g["lav"]))], int(pt["sciamani"]), lt))
	if m.esp():
		riga.add_child(_tessera_punti("Commercianti", COL_VOCI["commercianti"], per_tipo["commerciante"], [str(int(mo["commerciante"])), "x", "@scambio", str(int(g["scambio"]))], int(pt["commercianti"]), lt))
	v.add_child(riga)
	v.add_child(UI.paragrafo("Il primo numero è quante figure hai sulle carte; il secondo è il livello del cibo, la somma degli attrezzi, le capanne costruite, i lavoratori%s." % (" o la casella sulla lastra degli scambi" if m.esp() else " o"), 1440, 19, UI.GRIGIO))
	# la somma: percorso + risorse + carte = totale di oggi
	var somma := UI.riga(18)
	somma.alignment = BoxContainer.ALIGNMENT_CENTER
	var dalle_carte := int(pt["verdi"]) + int(pt["contadini"]) + int(pt["attrezzi"]) + int(pt["costruttori"]) + int(pt["sciamani"]) + int(pt.get("commercianti", 0))
	var voci := [["Sul percorso", int(pt["percorso"]), UI.CREMA], ["+", -1, UI.GRIGIO], ["Risorse rimaste", int(pt["risorse"]), UI.CREMA], ["+", -1, UI.GRIGIO], ["Dalle carte", dalle_carte, UI.CREMA], ["=", -1, UI.GRIGIO], ["Totale oggi", int(pt["totale"]), UI.OCRA]]
	for vo in voci:
		if int(vo[1]) < 0:
			somma.add_child(UI.testo(str(vo[0]), 44, vo[2]))
			continue
		var c := UI.colonna(0)
		var e := UI.testo(str(vo[0]), 20, UI.GRIGIO)
		e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c.add_child(e)
		var n := UI.testo(str(vo[1]), 46 if vo[2] == UI.OCRA else 38, vo[2])
		n.add_theme_font_override("font", UI.font_grassetto)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c.add_child(n)
		somma.add_child(c)
	v.add_child(somma)
	if not g["edifici"].is_empty():
		var re := UI.riga(6)
		var et := UI.testo("Capanne costruite: %d  " % g["edifici"].size(), 22)
		re.add_child(et)
		for k in mini(g["edifici"].size(), 16):
			re.add_child(UI.immagine("res://assets/img/edifici/e%d.jpg" % int(Dati.EDIFICI[int(g["edifici"][k])][0]), Vector2(56, 72)))
		v.add_child(re)

func _ordine_carta(id: int) -> int:
	var c: Dictionary = Dati.CARTE[id]
	if c.has("v"):
		return Dati.CULTURE.keys().find(c["v"])
	return 10 + Dati.MOLT.keys().find(c["m"][0])

## Fine partita: le tribù in ordine, il totale che sale contando e una colonna che cresce voce per voce.
func _fine() -> void:
	var att: Dictionary = m.S["attesa"]
	var cl: Array = att["classifica"]
	tavolo.evidenzia([])
	tavolo.fermo_camera = true          # il tabellone gira piano sullo sfondo
	tavolo.esulta(int(cl[0]["g"]))
	var p := UI.pannello(Color(0.16, 0.105, 0.06, 0.94), UI.OCRA, 24)
	_velo().add_child(p)
	var v := UI.colonna(10)
	p.add_child(v)
	var col_v: Color = Dati.COLORI[int(m.S["G"][int(cl[0]["g"])]["col"])]
	var tit := UI.testo("Vince la tribù dei %s" % cl[0]["nome"] if cl.size() > 1 and cl[0]["totale"] != cl[1]["totale"] else "Vince %s allo spareggio" % cl[0]["nome"], 62, col_v.lightened(0.5), true)
	tit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(tit)
	var sotto := UI.testo("%s Round giocati: %d." % [att["motivo"], int(m.S["round"])], 22, UI.GRIGIO)
	sotto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sotto)
	var massimo := 1
	for c in cl:
		massimo = maxi(massimo, int(c["totale"]))
	var riga := UI.riga(16)
	riga.alignment = BoxContainer.ALIGNMENT_CENTER
	var posti := ["1° posto", "2° posto", "3° posto", "4° posto", "5° posto"]
	var voci_fine: Array = COL_VOCI.keys()
	if not m.esp():
		voci_fine.erase("commercianti")
	var larg_p := 300 if cl.size() >= 5 else 330
	for i in cl.size():
		var c: Dictionary = cl[i]
		var col: Color = Dati.COLORI[int(m.S["G"][int(c["g"])]["col"])]
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", UI.riquadro(Color(0.24, 0.16, 0.09) if i == 0 else Color(0.14, 0.09, 0.05), col if i == 0 else col.darkened(0.3), 6 if i == 0 else 3, 16, 12))
		pc.custom_minimum_size = Vector2(larg_p, 0)
		var vc := UI.colonna(4)
		pc.add_child(vc)
		var posto := UI.testo(posti[i], 22, UI.OCRA if i == 0 else UI.GRIGIO)
		posto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vc.add_child(posto)
		var nome := UI.testo(str(c["nome"]), 38, col.lightened(0.5), true)
		nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nome.custom_minimum_size.x = larg_p - 30
		nome.clip_text = true
		vc.add_child(nome)
		var tot := UI.testo("0", 76, UI.OCRA if i == 0 else UI.CREMA)
		tot.add_theme_font_override("font", UI.font_grassetto)
		tot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vc.add_child(tot)
		var corpo := UI.riga(12)
		vc.add_child(corpo)
		var barra := Colonna.new()
		barra.custom_minimum_size = Vector2(64, 300)
		barra.massimo = massimo
		for k in voci_fine:
			barra.pezzi.append([maxi(0, int(c.get(k, 0))), COL_VOCI[k]])
		corpo.add_child(barra)
		var voci := UI.colonna(3)
		voci.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		corpo.add_child(voci)
		for k in voci_fine:
			var rv := UI.riga(8)
			var q := ColorRect.new()
			q.color = COL_VOCI[k]
			q.custom_minimum_size = Vector2(20, 20)
			q.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			q.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rv.add_child(q)
			var e := UI.testo(NOMI_VOCI[k], 22, UI.CREMA if int(c[k]) != 0 else UI.GRIGIO)
			e.custom_minimum_size.x = 130
			e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rv.add_child(e)
			var n := UI.testo(str(int(c[k])), 24, UI.CREMA if int(c[k]) != 0 else UI.GRIGIO)
			n.add_theme_font_override("font", UI.font_grassetto)
			n.custom_minimum_size.x = 44
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			rv.add_child(n)
			voci.add_child(rv)
		var gg: Dictionary = m.S["G"][int(c["g"])]
		var extra := UI.testo("%d carte, %d capanne, %d lavoratori" % [gg["carte"].size(), gg["edifici"].size(), int(gg["lav"])], 18, UI.GRIGIO)
		extra.custom_minimum_size.x = 200
		voci.add_child(extra)
		if int(gg.get("fami", 0)) > 0:
			voci.add_child(UI.testo("Senza cibo %d volte" % int(gg["fami"]), 18, UI.ARGILLA.lightened(0.3)))
		riga.add_child(pc)
		# il totale sale contando, la colonna cresce: l'ultimo in classifica per primo, il vincitore per ultimo
		var finale := int(c["totale"])
		var tw := pc.create_tween()
		tw.tween_interval((cl.size() - 1 - i) * 0.5)
		tw.tween_method(func(x: float):
			tot.text = str(int(round(x * finale)))
			barra.t = x
			barra.queue_redraw(), 0.0, 1.0, 1.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if i == 0:
			pc.pivot_offset = Vector2(165, 250)
			tw.tween_property(pc, "scale", Vector2(1.05, 1.05), 0.25)
			tw.tween_property(pc, "scale", Vector2.ONE, 0.25)
	v.add_child(riga)
	var r := UI.riga(12)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_child(UI.bottone("Guarda il tabellone", func():
		UI.svuota(strato_dialogo)
		tavolo.fermo_camera = false
		tavolo.vista_iniziale(), 300, 24, UI.CREMA))
	r.add_child(UI.bottone("Salva la partita", func():
		var nomi := []
		for g in m.S["G"]:
			nomi.append([g["nome"], g["tipo"]])
		var j := JSON.stringify({"giocatori": nomi, "classifica": m.S["attesa"]["classifica"], "storia": m.S.get("storia", []), "fine": m.S})
		var dove := rete.scarica("stone-age-partita-%s.json" % Time.get_datetime_string_from_system().replace(":", "-"), j)
		avviso("Partita salvata" + (" in " + dove if dove != "" else ": la trovi tra i download")), 280, 24))
	r.add_child(UI.bottone("Torna al menu", func(): rete.chiudi(); _menu(), 260, 24))
	v.add_child(r)


## La colonna dei punti a pezzi colorati che cresce dal basso (t da 0 a 1).
class Colonna extends Control:
	var pezzi: Array = []       # [punti, colore]
	var massimo := 1
	var t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.06, 0.03))
		var somma := 0
		for p in pezzi:
			somma += int(p[0])
		var visibili := somma * t
		var y := size.y
		var fatti := 0.0
		for p in pezzi:
			var quanti := clampf(visibili - fatti, 0.0, float(p[0]))
			fatti += float(p[0])
			if quanti <= 0.0:
				continue
			var h := quanti / float(massimo) * size.y
			y -= h
			draw_rect(Rect2(3, y, size.x - 6, h - 1), p[1])
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.45, 0.32, 0.15), false, 3.0)
