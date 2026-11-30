class_name Dati
extends RefCounted
## Dati di Stone Age: carte Civiltà, tessere Capanna, luoghi del tabellone, griglia dell'Automa.

const RIS := ["l", "a", "p", "o"]                       # legno, argilla, pietra, oro
const VALORE := {"cibo": 2, "l": 3, "a": 4, "p": 5, "o": 6}
const NOME_RIS := {"cibo": "Cibo", "l": "Legno", "a": "Argilla", "p": "Pietra", "o": "Oro"}
const COLORI := [Color(0.80, 0.16, 0.14), Color(0.16, 0.42, 0.80), Color(0.93, 0.76, 0.16), Color(0.22, 0.62, 0.28)]
const NOMI_COLORI := ["Rossi", "Blu", "Gialli", "Verdi"]

## Carte Civiltà nell'ordine del foglio del modulo (file c0.jpg ... c35.jpg).
## su: effetto immediato. giu: "v" + cultura (carta verde) oppure moltiplicatore [tipo, numero di figure].
const CULTURE := {"medicina": "Medicina", "arte": "Arte", "scrittura": "Scrittura", "ceramica": "Ceramica",
	"tempo": "Meridiana", "trasporto": "Trasporto", "musica": "Musica", "tessitura": "Tessitura"}
const MOLT := {"sciamano": "Sciamani", "attrezzi": "Fabbricanti di attrezzi", "contadino": "Contadini", "costruttore": "Costruttori"}
const CARTE := [
	{"su": ["lancio", "l"], "m": ["sciamano", 2]},
	{"su": ["unico", 3], "m": ["attrezzi", 1]},
	{"su": ["lancio", "o"], "v": "arte"},
	{"su": ["unico", 2], "m": ["attrezzi", 2]},
	{"su": ["unico", 4], "m": ["attrezzi", 1]},
	{"su": ["campo"], "m": ["contadino", 1]},
	{"su": ["dadi"], "m": ["contadino", 2]},
	{"su": ["cibo", 3], "v": "tessitura"},
	{"su": ["cibo", 7], "v": "ceramica"},
	{"su": ["jolly"], "v": "medicina"},
	{"su": ["dadi"], "v": "ceramica"},
	{"su": ["dadi"], "m": ["contadino", 1]},
	{"su": ["cibo", 3], "m": ["contadino", 2]},
	{"su": ["cibo", 4], "m": ["costruttore", 1]},
	{"su": ["dadi"], "v": "tempo"},
	{"su": ["attrezzo"], "v": "arte"},
	{"su": ["ris", "p", 1], "m": ["contadino", 1]},
	{"su": ["campo"], "v": "tempo"},
	{"su": ["dadi"], "m": ["costruttore", 2]},
	{"su": ["ris", "p", 2], "v": "trasporto"},
	{"su": ["dadi"], "m": ["attrezzi", 2]},
	{"su": ["cibo", 1], "v": "tessitura"},
	{"su": ["cibo", 5], "v": "medicina"},
	{"su": ["dadi"], "m": ["costruttore", 1]},
	{"su": ["pv", 3], "v": "musica"},
	{"su": ["dadi"], "v": "scrittura"},
	{"su": ["pv", 3], "m": ["costruttore", 3]},
	{"su": ["carta"], "v": "scrittura"},
	{"su": ["cibo", 2], "m": ["costruttore", 2]},
	{"su": ["ris", "p", 1], "m": ["sciamano", 1]},
	{"su": ["dadi"], "m": ["attrezzi", 1]},
	{"su": ["dadi"], "v": "trasporto"},
	{"su": ["ris", "o", 1], "m": ["sciamano", 1]},
	{"su": ["pv", 3], "v": "musica"},
	{"su": ["lancio", "p"], "m": ["sciamano", 1]},
	{"su": ["ris", "a", 1], "m": ["sciamano", 2]},
]

## Tessere Capanna: [immagine, copie, costo fisso] oppure [immagine, copie, "var", numero risorse, tipi diversi] oppure [.., "17"].
const EDIFICI := [
	[0, 1, "llp"], [1, 1, "llo"], [2, 2, "lao"], [3, 1, "aao"], [4, 2, "apo"],
	[5, 1, "var", 5, 2], [6, 1, "var", 4, 4], [7, 2, "lap"], [8, 1, "var", 5, 1], [9, 1, "var", 5, 3],
	[10, 1, "var", 5, 4], [11, 1, "var", 4, 2], [12, 1, "var", 4, 1], [13, 1, "lla"], [14, 3, "17"],
	[15, 1, "ppo"], [16, 2, "lpo"], [17, 1, "aap"], [18, 1, "var", 4, 3], [19, 1, "lpp"], [20, 1, "laa"], [21, 1, "app"],
]

## Luoghi: nome, capienza (0 = senza limite), posizioni degli anelli sul tabellone (in millesimi dell'immagine 2296x1600).
const LARG := 2296.0
const ALT := 1600.0
const LUOGHI := {
	"caccia": {"nome": "Terreno di caccia", "cap": 0, "ris": "cibo", "p": [[330, 420], [420, 470], [260, 500], [370, 540], [470, 560], [300, 600], [410, 630], [520, 640], [230, 400], [470, 380],
		[560, 480], [200, 560], [340, 320], [250, 660], [450, 700], [560, 580], [180, 470], [390, 390], [500, 440], [290, 280],
		[600, 400], [160, 380], [520, 320], [610, 660], [350, 700], [430, 300], [240, 330], [580, 540], [150, 620], [480, 250],
		[390, 250], [310, 220], [560, 260], [620, 320], [180, 300], [650, 480], [640, 580], [220, 240], [450, 200], [130, 520]]},
	"foresta": {"nome": "Foresta", "cap": 7, "ris": "l", "p": [[805, 378], [868, 400], [815, 438], [880, 448], [795, 490], [858, 492], [895, 538]]},
	"argilla": {"nome": "Cava di argilla", "cap": 7, "ris": "a", "p": [[1138, 403], [1222, 388], [1297, 378], [1372, 395], [1205, 437], [1292, 432], [1380, 440]]},
	"cava": {"nome": "Cava di pietra", "cap": 7, "ris": "p", "p": [[1952, 368], [2030, 372], [2000, 412], [2082, 415], [2022, 458], [2090, 470], [2060, 528]]},
	"fiume": {"nome": "Fiume dell'oro", "cap": 7, "ris": "o", "p": [[1705, 690], [1785, 688], [1856, 697], [1690, 740], [1765, 733], [1840, 745], [1778, 787]]},
	"attrezzi": {"nome": "Fabbricante di attrezzi", "cap": 1, "p": [[1255, 858]]},
	"capanna": {"nome": "Capanna", "cap": 2, "p": [[912, 1140], [985, 1130]]},
	"campo": {"nome": "Campo", "cap": 1, "p": [[752, 928]]},
	"carta0": {"nome": "Carta Civiltà (costo 1)", "cap": 1, "p": [[2105, 1215]]},
	"carta1": {"nome": "Carta Civiltà (costo 2)", "cap": 1, "p": [[1860, 1215]]},
	"carta2": {"nome": "Carta Civiltà (costo 3)", "cap": 1, "p": [[1612, 1215]]},
	"carta3": {"nome": "Carta Civiltà (costo 4)", "cap": 1, "p": [[1362, 1215]]},
	"edif0": {"nome": "Capanna da costruire 1", "cap": 1, "p": [[335, 1378]]},
	"edif1": {"nome": "Capanna da costruire 2", "cap": 1, "p": [[556, 1378]]},
	"edif2": {"nome": "Capanna da costruire 3", "cap": 1, "p": [[778, 1378]]},
	"edif3": {"nome": "Capanna da costruire 4", "cap": 1, "p": [[1000, 1378]]},
}
const ORDINE_LUOGHI := ["caccia", "foresta", "argilla", "cava", "fiume", "attrezzi", "capanna", "campo", "carta0", "carta1", "carta2", "carta3", "edif0", "edif1", "edif2", "edif3"]
const RACCOLTA := ["foresta", "argilla", "cava", "fiume"]
const VILLAGGIO := ["attrezzi", "capanna", "campo"]
## Riquadri delle carte e delle tessere sul tabellone: centro e misura (stessa scala).
const POSTO_CARTA := [[2054, 1290, 226, 340], [1808, 1290, 226, 340], [1560, 1290, 226, 340], [1310, 1290, 226, 340]]
const POSTO_MAZZO := [1245, 705, 150, 225]
const POSTO_EDIF := [[335, 1362, 196, 224], [556, 1362, 196, 224], [778, 1362, 196, 224], [1000, 1362, 196, 224]]
const POSTO_ATTREZZI := [[1172, 938], [1355, 938]]
const CENTRO := {"caccia": [380, 470], "foresta": [840, 450], "argilla": [1260, 410], "cava": [2030, 430], "fiume": [1775, 735],
	"attrezzi": [1255, 800], "capanna": [930, 1070], "campo": [700, 960]}

static func pos_punti(n: int) -> Vector2:
	n = ((n % 100) + 100) % 100
	if n <= 30:
		return Vector2(58 + n * 72.67, 58)
	if n <= 50:
		return Vector2(2238, 58 + (n - 30) * 74.5)
	if n <= 80:
		return Vector2(2238 - (n - 50) * 72.67, 1548)
	return Vector2(50, 1548 - (n - 80) * 74.3)

static func pos_campo(n: int) -> Vector2:
	return Vector2(143, 1465 - n * 75.5)

## Griglia dell'Automa di Ricardo Norton: riga = lavoratori liberi (1..10), colonna = numero pescato (1..10).
## C = caccia, L/A/P/O = risorsa, numero = lavoratori; T attrezzi, F campo, H capanna, E1/E2 tessera, K1..K4 carta (da destra).
const GRIGLIA := [
	"E1 T C1 T C1 C1 C1 E1 T C1",
	"H K4 E1 C2 C2 C2 K4 C2 F C2",
	"E1 E2 K2 K3 P3 H F O2 L3 H",
	"P3 A3 F F P2 A2 P3 P2 H K3",
	"L2 H P2 L4 A2 E2 A2 K4 P2 E1",
	"H L2 K1 T H K1 K2 F K2 P4",
	"O3 O2 O4 A3 K3 A4 E2 O4 E2 A2",
	"P3 A3 P4 O2 A3 O2 K3 A4 K1 K2",
	"L2 O3 L3 K2 K4 L2 L4 O2 A4 L3",
	"L4 K1 P2 L3 T E2 F O1 K3 E1",
]

static func cella_automa(lav: int, col: int) -> String:
	return GRIGLIA[clampi(lav, 1, 10) - 1].split(" ")[col - 1]

static func costo_fisso(e: Array) -> Dictionary:
	var d := {"l": 0, "a": 0, "p": 0, "o": 0}
	for ch in str(e[2]):
		d[ch] += 1
	return d

static func punti_paga(p: Dictionary) -> int:
	var t := 0
	for r in RIS:
		t += int(p.get(r, 0)) * VALORE[r]
	return t

static func testo_edificio(i: int) -> String:
	var e: Array = EDIFICI[i]
	if str(e[2]) == "var":
		return "%d risorse di %d tip%s diversi: punti pari al loro valore" % [e[3], e[4], "o" if e[4] == 1 else "i"] if e[4] > 1 else "%d risorse dello stesso tipo: punti pari al loro valore" % e[3]
	if str(e[2]) == "17":
		return "Da 1 a 7 risorse a scelta: punti pari al loro valore"
	var c := costo_fisso(e)
	var parti: Array = []
	for r in RIS:
		if c[r] > 0:
			parti.append("%d %s" % [c[r], NOME_RIS[r]])
	return "%s: %d punti" % [", ".join(parti), punti_paga(c)]

static func testo_carta(i: int) -> String:
	var c: Dictionary = CARTE[i]
	var su: Array = c["su"]
	var t := ""
	match str(su[0]):
		"cibo": t = "Subito: %d cibo" % su[1]
		"ris": t = "Subito: %d %s" % [su[2], NOME_RIS[su[1]]]
		"lancio": t = "Subito: tira 2 dadi per %s" % NOME_RIS[su[1]]
		"pv": t = "Subito: %d punti" % su[1]
		"attrezzo": t = "Subito: 1 attrezzo"
		"campo": t = "Subito: +1 sul tracciato del cibo"
		"carta": t = "Subito: pesca una carta Civiltà coperta"
		"unico": t = "Attrezzo da usare una volta, valore %d" % su[1]
		"jolly": t = "2 risorse a scelta, quando vuoi"
		"dadi": t = "Un dado a testa: ognuno sceglie un premio"
	if c.has("v"):
		t += "\nFine partita: cultura %s (carta verde)" % CULTURE[c["v"]]
	else:
		var m: Array = c["m"]
		var per := {"sciamano": "lavoratori", "attrezzi": "attrezzi", "contadino": "livello del cibo", "costruttore": "capanne costruite"}
		t += "\nFine partita: %d x %s" % [m[1], per[m[0]]]
	return t
