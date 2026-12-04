class_name Tavolo
extends Node3D
## Il diorama 3D del tabellone: rilievo con la mappa stesa sopra, boschi, capanne, villaggi dei giocatori
## e miniature che camminano e lavorano. La vista 2D è lo stesso tavolo appiattito e visto dall'alto.

signal luogo_toccato(l: String)
signal mazzo_toccato(g: int)

const U := 0.01                 # da unità del tabellone (2296x1600) a metri del mondo
const GW := 288
const GH := 201
const PL := 5.35                # villaggio del giocatore (mappetta girata in verticale): larghezza e profondità
const PP := 7.85
const ALT_MINI := 1.02
const GIRO_CASA_CAMPO := 74.0
const GIRO_CASA_ATTREZZI := 99.0
# posti dei lavoratori nel villaggio (in unità della mappetta 1200x815): attorno al fuoco e sul prato
const CASA := [[110, 70], [250, 70], [390, 70], [530, 70], [670, 70], [110, 170], [250, 170], [390, 170], [530, 170], [670, 170]]
const LAVORO := {"caccia": "lancia", "foresta": "taglia", "argilla": "raccogli", "cava": "martella", "fiume": "raccogli",
	"attrezzi": "martella", "campo": "raccogli", "capanna": "esulta", "commerciante": "esulta", "bott24": "martella", "bott26": "taglia", "bott27": "taglia"}

var quote := PackedFloat32Array()
var scala_y := 1.0
var due_d := false
var cam: Camera3D
var bersaglio := Vector3(0, 0, 3.3)
var imb := 0.0
var incl := 0.92
var dist := 33.0
var velocita := 1.0
var fermo_camera := false       # nel menu la camera gira da sola

var terreno: MeshInstance3D
var rilievi: Node3D             # tutto ciò che sparisce nella vista 2D
var partita: Node3D             # oggetti della partita in corso
var luci: Node3D
var minis: Array = []           # per giocatore: Array di Mini
var lotti: Array = []           # centro del villaggio di ogni giocatore
var posti := {}                 # luogo -> Array di Mini (o null) per anello
var segni: Array = []           # anelli luminosi dei luoghi scelti
var evidenziati: Array = []
var esp := false                # espansione «Alla Meta con Stile»: mappa sovrapposta, pile sotto il tabellone
var decori: Node3D              # alberi e modelli del villaggio sul tabellone (cambiano con la mappa)
var ultimo_S: Dictionary = {}
var S_n := 0
var colori: Array = []
var modello_base: PackedScene
var modello_donna: PackedScene
var mat_mini := {}
var tocchi := {}
var trascinato := 0.0
var premuto := false
var tasto_gira := false
var tempo := 0.0
var _carte_nodi: Array = []
var _pile_nodi: Array = []
var _segnalini: Node3D
var _villaggi: Array = []
var _firme: Array = []
var _nomi: Array = []
var _pos_mazzetto: Array = []
var villaggi_nodo: Node3D
var dadi_nodo: Node3D
var _dadi_fine := Vector3.ZERO
var _fila_nodi := {}
var _tw_dadi: Tween
var _alt_pile := {}
var _mazzo: MeshInstance3D
var _tex := {}
var _ultima_dim := Vector2.ZERO
var mammut: Array = []
var preda: Mammut = null

func _ready() -> void:
	var f := FileAccess.open("res://assets/rilievo.bin", FileAccess.READ)
	if f:
		quote = f.get_buffer(GW * GH * 4).to_float32_array()
	if quote.size() != GW * GH:
		quote.resize(GW * GH)
	modello_base = load("res://assets/modelli/cavernicolo.glb") if ResourceLoader.exists("res://assets/modelli/cavernicolo.glb") else null
	modello_donna = load("res://assets/modelli/donna.glb") if ResourceLoader.exists("res://assets/modelli/donna.glb") else modello_base
	_ambiente()
	_terreno()
	rilievi = Node3D.new()
	add_child(rilievi)
	decori = Node3D.new()
	rilievi.add_child(decori)
	_alberi()
	_capanne()
	_mammut()
	partita = Node3D.new()
	add_child(partita)
	_camera()

# ------------------------------------------------------------------ coordinate
func quota(px: float, py: float) -> float:
	var gx := clampf(px / 8.0, 0.0, GW - 1.001)
	var gy := clampf(py / 8.0, 0.0, GH - 1.001)
	var ix := int(gx)
	var iy := int(gy)
	var fx := gx - ix
	var fy := gy - iy
	var a := quote[iy * GW + ix]
	var b := quote[iy * GW + ix + 1]
	var c := quote[(iy + 1) * GW + ix]
	var d := quote[(iy + 1) * GW + ix + 1]
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)

## Quota del suolo in un punto del mondo (fuori dal tabellone: il piano dei villaggi).
func suolo(x: float, z: float) -> float:
	var px := x / U + Dati.LARG / 2
	var py := z / U + Dati.ALT / 2
	if px < 0 or py < 0 or px > Dati.LARG or py > Dati.ALT:
		return 0.06
	return quota(px, py) * scala_y

func mondo(px: float, py: float, su := 0.0) -> Vector3:
	return Vector3((px - Dati.LARG / 2) * U, quota(px, py) * scala_y + su, (py - Dati.ALT / 2) * U)

func tex(percorso: String) -> Texture2D:
	if not _tex.has(percorso):
		var t: Texture2D = load(percorso)
		var im := t.get_image()
		if im != null:
			if im.is_compressed():
				im.decompress()
			im.generate_mipmaps()
			_tex[percorso] = ImageTexture.create_from_image(im)
		else:
			_tex[percorso] = t
	return _tex[percorso]

func mat(col: Color, ruv := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = ruv
	m.metallic_specular = 0.15
	return m

func mat_tex(percorso: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex(percorso)
	m.roughness = 1.0
	m.metallic_specular = 0.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func pezzo(mesh: Mesh, materiale: Material, pos: Vector3, padre: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = materiale
	mi.position = pos
	(padre if padre else self).add_child(mi)
	return mi

# ------------------------------------------------------------------ scena fissa
func _ambiente() -> void:
	luci = Node3D.new()
	add_child(luci)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.10, 0.075, 0.05)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1.0, 0.96, 0.9)
	e.ambient_light_energy = 0.40
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	we.environment = e
	luci.add_child(we)
	var sole := DirectionalLight3D.new()
	sole.rotation_degrees = Vector3(-52, 38, 0)
	sole.light_energy = 0.42
	sole.light_color = Color(1.0, 0.95, 0.86)
	sole.shadow_enabled = true
	sole.shadow_opacity = 0.55
	sole.directional_shadow_max_distance = 60.0
	luci.add_child(sole)
	# il tavolo di legno sotto il diorama
	var piano := PlaneMesh.new()
	piano.size = Vector2(90, 70)
	pezzo(piano, mat(Color(0.20, 0.13, 0.08)), Vector3(0, -0.5, 2))

func _terreno() -> void:
	var vert := PackedVector3Array()
	var uv := PackedVector2Array()
	var norm := PackedVector3Array()
	var ind := PackedInt32Array()
	vert.resize(GW * GH)
	uv.resize(GW * GH)
	norm.resize(GW * GH)
	for y in GH:
		for x in GW:
			var i := y * GW + x
			var px := minf(x * 8.0, Dati.LARG)
			var py := y * 8.0
			vert[i] = Vector3((px - Dati.LARG / 2) * U, quote[i], (py - Dati.ALT / 2) * U)
			uv[i] = Vector2(px / Dati.LARG, py / Dati.ALT)
			var hl := quote[i - 1] if x > 0 else quote[i]
			var hr := quote[i + 1] if x < GW - 1 else quote[i]
			var hu := quote[i - GW] if y > 0 else quote[i]
			var hd := quote[i + GW] if y < GH - 1 else quote[i]
			norm[i] = Vector3(hl - hr, 0.16, hu - hd).normalized()
	for y in GH - 1:
		for x in GW - 1:
			var i := y * GW + x
			ind.append_array([i, i + 1, i + GW, i + 1, i + GW + 1, i + GW])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vert
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_NORMAL] = norm
	arr[Mesh.ARRAY_INDEX] = ind
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	terreno = pezzo(mesh, mat_tex("res://assets/img/tabellone_esp.jpg" if esp else "res://assets/img/tabellone.jpg"), Vector3.ZERO)
	terreno.scale.y = 0.0001 if due_d else 1.0
	# lo zoccolo di terra del diorama
	var base := BoxMesh.new()
	base.size = Vector3(Dati.LARG * U + 0.3, 0.5, Dati.ALT * U + 0.3)
	pezzo(base, mat(Color(0.30, 0.19, 0.10)), Vector3(0, -0.42, 0), terreno)

## Con l'espansione la mappa sovrapposta copre il villaggio: tabellone, rilievo, alberi e modelli cambiano.
func imposta_espansione(si: bool) -> void:
	if si == esp and terreno != null:
		return
	esp = si
	var f := FileAccess.open("res://assets/rilievo_esp.bin" if si else "res://assets/rilievo.bin", FileAccess.READ)
	if f:
		quote = f.get_buffer(GW * GH * 4).to_float32_array()
	if quote.size() != GW * GH:
		quote.resize(GW * GH)
	if terreno != null:
		terreno.queue_free()
	_terreno()
	for c in decori.get_children():
		c.queue_free()
	_alberi()
	_capanne()

func _alberi() -> void:
	var f := FileAccess.open("res://assets/alberi_esp.json" if esp else "res://assets/alberi.json", FileAccess.READ)
	if f == null:
		return
	var punti = JSON.parse_string(f.get_as_text())
	if not (punti is Array):
		return
	# i due alberi di Stefano, alternati, ognuno girato e scalato un po' a caso
	var tipi: Array = []
	for nome in ["albero1", "albero2"]:
		var perc := "res://assets/modelli/%s.glb" % nome
		if ResourceLoader.exists(perc):
			var sc: Node3D = load(perc).instantiate()
			var trovati := sc.find_children("*", "MeshInstance3D", true, false)
			if not trovati.is_empty():
				var mi0: MeshInstance3D = trovati[0]
				var m0: Material = mi0.mesh.surface_get_material(0)
				if m0 is StandardMaterial3D:
					m0.roughness = 1.0
					m0.metallic_specular = 0.0
					m0.albedo_color = Color(0.72, 0.72, 0.72)
				tipi.append([mi0.mesh, mi0.get_aabb()])
			sc.free()
	if tipi.is_empty():
		return
	for t in tipi.size():
		var quali: Array = []
		for i in punti.size():
			if i % tipi.size() == t:
				quali.append(punti[i])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = tipi[t][0]
		mm.instance_count = quali.size()
		var box: AABB = tipi[t][1]
		for i in quali.size():
			var p: Array = quali[i]
			var sc := float(p[2]) * 1.55 / box.size.y
			var o := mondo(float(p[0]), float(p[1]))
			var base := Basis(Vector3.UP, fmod(float(p[0]) * 0.37 + float(p[1]) * 0.11, TAU)).scaled(Vector3(sc, sc, sc))
			mm.set_instance_transform(i, Transform3D(base, o + Vector3(0, -box.position.y * sc - 0.05, 0)))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		decori.add_child(mmi)

func _capanna_tonda(px: float, py: float, raggio: float, padre: Node, col_tetto := Color(0.62, 0.44, 0.13)) -> Node3D:
	var n := Node3D.new()
	n.position = mondo(px, py)
	padre.add_child(n)
	var muro := CylinderMesh.new()
	muro.top_radius = raggio * 0.92
	muro.bottom_radius = raggio
	muro.height = raggio * 0.8
	muro.radial_segments = 12
	pezzo(muro, mat(Color(0.40, 0.27, 0.14)), Vector3(0, raggio * 0.4, 0), n)
	var tetto := CylinderMesh.new()
	tetto.top_radius = 0.02
	tetto.bottom_radius = raggio * 1.22
	tetto.height = raggio * 1.05
	tetto.radial_segments = 12
	pezzo(tetto, mat(col_tetto, 1.0), Vector3(0, raggio * 0.8 + raggio * 0.5, 0), n)
	var porta := BoxMesh.new()
	porta.size = Vector3(raggio * 0.4, raggio * 0.55, 0.06)
	pezzo(porta, mat(Color(0.12, 0.08, 0.05)), Vector3(0, raggio * 0.28, raggio * 0.97), n)
	return n

## Mette un modello sul tabellone: centro (in unità della mappa), scala, giro attorno alla verticale.
## raddrizza: giro interno che allinea il modello ai suoi assi veri (alcuni file sono girati dentro la loro scatola).
func _modello(percorso: String, px: float, py: float, scala: Vector3, giro: float, raddrizza := 0.0) -> void:
	if not ResourceLoader.exists(percorso):
		return
	var n: Node3D = load(percorso).instantiate()
	var basso := 0.0
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		basso = minf(basso, mi.get_aabb().position.y)
		var orig: Material = mi.mesh.surface_get_material(0)
		if orig is StandardMaterial3D:
			orig.roughness = 1.0
			orig.metallic_specular = 0.0
			orig.albedo_color = Color(0.8, 0.8, 0.8)      # un po' più scuri: la paglia chiara non deve bruciare
	n.rotation_degrees.y = raddrizza
	var perno := Node3D.new()
	perno.add_child(n)
	perno.scale = scala
	perno.rotation_degrees.y = giro
	perno.position = mondo(px, py, -basso * scala.y - 0.03)
	decori.add_child(perno)

func _capanne() -> void:
	# i modelli coprono i disegni del villaggio, girati come nel disegno (che è in prospettiva obliqua):
	# capanna dell'amore, capanna e casa del fabbricante di attrezzi, casa del contadino, campo di grano
	_modello("res://assets/modelli/capanna.glb", 1192, 700, Vector3(0.66, 0.66, 0.66), 25.0)
	_modello("res://assets/modelli/edificio.glb", 1294, 765, Vector3(0.88, 0.88, 0.92), GIRO_CASA_ATTREZZI)
	if esp:
		# sulla mappa sovrapposta: capanna, casa, campo e la casa del commerciante
		_modello("res://assets/modelli/capanna.glb", 906, 915, Vector3(0.93, 0.93, 0.93), 0.0)
		_modello("res://assets/modelli/edificio.glb", 795, 728, Vector3(1.0, 1.0, 1.15), GIRO_CASA_CAMPO)
		_modello("res://assets/modelli/campo.glb", 614, 892, Vector3(1.75, 1.0, 1.32), -21.0)
		_modello("res://assets/modelli/edificio.glb", 358, 978, Vector3(1.0, 1.0, 1.1), GIRO_CASA_CAMPO - 17.0)
	else:
		_modello("res://assets/modelli/capanna.glb", 905, 1020, Vector3(0.93, 0.93, 0.93), 0.0)
		_modello("res://assets/modelli/edificio.glb", 800, 838, Vector3(1.0, 1.0, 1.15), GIRO_CASA_CAMPO)
		_modello("res://assets/modelli/campo.glb", 631, 972, Vector3(1.45, 1.0, 1.2), -14.0)
	var blocchi := [["l", 805, 240, Vector3(1.1, 0.26, 0.3), -22.0], ["a", 1390, 250, Vector3(1.0, 0.3, 0.5), -12.0], ["p", 1955, 240, Vector3(0.7, 0.6, 0.7), 20.0], ["o", 2060, 750, Vector3(1.0, 0.4, 0.5), 28.0]]
	for b in blocchi:
		var m := blocco_risorsa(str(b[0]), 1.0)
		m.scale = b[3] / m.get_meta("dim")
		m.position = mondo(b[1], b[2], b[3].y * 0.5 + 0.02)
		m.rotation_degrees.y = b[4]
		decori.add_child(m)

## I mammut che pascolano nel terreno di caccia (modello fatto con Meshy).
func _mammut() -> void:
	# se c'è il modello di Meshy si usa quello, altrimenti il mammut è costruito qui a pezzi (con le zampe che camminano)
	var scena: PackedScene = load("res://assets/modelli/mammut.glb") if ResourceLoader.exists("res://assets/modelli/mammut.glb") else null
	for k in 3:
		var mm := Mammut.new()
		mm.tavolo = self
		rilievi.add_child(mm)
		mm.costruisci(scena, 0.62 + k * 0.08)
		mm.px = [230.0, 430.0, 520.0][k]
		mm.py = [230.0, 190.0, 600.0][k]
		mm.nuova_meta()
		mm.position = mondo(mm.px, mm.py)
		mammut.append(mm)

## I cacciatori puntano il mammut più vicino, che si spaventa.
func caccia(g: int) -> void:
	var centro := Vector3.ZERO
	var n := 0
	for mn in minis[g]:
		if mn.dove == "caccia":
			centro += mn.position
			n += 1
	if n == 0 or mammut.is_empty():
		return
	centro /= n
	preda = null
	for mm in mammut:
		if not mm.a_terra and (preda == null or mm.position.distance_to(centro) < preda.position.distance_to(centro)):
			preda = mm
	if preda == null:
		return
	preda.spaventato = 2.5
	# scappa dalla parte opposta ai cacciatori, restando nel prato
	var via := Vector2(preda.position.x - centro.x, preda.position.z - centro.z)
	via = via.normalized() if via.length() > 0.01 else Vector2(-1, 0)
	preda.mx = clampf(preda.px + via.x * 170.0, 160.0, 560.0)
	preda.my = clampf(preda.py + via.y * 170.0, 150.0, 650.0)
	preda.pausa = 0.0
	for mn in minis[g]:
		if mn.dove == "caccia":
			mn.guarda = atan2(preda.position.x - mn.position.x, preda.position.z - mn.position.z)

## La caccia ha dato cibo: il mammut puntato cade.
func caccia_riuscita() -> void:
	if preda != null:
		preda.abbatti()
		preda = null

func blocco_risorsa(r: String, sc := 1.0) -> MeshInstance3D:
	var col := {"cibo": Color(0.16, 0.34, 0.10), "l": Color(0.25, 0.13, 0.06), "a": Color(0.60, 0.22, 0.09), "p": Color(0.50, 0.52, 0.56), "o": Color(0.80, 0.58, 0.06)}
	var dim := {"cibo": Vector3(0.16, 0.05, 0.16), "l": Vector3(0.26, 0.07, 0.08), "a": Vector3(0.2, 0.08, 0.11), "p": Vector3(0.14, 0.11, 0.14), "o": Vector3(0.2, 0.08, 0.1)}
	var mesh: Mesh
	if r == "cibo" or r == "p":
		var c := CylinderMesh.new()
		c.top_radius = dim[r].x * (0.5 if r == "cibo" else 0.42)
		c.bottom_radius = dim[r].x * 0.5
		c.height = dim[r].y
		c.radial_segments = 8 if r == "p" else 14
		c.rings = 1
		mesh = c
	else:
		var bx := BoxMesh.new()
		bx.size = dim[r]
		mesh = bx
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := mat(col[r], 0.55 if r == "o" else 0.9)
	if r == "o":
		m.metallic = 0.5
	mi.material_override = m
	mi.set_meta("dim", dim[r])
	mi.scale = Vector3(sc, sc, sc)
	return mi

func _camera() -> void:
	cam = Camera3D.new()
	cam.fov = 38
	cam.near = 0.3
	cam.far = 200
	add_child(cam)
	_metti_camera()

var margini := Vector4(0, 0, 0, 0)     # sinistra, sopra, destra, sotto: pixel coperti dai pannelli (su 1080 di altezza)

func _metti_camera() -> void:
	var vp := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1920, 1080)
	var k := 1080.0 / maxf(200.0, vp.y)
	var fx := (margini.x - margini.z) * 0.5 / maxf(1.0, vp.x * k * 0.5)
	var fy := (margini.w - margini.y) * 0.5 / 540.0
	var mezza_alt := (dist * 0.82 * 0.5) if due_d else dist * tan(deg_to_rad(19.0))
	cam.h_offset = -fx * mezza_alt * vp.x / maxf(1.0, vp.y)
	cam.v_offset = -fy * mezza_alt
	if due_d:
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = dist * 0.82
		cam.position = bersaglio + Vector3(0, 40, 0)
		cam.look_at(bersaglio, Vector3(-sin(imb), 0, -cos(imb)))
	else:
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		var d := Vector3(sin(imb) * cos(incl), sin(incl), cos(imb) * cos(incl))
		cam.position = bersaglio + d * dist
		cam.look_at(bersaglio, Vector3.UP)

func imposta_2d(si: bool) -> void:
	due_d = si
	scala_y = 0.0 if si else 1.0
	terreno.scale.y = 0.0001 if si else 1.0
	rilievi.visible = not si
	if villaggi_nodo != null and is_instance_valid(villaggi_nodo):
		villaggi_nodo.visible = not si
	for lista in minis:
		for mn in lista:
			mn.vista_2d(si)
	vista_iniziale()
	riposiziona()

func vista_iniziale() -> void:
	imb = 0.0
	incl = 0.95
	# spazio libero fra i pannelli, in pixel di uno schermo alto 1080
	var vp := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1920, 1080)
	var larg := maxf(300.0, vp.x * 1080.0 / maxf(200.0, vp.y) - margini.x - margini.z)
	var alt := maxf(300.0, 1080.0 - margini.y - margini.w)
	# con l'espansione le pile delle capanne stanno sotto il tabellone (e con 5 tribù i villaggi sono più alti)
	var sotto := 1.15 if esp else 0.0
	var piu := 1.0 + (0.14 if esp else 0.0) + (0.08 if S_n >= 5 else 0.0)
	if due_d:
		bersaglio = Vector3(0, 0, sotto)
		dist = maxf((16.7 + sotto * 2.0) / alt, 24.6 / larg) * 1080.0 / 0.82
	else:
		bersaglio = Vector3(0, 0, 0.9 + sotto * 0.9)
		dist = minf(80.0, maxf(64000.0 / larg, 27.0 * 842.0 / alt) * piu)
	_metti_camera()

# ------------------------------------------------------------------ ingresso: mouse e tocco
func ingresso(e: InputEvent) -> void:
	if fermo_camera:
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			tocchi[e.index] = e.position
			if tocchi.size() == 1:
				trascinato = 0.0
		else:
			if tocchi.size() == 1 and tocchi.has(e.index) and trascinato < 14.0:
				_tocco(e.position)
			tocchi.erase(e.index)
		return
	if e is InputEventScreenDrag:
		if not tocchi.has(e.index):
			return
		if tocchi.size() == 1:
			trascinato += e.relative.length()
			_sposta(e.relative)
		elif tocchi.size() >= 2:
			var k: Array = tocchi.keys()
			var altro: Vector2 = tocchi[k[1]] if k[0] == e.index else tocchi[k[0]]
			var prima: Vector2 = tocchi[e.index]
			var dopo: Vector2 = e.position
			var d0 := (prima - altro).length()
			var d1 := (dopo - altro).length()
			if d0 > 10 and d1 > 10:
				_zoom(d0 / d1)
				_gira(-(dopo - altro).angle_to(prima - altro) * -1.0, 0.0)
			# due dita che scorrono insieme in verticale: inclinazione
			var media: Vector2 = e.relative * 0.5
			if absf(d1 - d0) < 3.0:
				_gira(0.0, media.y * 0.004)
			trascinato += 100.0
		tocchi[e.index] = e.position
		_metti_camera()
		return
	if e is InputEventMouse and e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			_zoom(0.9)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			_zoom(1.1)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				premuto = true
				trascinato = 0.0
			else:
				if premuto and trascinato < 8.0:
					_tocco(e.position)
				premuto = false
		elif e.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			tasto_gira = e.pressed
		_metti_camera()
	elif e is InputEventMouseMotion:
		if tasto_gira:
			_gira(-e.relative.x * 0.006, e.relative.y * 0.005)
		elif premuto:
			trascinato += e.relative.length()
			_sposta(e.relative)
		_metti_camera()
	elif e is InputEventMagnifyGesture:
		_zoom(1.0 / e.factor)
		_metti_camera()
	elif e is InputEventPanGesture:
		_sposta(-e.delta * 12.0)
		_metti_camera()

func _zoom(f: float) -> void:
	dist = clampf(dist * f, 5.0, 70.0)

func _gira(dimb: float, dincl: float) -> void:
	imb += dimb
	incl = clampf(incl + dincl, 0.3, 1.5)

func _sposta(rel: Vector2) -> void:
	var k := dist * 0.0011 * (1080.0 / maxf(300.0, get_viewport().get_visible_rect().size.y))
	var dx := Vector3(cos(imb), 0, -sin(imb))
	var dz := Vector3(sin(imb), 0, cos(imb))
	bersaglio -= dx * rel.x * k + dz * rel.y * k * (1.0 if due_d else 1.0 / maxf(0.45, sin(incl)))
	bersaglio.x = clampf(bersaglio.x, -18, 18)
	bersaglio.z = clampf(bersaglio.z, -10, 13)
	_metti_camera()

func _tocco(p: Vector2) -> void:
	var l := luogo_vicino(p)
	if l != "":
		luogo_toccato.emit(l)
		return
	# il mazzetto di carte di un villaggio: apre le carte di quella tribù
	if not due_d:
		var lim := 80.0 * get_viewport().get_visible_rect().size.y / 1080.0
		for g in _pos_mazzetto.size():
			var q: Vector3 = _pos_mazzetto[g]
			if not cam.is_position_behind(q) and cam.unproject_position(q).distance_to(p) < lim:
				mazzo_toccato.emit(g)
				return

## Gli anelli di un luogo (con l'espansione alcuni stanno sulla mappa sovrapposta).
func anelli(l: String) -> Array:
	if esp and Dati.LUOGHI_ESP.has(l):
		return Dati.LUOGHI_ESP[l]
	return Dati.LUOGHI[l]["p"]

func centro(l: String):
	if esp and Dati.CENTRO_ESP.has(l):
		return Dati.CENTRO_ESP[l]
	return Dati.CENTRO.get(l)

func posto_edif(i: int) -> Array:
	return Dati.POSTO_EDIF_ESP[i] if esp else Dati.POSTO_EDIF[i]

## Chi possiede una bottega (o -1).
func padrone_bottega(l: String) -> int:
	if ultimo_S.is_empty() or not Dati.BOTTEGHE.has(l):
		return -1
	for g in S_n:
		if ultimo_S["G"][g]["edifici"].has(int(Dati.BOTTEGHE[l][0])):
			return g
	return -1

## Gli anelli delle botteghe stanno nel villaggio del padrone, sopra le capanne costruite.
func pos_bottega(l: String, k: int) -> Vector3:
	var g := padrone_bottega(l)
	if g < 0:
		return Vector3(0, -9, 0)
	var quale := ["bott24", "bott26", "bott27"].find(l)
	return nel_lotto(g, 560 + k * 105, 640 - quale * 0 + (quale % 2) * 0, 0.07)

func punti_luogo(l: String) -> Array:
	var out: Array = []
	if l.begins_with("bott"):
		for k in 3:
			out.append(pos_bottega(l, k) + Vector3(0, 0.2, 0))
		return out
	var cc = centro(l)
	if cc != null:
		out.append(mondo(cc[0], cc[1], 0.2))
	var pp: Array = anelli(l)
	for i in mini(pp.size(), 7):
		out.append(mondo(pp[i][0], pp[i][1], 0.2))
	if l.begins_with("carta"):
		var c: Array = Dati.POSTO_CARTA[int(l.substr(5))]
		out.append(mondo(c[0], c[1], 0.1))
	return out

func luogo_vicino(p: Vector2) -> String:
	var best := ""
	var bd := 95.0 * get_viewport().get_visible_rect().size.y / 1080.0
	var lista: Array = evidenziati if not evidenziati.is_empty() else []
	for l in lista:
		for q in punti_luogo(l):
			if cam.is_position_behind(q):
				continue
			var d := cam.unproject_position(q).distance_to(p)
			if d < bd:
				bd = d
				best = l
	return best

func a_schermo(l: String) -> Vector2:
	var q: Vector3 = punti_luogo(l)[0]
	return cam.unproject_position(q)

# ------------------------------------------------------------------ luoghi scelti
func evidenzia(lista: Array, scelto := "") -> void:
	evidenziati = lista
	for s in segni:
		s.queue_free()
	segni = []
	for l in lista:
		if str(l).begins_with("bott"):
			var tb := TorusMesh.new()
			tb.outer_radius = 0.62
			tb.inner_radius = 0.54
			var mb := StandardMaterial3D.new()
			mb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mb.albedo_color = Color(1.0, 1.0, 1.0) if l == scelto else Color(1.0, 0.86, 0.25)
			mb.no_depth_test = true
			mb.render_priority = 5
			var mib := pezzo(tb, mb, pos_bottega(l, 1) + Vector3(0, 0.05, 0), partita)
			mib.scale = Vector3(1.4, 1, 1.4)
			segni.append(mib)
			continue
		var grande: bool = centro(l) != null and int(Dati.LUOGHI[l]["cap"]) != 1 and l != "capanna" and l != "commerciante"
		var t := TorusMesh.new()
		t.outer_radius = 1.05 if grande else 0.42
		t.inner_radius = t.outer_radius - (0.09 if grande else 0.07)
		t.rings = 28
		t.ring_segments = 6
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 1.0, 1.0) if l == scelto else Color(1.0, 0.86, 0.25)
		m.no_depth_test = true
		m.render_priority = 5
		var pos: Vector3
		if grande:
			var cg: Array = centro(l)
			pos = mondo(cg[0], cg[1], 0.12)
		else:
			var q: Array = anelli(l)[0]
			pos = mondo(q[0], q[1], 0.1)
			if l == "capanna" or l == "commerciante":
				var a2: Array = anelli(l)
				pos = mondo((a2[0][0] + a2[1][0]) / 2.0, (a2[0][1] + a2[1][1]) / 2.0, 0.1)
				t.outer_radius = 0.62
				t.inner_radius = 0.54
		var mi := pezzo(t, m, pos, partita)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("base", 1.0)
		segni.append(mi)

func _process(d: float) -> void:
	tempo += d
	var k := 1.0 + 0.07 * sin(tempo * 4.0)
	for s in segni:
		s.scale = Vector3(k, 1, k)
	if fermo_camera:
		imb += d * 0.05
		_metti_camera()
	var vp := get_viewport().get_visible_rect().size
	if vp != _ultima_dim:
		_ultima_dim = vp
		_metti_camera()

# ------------------------------------------------------------------ partita
func prepara(S: Dictionary) -> void:
	for c in partita.get_children():
		c.queue_free()
	segni = []
	evidenziati = []
	minis = []
	lotti = []
	posti = {}
	_carte_nodi = []
	_pile_nodi = []
	S_n = int(S["n"])
	colori = []
	imposta_espansione(bool(S.get("esp", false)))
	ultimo_S = S
	for l in Dati.ORDINE_ESP:
		posti[l] = []
	for i in S_n:
		colori.append(Dati.COLORI[int(S["G"][i]["col"])])
		minis.append([])
	# i villaggi ai lati del tabellone: la mappetta di ogni tribù su uno zoccolo del suo colore
	lotti = []
	_villaggi = []
	_firme = []
	_nomi = []
	_pos_mazzetto = []
	_fila_nodi = {}
	villaggi_nodo = Node3D.new()
	villaggi_nodo.visible = not due_d
	partita.add_child(villaggi_nodo)
	dadi_nodo = Node3D.new()
	partita.add_child(dadi_nodo)
	var meta := int(ceil(S_n / 2.0))
	for i in S_n:
		var sx := i < meta
		var sul_lato := meta if sx else S_n - meta
		var k := i if sx else i - meta
		var z := (k - (sul_lato - 1) / 2.0) * (PP + 0.3)
		var x := Dati.LARG * U / 2 + 0.5 + PL / 2
		var c := Vector3(-x if sx else x, 0, z)
		lotti.append(c)
		var zoccolo := BoxMesh.new()
		zoccolo.size = Vector3(PL + 0.2, 0.5, PP + 0.2)
		pezzo(zoccolo, mat(colori[i].darkened(0.2)), c + Vector3(0, -0.2, 0), villaggi_nodo)
		var sopra := PlaneMesh.new()
		sopra.size = Vector2(PP, PL)
		pezzo(sopra, mat_tex("res://assets/img/villaggio.jpg"), c + Vector3(0, 0.055, 0), villaggi_nodo).rotation_degrees.y = 90
		var nome := Label3D.new()
		nome.font = UI.font_titoli
		nome.font_size = 110
		nome.pixel_size = 0.0048
		nome.no_depth_test = true
		nome.outline_size = 26
		nome.outline_modulate = Color(0.1, 0.06, 0.03)
		nome.rotation_degrees.x = -90
		nome.position = c + Vector3(-PL * 0.2, 0.07, PP / 2 - 0.3)
		villaggi_nodo.add_child(nome)
		_nomi.append(nome)
		_pos_mazzetto.append(Vector3(0, -99, 0))
		var vn := Node3D.new()
		villaggi_nodo.add_child(vn)
		_villaggi.append(vn)
		_firme.append("")
	_segnalini = Node3D.new()
	partita.add_child(_segnalini)
	aggiorna(S, false)

func _crea_mini(g: int) -> Mini:
	var mn := Mini.new()
	mn.g = g
	mn.tavolo = self
	mn.donna = e_donna(minis[g].size())
	partita.add_child(mn)
	mn.costruisci(colori[g])
	mn.vista_2d(due_d)
	minis[g].append(mn)
	return mn

## A sinistra le prime tribù, a destra le altre (come le plance ai lati dello schermo).
func a_sinistra(g: int) -> bool:
	return g < int(ceil(S_n / 2.0))

func nel_lotto(g: int, u: float, v: float, su := 0.06) -> Vector3:
	var c: Vector3 = lotti[g]
	return Vector3(c.x + (u / 1000.0 - 0.5) * PL, su, c.z + (v / 1000.0 - 0.5) * PP)     # u e v da 0 a 1000

func pos_casa(g: int, i: int) -> Vector3:
	var c: Array = CASA[i % CASA.size()]
	return nel_lotto(g, c[0], c[1], 0.06)

## Ogni tribù comincia con 3 uomini e 2 donne; i nuovi nati si alternano.
static func e_donna(i: int) -> bool:
	return i in [3, 4, 6, 8]

## Un lavoratore libero della tribù; per la capanna si chiede prima un uomo e poi una donna.
func _libero(g: int, donna = null) -> Mini:
	for passo in 2:
		for mn in minis[g]:
			if mn.dove == "" and (donna == null or passo == 1 or mn.donna == donna):
				return mn
	return null

## La quota più alta del terreno sotto un rettangolo (per appoggiare le carte senza che affondino).
func quota_max(px: float, py: float, w: float, h: float) -> float:
	var q := 0.0
	for i in 5:
		for j in 5:
			q = maxf(q, quota(px + (i / 4.0 - 0.5) * w, py + (j / 4.0 - 0.5) * h))
	return q

func pos_posto(l: String, k: int) -> Vector3:
	if l.begins_with("bott"):
		return pos_bottega(l, k)
	var pp: Array = anelli(l)
	var q: Array = pp[k % pp.size()]
	if l.begins_with("edif"):
		# in piedi sopra la pila di tessere, non dentro
		var c: Array = posto_edif(int(l.substr(4)))
		return Vector3((c[0] - Dati.LARG / 2) * U, 0.035 * int(_alt_pile.get(int(l.substr(4)), 0)) + 0.02, (c[1] - Dati.ALT / 2) * U + 0.25)
	if l.begins_with("carta"):
		var cc: Array = Dati.POSTO_CARTA[int(l.substr(5))]
		return mondo(q[0], q[1]) * Vector3(1, 0, 1) + Vector3(0, quota_max(cc[0], cc[1], cc[2], cc[3]) * scala_y + 0.06, 0)
	return mondo(q[0], q[1], 0.02)

## Porta le miniature dove dice lo stato: chi è piazzato va all'anello, gli altri tornano al villaggio.
func sincronizza(S: Dictionary, anim: bool) -> float:
	var durata := 0.0
	for g in S_n:
		var lav := int(S["G"][g]["lav"])
		while minis[g].size() < lav:
			var mn := _crea_mini(g)
			mn.position = pos_casa(g, minis[g].size() - 1)
			if anim and minis[g].size() > 5:
				mn.position = mondo(815, 960, 0.02) if esp else mondo(930, 1090, 0.02)     # nasce alla capanna
		var luoghi: Array = Dati.ORDINE_ESP if esp else Dati.ORDINE_LUOGHI
		for l in luoghi:
			var voluti: int = S["occ"][l].count(g)
			var qui: Array = minis[g].filter(func(x): return x.dove == l)
			while qui.size() > voluti:
				var mn: Mini = qui.pop_back()
				posti[l][posti[l].find(mn)] = null
				mn.dove = ""
		for l in luoghi:
			var voluti: int = S["occ"][l].count(g)
			var qui: int = minis[g].filter(func(x): return x.dove == l).size()
			while qui < voluti:
				var libero: Mini = _libero(g, (qui == 1) if l == "capanna" or l == "commerciante" else null)
				if libero == null:
					break
				var k: int = posti[l].find(null)
				if k < 0:
					k = posti[l].size()
					posti[l].append(null)
				posti[l][k] = libero
				libero.dove = l
				libero.slot = k
				qui += 1
		for i in minis[g].size():
			var mn: Mini = minis[g][i]
			var dest := pos_posto(mn.dove, mn.slot) if mn.dove != "" else pos_casa(g, i)
			if mn.dove == "":
				dest.y = 0.02
			if mn.arrivo.distance_to(dest) > 0.05 or mn.position.distance_to(dest) > 0.05 and mn.t >= 1.0:
				var dd := mn.vai(dest, anim)
				durata = maxf(durata, dd)
	return durata

func riposiziona() -> void:
	for g in minis.size():
		for i in minis[g].size():
			var mn: Mini = minis[g][i]
			var dest := pos_posto(mn.dove, mn.slot) if mn.dove != "" else pos_casa(g, i)
			mn.vai(dest, false)

## Manda n miniature libere del giocatore in un luogo (camminando).
func manda(g: int, l: String, n: int) -> float:
	var dur := 0.0
	for k in n:
		var libero: Mini = _libero(g, (k == 1) if l == "capanna" or l == "commerciante" else null)
		if libero == null:
			break
		var posto: int = posti[l].find(null)
		if posto < 0:
			posto = posti[l].size()
			posti[l].append(null)
		posti[l][posto] = libero
		libero.dove = l
		libero.slot = posto
		dur = maxf(dur, libero.vai(pos_posto(l, posto), true))
	return dur

## Richiama al villaggio le miniature del giocatore che stanno in un luogo.
func richiama(g: int, l: String) -> float:
	var dur := 0.0
	for i in minis[g].size():
		var mn: Mini = minis[g][i]
		if mn.dove == l:
			var k: int = posti[l].find(mn)
			if k >= 0:
				posti[l][k] = null
			mn.dove = ""
			dur = maxf(dur, mn.vai(pos_casa(g, i), true))
	return dur

## Le miniature del giocatore in quel luogo fanno il loro lavoro. Restituisce la durata.
func lavora(g: int, l: String) -> float:
	var nome: String = LAVORO.get(l, "esulta")
	var dur := 0.0
	for mn in minis[g]:
		if mn.dove == l:
			dur = maxf(dur, mn.lavora(nome, l))
	if l == "caccia":
		caccia(g)
	return dur

func esulta(g: int) -> void:
	for mn in minis[g]:
		if mn.dove == "":
			mn.lavora("esulta", "")

func carta_piana(percorso: String, dim: Vector2, pos: Vector3) -> MeshInstance3D:
	var q := PlaneMesh.new()
	q.size = dim
	var mi := pezzo(q, mat_tex(percorso), pos, partita)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func aggiorna(S: Dictionary, anim := true) -> float:
	ultimo_S = S
	# carte Civiltà sul tabellone: quelle rimaste scorrono verso destra, le nuove arrivano da fuori, a destra
	for n in _carte_nodi:
		n.queue_free()
	_carte_nodi = []
	var pm := Vector3(Dati.LARG * U / 2 + 1.3, 0.3, -7.0)
	var vive := {}
	for i in S["fila"].size():
		var id := int(S["fila"][i])
		if id < 0:
			continue
		vive[id] = true
		var c: Array = Dati.POSTO_CARTA[i]
		var dest := mondo(c[0], c[1]) * Vector3(1, 0, 1) + Vector3(0, quota_max(c[0], c[1], c[2], c[3]) * scala_y + 0.04, 0)
		var nodo: MeshInstance3D = _fila_nodi.get(id)
		var nuova := nodo == null or not is_instance_valid(nodo)
		if nuova:
			nodo = carta_piana("res://assets/img/carte/c%d.jpg" % id, Vector2(c[2] * U, c[3] * U), pm if anim else dest)
			_fila_nodi[id] = nodo
		if nodo.position.distance_to(dest) > 0.02 and nodo.get_meta("dest", Vector3.INF) != dest:
			nodo.set_meta("dest", dest)
			if anim:
				var tw := nodo.create_tween()
				tw.tween_interval((S["fila"].size() - 1 - i) * 0.15 / velocita)
				if nuova:
					tw.tween_property(nodo, "position", Vector3(pm.x, 2.6, pm.z), 0.2 / velocita)
					tw.tween_property(nodo, "position", Vector3(dest.x, 2.6, dest.z), 0.55 / velocita).set_trans(Tween.TRANS_SINE)
				tw.tween_property(nodo, "position", dest, 0.4 / velocita).set_trans(Tween.TRANS_SINE)
			else:
				nodo.position = dest
	for id in _fila_nodi.keys():
		if not vive.has(id):
			if is_instance_valid(_fila_nodi[id]):
				_fila_nodi[id].queue_free()
			_fila_nodi.erase(id)
	# pile delle capanne
	for n in _pile_nodi:
		n.queue_free()
	_pile_nodi = []
	for i in S["pile"].size():
		var pila: Array = S["pile"][i]
		_alt_pile[i] = pila.size()
		if pila.is_empty():
			continue
		var c: Array = posto_edif(i)
		var bx := BoxMesh.new()
		bx.size = Vector3(c[2] * U, 0.035 * pila.size(), c[3] * U)
		var p0 := Vector3((c[0] - Dati.LARG / 2) * U, bx.size.y / 2, (c[1] - Dati.ALT / 2) * U)
		_pile_nodi.append(pezzo(bx, mat(Color(0.78, 0.62, 0.3)), p0, partita))
		_pile_nodi.append(carta_piana("res://assets/img/edifici/e%d.jpg" % int(Dati.EDIFICI[int(pila.back())][0]), Vector2(c[2] * U, c[3] * U), p0 + Vector3(0, bx.size.y / 2 + 0.004, 0)))
		# quante tessere restano nella pila: il numero disteso sul tabellone, subito dietro
		var np := numero3d(str(pila.size()), Vector3(p0.x, 0.12, p0.z - c[3] * U / 2 - 0.32), partita, 110, Color(1.0, 0.9, 0.55) if pila.size() > 2 else Color(1.0, 0.45, 0.3))
		np.no_depth_test = true
		_pile_nodi.append(np)
	# segnalini dei punti e del cibo, villaggi
	for c in _segnalini.get_children():
		c.queue_free()
	for g in S_n:
		var gg: Dictionary = S["G"][g]
		var col: Color = colori[g]
		var cil := CylinderMesh.new()
		cil.top_radius = 0.15
		cil.bottom_radius = 0.17
		cil.height = 0.14
		cil.radial_segments = 14
		var pp := Dati.pos_punti(int(gg["pv"]))
		var sfas := Vector2((g % 2) * 0.2 - 0.1, (g / 2) * 0.2 - 0.1)
		pezzo(cil, mat(col), Vector3((pp.x - Dati.LARG / 2) * U + sfas.x, 0.08, (pp.y - Dati.ALT / 2) * U + sfas.y), _segnalini)
		var cubo := BoxMesh.new()
		cubo.size = Vector3(0.3, 0.3, 0.3)
		var pc := Dati.pos_campo(int(gg["campo"]))
		pezzo(cubo, mat(col), Vector3((pc.x - Dati.LARG / 2) * U - 0.17 + (g % 2) * 0.34, 0.16, (pc.y - Dati.ALT / 2) * U - 0.17 + int(g / 2) * 0.34), _segnalini)
		if esp:
			# segnalino sulla lastra degli scambi
			var ps: Array = Dati.POS_SCAMBIO[clampi(int(gg.get("scambio", 0)), 0, 10)]
			var dischetto := CylinderMesh.new()
			dischetto.top_radius = 0.13
			dischetto.bottom_radius = 0.14
			dischetto.height = 0.12
			dischetto.radial_segments = 12
			var ang := g * TAU / maxf(1.0, S_n)
			pezzo(dischetto, mat(col), mondo(ps[0], ps[1], 0.07) + Vector3(cos(ang), 0, sin(ang)) * 0.16, _segnalini)
		var att = S["attesa"]
		var di_turno: bool = att != null and str(att["tipo"]) != "fine" and int(att.get("g", -1)) == g
		_villaggio(g, gg, int(S["primo"]) == g, di_turno)
	return sincronizza(S, anim)

## Un numero accanto ai mucchi: inclinato verso chi guarda dal lato dei giocatori, fermo (non segue la camera).
func numero3d(t: String, pos: Vector3, padre: Node, px := 120, col := Color.WHITE) -> Label3D:
	var l := Label3D.new()
	l.text = t
	l.font = UI.font_grassetto
	l.font_size = px
	l.pixel_size = 0.0062
	l.modulate = col
	l.outline_size = 30
	l.outline_modulate = Color(0.08, 0.05, 0.02)
	l.rotation_degrees.x = -90       # disteso sulla plancia: non segue la camera
	l.position = pos
	padre.add_child(l)
	return l

## Una pedina cibo originale (1, 2, 5 o 10): gettone spesso con il suo disegno sopra.
func gettone_cibo(v: int, raggio := 0.3) -> Node3D:
	var n := Node3D.new()
	var c := CylinderMesh.new()
	c.top_radius = raggio
	c.bottom_radius = raggio
	c.height = 0.1
	c.radial_segments = 20
	pezzo(c, mat({1: Color(0.12, 0.25, 0.08), 2: Color(0.35, 0.2, 0.08), 5: Color(0.2, 0.35, 0.42), 10: Color(0.35, 0.1, 0.05)}[v]), Vector3(0, 0.05, 0), n)
	var q := PlaneMesh.new()
	q.size = Vector2(raggio * 2, raggio * 2)
	var m := mat_tex("res://assets/img/gettoni/cibo%d.png" % v)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	pezzo(q, m, Vector3(0, 0.102, 0), n).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.set_meta("alt", 0.1)
	return n

static func tagli_cibo(n: int) -> Array:
	var out: Array = []
	for v in [10, 5, 2, 1]:
		while n >= v:
			out.append(v)
			n -= v
	return out

## Dove stanno le cose nel villaggio (u, v da 0 a 1000: larghezza e profondità della plancia).
const MUCCHI := {"cibo": [130, 330], "l": [110, 500], "a": [290, 500], "p": [470, 500], "o": [650, 500]}
const SCALA_RIS := 2.6

## Il villaggio 3D della tribù. In alto i lavoratori a casa, poi il cibo, la fila delle risorse (ognuna nel suo riquadro con il numero),
## in basso le capanne costruite; a destra il mazzetto delle carte e le tre caselle degli attrezzi; i punti nell'angolo in basso a destra.
func _villaggio(g: int, gg: Dictionary, primo: bool, di_turno := false) -> void:
	var firma := JSON.stringify([gg["cibo"], gg["l"], gg["a"], gg["p"], gg["o"], gg["attrezzi"], gg["usati"], gg["unici"], gg["edifici"].size(), gg["carte"].size(), primo, gg["pv"], gg["campo"], di_turno, gg["jolly"], gg.get("d", 0), gg.get("jolly1", 0)])
	if _firme[g] == firma:
		return
	_firme[g] = firma
	var nome: Label3D = _nomi[g]
	nome.text = "%s%s" % [gg["nome"], " (capo)" if primo else ""]
	nome.modulate = Color(1, 1, 0.85) if di_turno else colori[g].lightened(0.5)
	nome.scale = Vector3.ONE * (1.15 if di_turno else 0.95)
	var vn: Node3D = _villaggi[g]
	for c in vn.get_children():
		c.queue_free()
	# punti: solo il numero, nell'angolo in basso a destra
	numero3d(str(int(gg["pv"])), nel_lotto(g, 890, 935, 0.075), vn, 190, Color(1.0, 0.85, 0.3))
	# cibo: le pedine originali impilate per taglio, con il totale davanti
	numero3d(str(int(gg["cibo"])), nel_lotto(g, 75, MUCCHI["cibo"][1] + 10, 0.075), vn, 130, Color(0.8, 1.0, 0.6))
	var col_i := 0
	var prec := -1
	var alto := 0
	for v in tagli_cibo(int(gg["cibo"])):
		if prec != -1 and (v != prec or alto >= 4):
			col_i += 1
			alto = 0
		prec = v
		var t := gettone_cibo(v, 0.3)
		t.position = nel_lotto(g, 200 + col_i * 118, MUCCHI["cibo"][1], 0.08 + alto * 0.1)
		t.rotation_degrees.y = alto * 23
		vn.add_child(t)
		alto += 1
	# risorse: quattro riquadri in fila, il mucchio dentro e il numero davanti (grigio se non ne ho)
	for r in Dati.RIS:
		var n := int(gg[r])
		var centro := nel_lotto(g, MUCCHI[r][0], MUCCHI[r][1], 0.066)
		var campione := blocco_risorsa(r, 1.0)
		var dim: Vector3 = campione.get_meta("dim") * SCALA_RIS
		campione.free()
		for k in mini(n, 10):
			var b := blocco_risorsa(r, SCALA_RIS)
			var piano := int(k / 2)
			var lato := (k % 2) - 0.5
			if r == "p":
				b.position = centro + Vector3(lato * dim.x * 1.05, 0.02 + dim.y / 2 + piano * dim.y, -0.2)
			else:
				b.rotation_degrees.y = 90
				b.position = centro + Vector3(lato * dim.z * 1.25, 0.02 + dim.y / 2 + piano * dim.y, -0.2 + (piano % 2) * 0.04)
			vn.add_child(b)
		numero3d(str(n), Vector3(centro.x, 0.075, centro.z + 0.5), vn, 125, Color.WHITE if n > 0 else Color(0.6, 0.55, 0.48))
	if int(gg["jolly"]) > 0:
		numero3d("2 a scelta" if int(gg["jolly"]) == 1 else "2 a scelta x%d" % int(gg["jolly"]), nel_lotto(g, 385, 610, 0.075), vn, 62, Color(0.75, 1.0, 0.65))
	if int(gg.get("jolly1", 0)) > 0:
		numero3d("%d a scelta" % int(gg["jolly1"]), nel_lotto(g, 160, 610, 0.075), vn, 62, Color(0.75, 1.0, 0.65))
	if esp:
		# denti: zanne bianche distese accanto al cibo, con il numero
		var nd := int(gg.get("d", 0))
		# una fila di zanne distese, affiancate, con la punta verso chi guarda
		for k in mini(nd, 4):
			var z := dente3d()
			z.position = nel_lotto(g, 650 + k * 48, 330, 0.066)
			z.rotation_degrees.y = -90 + (k % 2) * 8 - 4
			z.scale = Vector3.ONE * 1.45
			vn.add_child(z)
		numero3d(str(nd), nel_lotto(g, 722, 440, 0.075), vn, 120, Color(0.98, 0.95, 0.86) if nd > 0 else Color(0.6, 0.55, 0.48))
	# carte Civiltà: il mazzetto in alto a destra (toccandolo si aprono le carte)
	var nc: int = gg["carte"].size()
	_pos_mazzetto[g] = Vector3(0, -99, 0)
	var pmz := nel_lotto(g, 880, 150, 0.066)
	if nc > 0:
		var bx := BoxMesh.new()
		bx.size = Vector3(1.0, 0.025 * nc, 1.5)
		var p := pmz + Vector3(0, bx.size.y / 2, 0)
		pezzo(bx, mat(Color(0.75, 0.6, 0.3)), p, vn)
		var q := PlaneMesh.new()
		q.size = Vector2(1.0, 1.5)
		pezzo(q, mat_tex("res://assets/img/carte/dorso.jpg"), p + Vector3(0, bx.size.y / 2 + 0.004, 0), vn)
		numero3d(str(nc), p + Vector3(0, bx.size.y / 2 + 0.012, 0.2), vn, 130, Color(1.0, 0.9, 0.55))
		_pos_mazzetto[g] = p
	# attrezzi: tre caselle grandi una sotto l'altra, sotto le carte; la pedina è scura se già usata in questo round
	for k in 3:
		var pc := nel_lotto(g, 880, 345 + k * 130, 0.066)
		if k < gg["attrezzi"].size():
			var usato: bool = gg["usati"][k] if k < gg["usati"].size() else false
			_pedina_attrezzo(int(gg["attrezzi"][k]), usato, pc + Vector3(0, 0.05, 0), 0.9, vn)
	for k in gg["unici"].size():
		_pedina_attrezzo(int(gg["unici"][k]), false, nel_lotto(g, 880, 735 + k * 75, 0.1), 0.55, vn)
	# capanne costruite: solo capanne tonde, in file sfalsate in basso
	if ResourceLoader.exists("res://assets/modelli/capanna.glb"):
		var scena: PackedScene = load("res://assets/modelli/capanna.glb")
		var quante: int = gg["edifici"].size()
		var per_fila := 4 if quante <= 12 else 5
		var sc := 0.58 if quante <= 8 else (0.5 if quante <= 12 else 0.42)
		for k in quante:
			var m3: Node3D = scena.instantiate()
			m3.scale = Vector3(sc, sc, sc)
			m3.rotation_degrees.y = float((k * 53) % 60)
			var fila := int(k / per_fila)
			m3.position = nel_lotto(g, 105 + (k % per_fila) * (720.0 / per_fila) + (fila % 2) * 50, 730 + fila * (105 if quante <= 8 else 88), 0.872 * sc + 0.04)
			vn.add_child(m3)
	if primo:
		# il capo ha il totem accanto ai suoi
		var palo := CylinderMesh.new()
		palo.top_radius = 0.08
		palo.bottom_radius = 0.1
		palo.height = 1.0
		pezzo(palo, mat(Color(0.8, 0.42, 0.1)), nel_lotto(g, 45, 60, 0.55), vn)
		var testa := SphereMesh.new()
		testa.radius = 0.18
		testa.height = 0.36
		pezzo(testa, mat(Color(0.85, 0.6, 0.15)), nel_lotto(g, 45, 60, 1.15), vn)

## Un dente (monile): una zanna d'avorio ricurva e affusolata, distesa sul fianco, con la radice più scura.
var _mesh_dente: ArrayMesh = null

func dente3d() -> Node3D:
	if _mesh_dente == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var passi := 14
		var giri := 10
		var lung := 0.62
		var anelli_p: Array = []
		for i in passi + 1:
			var t := float(i) / passi
			var ang := t * 1.15                         # quanto si curva
			var r := 0.7 * lung / 1.15
			var centro := Vector3(r * sin(ang), 0, r * (1.0 - cos(ang))) - Vector3(lung * 0.35, 0, 0.08)
			var tang := Vector3(cos(ang), 0, sin(ang))
			var raggio := lerpf(0.105, 0.008, pow(t, 0.9))
			var col := Color(0.62, 0.52, 0.38).lerp(Color(0.98, 0.95, 0.86), clampf(t * 3.0, 0, 1))
			anelli_p.append([centro, tang, raggio, col])
		for i in passi:
			for k in giri:
				var quad := []
				for d in [[0, 0], [1, 0], [1, 1], [0, 1]]:
					var a0: Array = anelli_p[i + d[0]]
					var phi := float(k + d[1]) / giri * TAU
					var lato: Vector3 = Vector3.UP.cross(a0[1]).normalized()
					var nrm: Vector3 = (lato * cos(phi) + Vector3.UP * sin(phi)).normalized()
					quad.append([a0[0] + nrm * float(a0[2]), nrm, a0[3]])
				for idx in [0, 2, 1, 0, 3, 2]:
					st.set_color(quad[idx][2])
					st.set_normal(quad[idx][1])
					st.add_vertex(quad[idx][0])
		_mesh_dente = st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh_dente
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(1.0, 0.98, 0.92)
	m.roughness = 0.4
	m.metallic_specular = 0.45
	m.emission_enabled = true
	m.emission = Color(0.32, 0.29, 0.22)
	mi.material_override = m
	var n := Node3D.new()
	n.add_child(mi)
	mi.position.y = 0.105
	return n

func _pedina_attrezzo(v: int, usato: bool, pos: Vector3, lato: float, padre: Node) -> void:
	var bx := BoxMesh.new()
	bx.size = Vector3(lato, 0.08, lato)
	pezzo(bx, mat(Color(0.3, 0.26, 0.2) if usato else Color(0.7, 0.42, 0.1)), pos, padre)
	var q := PlaneMesh.new()
	q.size = Vector2(lato, lato)
	var m := mat_tex("res://assets/img/gettoni/attrezzo%d.jpg" % clampi(v, 1, 4))
	if usato:
		m.albedo_color = Color(0.4, 0.4, 0.4)
	pezzo(q, m, pos + Vector3(0, 0.042, 0), padre).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ------------------------------------------------------------------ dadi e raccolto in 3D
func pulisci_dadi() -> void:
	if dadi_nodo != null and is_instance_valid(dadi_nodo):
		for c in dadi_nodo.get_children():
			c.queue_free()

func _dado3d(v: int, lato := 0.55) -> Node3D:
	var n := Node3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3(lato, lato, lato)
	pezzo(bx, mat(Color(0.66, 0.62, 0.52), 0.8), Vector3.ZERO, n)
	var punti := {1: [[0.5, 0.5]], 2: [[0.27, 0.27], [0.73, 0.73]], 3: [[0.25, 0.25], [0.5, 0.5], [0.75, 0.75]],
		4: [[0.27, 0.27], [0.73, 0.27], [0.27, 0.73], [0.73, 0.73]], 5: [[0.25, 0.25], [0.75, 0.25], [0.5, 0.5], [0.25, 0.75], [0.75, 0.75]],
		6: [[0.28, 0.22], [0.72, 0.22], [0.28, 0.5], [0.72, 0.5], [0.28, 0.78], [0.72, 0.78]]}
	var nero := mat(Color(0.08, 0.05, 0.03))
	for p in punti[clampi(v, 1, 6)]:
		var c := CylinderMesh.new()
		c.top_radius = lato * 0.085
		c.bottom_radius = lato * 0.085
		c.height = 0.012
		c.radial_segments = 10
		pezzo(c, nero, Vector3((p[0] - 0.5) * lato, lato / 2 + 0.004, (p[1] - 0.5) * lato), n)
	return n

## Il vassoio dei dadi: una scatola di legno scuro sollevata sopra il luogo, così dadi e raccolto non si confondono con la mappa.
## A sinistra i dadi, al centro la freccia, a destra le risorse guadagnate.
const VASSOIO := Vector3(6.6, 0.12, 2.0)

func tira_dadi(l: String, valori: Array) -> float:
	if _tw_dadi != null and _tw_dadi.is_valid():
		_tw_dadi.kill()
	pulisci_dadi()
	var c: Array = Dati.CENTRO[l] if Dati.CENTRO.has(l) else [1450, 990]
	var cx: float = clampf((c[0] - Dati.LARG / 2) * U, -Dati.LARG * U / 2 + VASSOIO.x / 2 + 0.3, Dati.LARG * U / 2 - VASSOIO.x / 2 - 0.3)
	var cz: float = (c[1] - Dati.ALT / 2) * U + 1.6
	var alto := 0.0
	for dx in [-3.0, -1.5, 0.0, 1.5, 3.0]:
		for dz in [-1.0, 0.0, 1.0]:
			alto = maxf(alto, suolo(cx + dx, cz + dz))
	var base := Vector3(cx, alto + (1.7 if l == "foresta" else 0.3), cz)       # nella foresta sopra le chiome
	var legno := mat(Color(0.2, 0.12, 0.06))
	var fondo := BoxMesh.new()
	fondo.size = VASSOIO
	pezzo(fondo, mat(Color(0.34, 0.2, 0.1)), base, dadi_nodo)
	for bordo in [[Vector3(VASSOIO.x + 0.2, 0.34, 0.1), Vector3(0, 0.11, -VASSOIO.z / 2)], [Vector3(VASSOIO.x + 0.2, 0.34, 0.1), Vector3(0, 0.11, VASSOIO.z / 2)],
			[Vector3(0.1, 0.34, VASSOIO.z), Vector3(-VASSOIO.x / 2 - 0.05, 0.11, 0)], [Vector3(0.1, 0.34, VASSOIO.z), Vector3(VASSOIO.x / 2 + 0.05, 0.11, 0)]]:
		var bm := BoxMesh.new()
		bm.size = bordo[0]
		pezzo(bm, legno, base + bordo[1], dadi_nodo)
	var n := valori.size()
	var per_riga := 4 if n > 3 else 3
	var passo := 0.62
	for i in n:
		var d := _dado3d(int(valori[i]), 0.5)
		var righe := int((n - 1) / per_riga) + 1
		var fine := base + Vector3(-VASSOIO.x / 2 + 0.5 + (i % per_riga) * passo, 0.31, (int(i / per_riga) - (righe - 1) / 2.0) * passo)
		d.position = fine + Vector3(randf() - 0.5, 3.0 + randf(), randf() - 0.5)
		d.rotation = Vector3(randf() * 6.0, randf() * 6.0, randf() * 6.0)
		dadi_nodo.add_child(d)
		var tw := d.create_tween().set_parallel(true)
		tw.tween_property(d, "position", fine, 0.55 / velocita).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT).set_delay(i * 0.05)
		tw.tween_property(d, "rotation", Vector3(0, (randf() - 0.5) * 0.4, 0), 0.5 / velocita).set_delay(i * 0.05)
	_dadi_fine = base + Vector3(-VASSOIO.x / 2 + 0.5 + per_riga * passo, 0.06, 0)
	return 0.9 / velocita

## Dopo il tiro: nel vassoio una freccia e le risorse guadagnate in 3D, ravvicinate, che poi vanno al villaggio della tribù.
func mostra_raccolto(g: int, ris: String, n: int) -> float:
	if dadi_nodo == null or not is_instance_valid(dadi_nodo):
		return 0.0
	var ocra := mat(Color(0.95, 0.75, 0.2))
	ocra.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var asta := BoxMesh.new()
	asta.size = Vector3(0.4, 0.1, 0.18)
	pezzo(asta, ocra, _dadi_fine + Vector3(0.15, 0.1, 0), dadi_nodo)
	var punta := PrismMesh.new()
	punta.size = Vector3(0.46, 0.34, 0.1)
	var pn := pezzo(punta, ocra, _dadi_fine + Vector3(0.5, 0.1, 0), dadi_nodo)
	pn.rotation_degrees = Vector3(90, 0, -90)
	var pezzi: Array = []
	if ris == "cibo":
		for v in tagli_cibo(n):
			pezzi.append(gettone_cibo(v, 0.3))
	else:
		for k in mini(n, 14):
			pezzi.append(blocco_risorsa(ris, 2.6))
	var inizio := _dadi_fine + Vector3(1.0, 0.0, 0)
	if pezzi.is_empty():
		# niente: una croce rossa al posto delle risorse
		var rosso := mat(Color(0.85, 0.15, 0.1))
		for giro in [45.0, -45.0]:
			var b := BoxMesh.new()
			b.size = Vector3(0.7, 0.1, 0.14)
			pezzo(b, rosso, inizio + Vector3(0.3, 0.1, 0), dadi_nodo).rotation_degrees.y = giro
	var dest := Vector3.ZERO
	if g < lotti.size():
		dest = nel_lotto(g, MUCCHI[ris][0], MUCCHI[ris][1], 0.4)
	# vicini fra loro: su due file se sono tanti, quelli in più impilati
	var per_fila := 5
	for k in pezzi.size():
		var nd: Node3D = pezzi[k]
		var fila := int(k / per_fila) % 2
		var piano := int(k / (per_fila * 2))
		if ris != "cibo" and ris != "p":
			nd.rotation_degrees.y = 90
		nd.position = inizio + Vector3((k % per_fila) * 0.42, (0.02 if ris == "cibo" else 0.16) + piano * 0.25, (fila - 0.5) * 0.8 if pezzi.size() > per_fila else 0.0)
		dadi_nodo.add_child(nd)
		if not due_d and g < lotti.size():
			var tw := nd.create_tween()
			tw.tween_interval((1.5 + k * 0.04) / velocita)
			tw.tween_property(nd, "position", Vector3(nd.position.x, 3.6, nd.position.z), 0.2 / velocita)
			tw.tween_property(nd, "position", Vector3(dest.x, 3.6, dest.z), 0.5 / velocita).set_trans(Tween.TRANS_SINE)
			tw.tween_property(nd, "position", dest, 0.2 / velocita)
			tw.tween_callback(nd.queue_free)
	if _tw_dadi != null and _tw_dadi.is_valid():
		_tw_dadi.kill()
	_tw_dadi = dadi_nodo.create_tween()
	_tw_dadi.tween_interval(2.6 / velocita)
	_tw_dadi.tween_callback(pulisci_dadi)
	return 1.6 / velocita

## Una miniatura: il cavernicolo fatto con Meshy (riggato e animato) su una base del colore del giocatore.
class Mini extends Node3D:
	var g := 0
	var donna := false
	var dove := ""
	var slot := 0
	var tavolo: Tavolo
	var modello: Node3D
	var ap: AnimationPlayer
	var base: MeshInstance3D
	var partenza := Vector3.ZERO
	var arrivo := Vector3(999, 0, 0)
	var t := 1.0
	var durata := 1.0
	var attesa := 0.0
	var fine_lavoro := 0.0
	var guarda := 0.0
	var attrezzo: Node3D

	func costruisci(col: Color) -> void:
		var disco := CylinderMesh.new()
		disco.top_radius = 0.26
		disco.bottom_radius = 0.28
		disco.height = 0.06
		disco.radial_segments = 16
		base = MeshInstance3D.new()
		base.mesh = disco
		base.material_override = tavolo.mat(col)
		base.position.y = 0.025
		add_child(base)
		if tavolo.modello_base != null:
			modello = (tavolo.modello_donna if donna else tavolo.modello_base).instantiate()
			var sc := Tavolo.ALT_MINI / 1.7 * (0.95 if donna else 1.0)
			modello.scale = Vector3(sc, sc, sc)
			modello.position.y = 0.05
			add_child(modello)
			ap = modello.find_child("AnimationPlayer", true, false)
			for nome in ["cammina", "fermo", "corri"]:
				if ap and ap.has_animation(nome):
					ap.get_animation(nome).loop_mode = Animation.LOOP_LINEAR
			# pelliccia e pelle tinte del colore della tribù
			var chiave := g * 2 + int(donna)
			if not tavolo.mat_mini.has(chiave):
				for mi in modello.find_children("*", "MeshInstance3D", true, false):
					var orig: Material = mi.mesh.surface_get_material(0)
					if orig is StandardMaterial3D:
						var m: StandardMaterial3D = orig.duplicate()
						m.albedo_color = Color.WHITE.lerp(col, 0.42)
						m.roughness = 1.0
						m.metallic_specular = 0.0
						tavolo.mat_mini[chiave] = m
			for mi in modello.find_children("*", "MeshInstance3D", true, false):
				if tavolo.mat_mini.has(chiave):
					mi.material_override = tavolo.mat_mini[chiave]
			var sk: Skeleton3D = modello.find_child("Skeleton3D", true, false)
			if sk and sk.find_bone("RightHand") >= 0:
				var ba := BoneAttachment3D.new()
				ba.bone_name = "RightHand"
				sk.add_child(ba)
				attrezzo = Node3D.new()
				attrezzo.visible = false
				ba.add_child(attrezzo)
				var manico := CylinderMesh.new()
				manico.top_radius = 2.2
				manico.bottom_radius = 2.2
				manico.height = 62
				manico.radial_segments = 6
				var mm := MeshInstance3D.new()
				mm.mesh = manico
				mm.material_override = tavolo.mat(Color(0.42, 0.26, 0.12))
				mm.rotation_degrees.x = 90
				mm.position = Vector3(0, 6, 22)
				attrezzo.add_child(mm)
				var pietra := BoxMesh.new()
				pietra.size = Vector3(4, 20, 12)
				var pm := MeshInstance3D.new()
				pm.mesh = pietra
				pm.material_override = tavolo.mat(Color(0.7, 0.72, 0.76))
				pm.position = Vector3(0, 10, 50)
				attrezzo.add_child(pm)
			anima("fermo", randf() * 3.0)
		else:
			# senza il modello: una pedina semplice
			var corpo := CapsuleMesh.new()
			corpo.radius = 0.14
			corpo.height = 0.6
			modello = MeshInstance3D.new()
			modello.mesh = corpo
			modello.material_override = tavolo.mat(col)
			modello.position.y = 0.35
			add_child(modello)

	func anima(nome: String, da := 0.0, vel := 1.0) -> void:
		if ap and ap.has_animation(nome):
			ap.play(nome, 0.15, vel)
			if da > 0.0:
				ap.seek(fmod(da, ap.get_animation(nome).length), true)

	func vista_2d(si: bool) -> void:
		if modello:
			modello.visible = not si
		base.scale = Vector3(1.1, 1, 1.1) if si else Vector3.ONE

	## Cammina fino a dest (o ci va subito). Restituisce quanto ci mette.
	func vai(dest: Vector3, anim: bool) -> float:
		arrivo = dest
		fine_lavoro = 0.0
		if attrezzo:
			attrezzo.visible = false
		if not anim or position.distance_to(dest) < 0.05:
			position = dest
			t = 1.0
			anima("fermo", randf() * 3.0)
			return 0.0
		partenza = position
		var d := partenza.distance_to(dest)
		durata = clampf(d / 5.5, 0.5, 2.6) / tavolo.velocita
		attesa = randf() * 0.25
		t = 0.0
		guarda = atan2(dest.x - partenza.x, dest.z - partenza.z)
		anima("corri" if d > 7.0 else "cammina", 0.0, 1.3)
		return durata + attesa

	func lavora(nome: String, luogo: String) -> float:
		if ap == null or not ap.has_animation(nome):
			return 0.6
		var lung := ap.get_animation(nome).length
		var dur := clampf(lung, 1.4, 2.6) / tavolo.velocita
		anima(nome, 0.0, lung / dur if lung > 2.6 else 1.0 * tavolo.velocita)
		fine_lavoro = dur
		if attrezzo:
			attrezzo.visible = nome in ["taglia", "martella", "lancia"]
		if tavolo.CENTRO_LAVORO.has(luogo):
			var c: Vector3 = tavolo.mondo(tavolo.CENTRO_LAVORO[luogo][0], tavolo.CENTRO_LAVORO[luogo][1])
			guarda = atan2(c.x - position.x, c.z - position.z)
		return dur

	func _process(d: float) -> void:
		visible = not (tavolo.due_d and dove == "" and t >= 1.0)     # in 2D chi è a casa sta sulla plancia a lato
		rotation.y = lerp_angle(rotation.y, guarda, minf(1.0, d * 9.0))
		if fine_lavoro > 0.0:
			fine_lavoro -= d
			if fine_lavoro <= 0.0:
				anima("fermo", randf() * 3.0)
				if attrezzo:
					attrezzo.visible = false
		if t >= 1.0:
			return
		if attesa > 0.0:
			attesa -= d
			return
		t = minf(1.0, t + d / durata)
		var k := t * t * (3.0 - 2.0 * t)
		var p := partenza.lerp(arrivo, k)
		p.y = maxf(tavolo.suolo(p.x, p.z), lerpf(partenza.y, arrivo.y, k)) + 0.02
		position = p
		if t >= 1.0:
			position = arrivo
			anima("fermo", randf() * 3.0)
			if dove == "":
				guarda = (randf() - 0.5) * 1.6

## Verso cosa guardano le miniature mentre lavorano.
const CENTRO_LAVORO := {"caccia": [300, 200], "foresta": [840, 300], "argilla": [1300, 300], "cava": [2040, 280], "fiume": [1900, 780],
	"attrezzi": [1250, 760], "campo": [640, 980], "capanna": [905, 1030]}


## Un mammut: pascola piano nel terreno di caccia, si spaventa quando arrivano i cacciatori, cade se la caccia riesce.
class Mammut extends Node3D:
	var tavolo: Tavolo
	var corpo: Node3D
	var px := 300.0
	var py := 300.0
	var mx := 300.0
	var my := 300.0
	var pausa := 0.0
	var fase := 0.0
	var spaventato := 0.0
	var a_terra := false
	var terra_t := 0.0
	var dir := 0.0

	var zampe: Array = []

	func _sfera(r: Vector3, pos: Vector3, m: Material, padre: Node3D) -> MeshInstance3D:
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		sm.radial_segments = 14
		sm.rings = 8
		var mi := tavolo.pezzo(sm, m, pos, padre)
		mi.scale = r
		return mi

	func _a_pezzi(g: float) -> void:
		corpo = Node3D.new()
		corpo.scale = Vector3(g, g, g)
		add_child(corpo)
		var pelo := tavolo.mat(Color(0.30, 0.17, 0.09), 1.0)
		var pelo2 := tavolo.mat(Color(0.22, 0.12, 0.06), 1.0)
		var avorio := tavolo.mat(Color(0.82, 0.78, 0.66), 0.6)
		_sfera(Vector3(0.78, 0.74, 1.15), Vector3(0, 0.82, -0.05), pelo, corpo)
		_sfera(Vector3(0.66, 0.6, 0.6), Vector3(0, 1.12, 0.3), pelo, corpo)          # gobba
		_sfera(Vector3(0.6, 0.52, 0.5), Vector3(0, 0.66, -0.2), pelo2, corpo)        # pancia pelosa
		_sfera(Vector3(0.52, 0.6, 0.52), Vector3(0, 1.12, 0.72), pelo, corpo)        # testa
		_sfera(Vector3(0.36, 0.3, 0.3), Vector3(0, 1.42, 0.7), pelo2, corpo)         # ciuffo
		for lato in [-1.0, 1.0]:
			_sfera(Vector3(0.08, 0.26, 0.2), Vector3(lato * 0.27, 1.1, 0.62), pelo2, corpo)   # orecchie
			# zanne: due tratti che curvano in avanti e in su
			for tratto in [[Vector3(lato * 0.17, 0.72, 0.98), Vector3(0.5, 0, lato * -0.12), 0.34], [Vector3(lato * 0.2, 0.62, 1.22), Vector3(1.45, 0, lato * -0.2), 0.3]]:
				var c := CylinderMesh.new()
				c.top_radius = 0.022 if tratto[2] < 0.32 else 0.04
				c.bottom_radius = 0.04 if tratto[2] < 0.32 else 0.05
				c.height = tratto[2]
				c.radial_segments = 6
				var z := tavolo.pezzo(c, avorio, tratto[0], corpo)
				z.rotation = tratto[1]
				if tratto[2] < 0.32:
					z.rotation.x = 2.2
		# proboscide a tratti
		var pt := [[Vector3(0, 0.92, 0.98), 0.3, 0.11], [Vector3(0, 0.68, 1.06), 0.1, 0.09], [Vector3(0, 0.46, 1.08), -0.2, 0.07], [Vector3(0, 0.28, 1.02), -0.7, 0.055]]
		for q in pt:
			var c := CylinderMesh.new()
			c.top_radius = q[2]
			c.bottom_radius = q[2] * 0.85
			c.height = 0.3
			c.radial_segments = 7
			var tr := tavolo.pezzo(c, pelo2, q[0], corpo)
			tr.rotation.x = q[1]
		for zp in [Vector3(-0.24, 0.5, 0.42), Vector3(0.24, 0.5, 0.42), Vector3(-0.24, 0.5, -0.42), Vector3(0.24, 0.5, -0.42)]:
			var perno := Node3D.new()
			perno.position = zp
			corpo.add_child(perno)
			var c := CylinderMesh.new()
			c.top_radius = 0.15
			c.bottom_radius = 0.13
			c.height = 0.52
			c.radial_segments = 8
			tavolo.pezzo(c, pelo2, Vector3(0, -0.25, 0), perno)
			zampe.append(perno)

	func costruisci(scena: PackedScene, grandezza: float) -> void:
		if scena == null:
			_a_pezzi(grandezza * 0.95)
			fase = randf() * 6.0
			return
		corpo = scena.instantiate()
		add_child(corpo)
		ap = corpo.find_child("AnimationPlayer", true, false)
		for nome in ["Walk", "Run", "Idle2", "DeathLoop"]:
			if ap and ap.has_animation(nome):
				ap.get_animation(nome).loop_mode = Animation.LOOP_LINEAR
		for mi in corpo.find_children("*", "MeshInstance3D", true, false):
			var orig: Material = mi.mesh.surface_get_material(0)
			if orig is StandardMaterial3D:
				orig.roughness = 1.0
				orig.metallic_specular = 0.0
		# il modello è alto circa 3 metri: qui diventa poco più alto di una miniatura e mezza
		var sc := 1.25 * grandezza / ALT_MODELLO
		corpo.scale = Vector3(sc, sc, sc)
		corpo.rotation.y = GIRO_MODELLO
		fase = randf() * 6.0
		anima("Idle2")

	const ALT_MODELLO := 3.06
	const GIRO_MODELLO := 0.0
	var ap: AnimationPlayer
	var anim_ora := ""

	func anima(nome: String, vel := 1.0) -> void:
		if ap and ap.has_animation(nome) and anim_ora != nome:
			anim_ora = nome
			ap.play(nome, 0.3, vel)

	func nuova_meta() -> void:
		# resta nel prato: niente foresta né cornice dei punti
		my = 150.0 + randf() * 500.0
		mx = 160.0 + randf() * (340.0 if my < 340.0 else 420.0)
		pausa = 1.5 + randf() * 4.0

	func abbatti() -> void:
		a_terra = true
		terra_t = 0.0

	func _process(d: float) -> void:
		fase += d
		if a_terra:
			terra_t += d
			if ap:
				anima("Die2")
			else:
				rotation.z = minf(1.0, terra_t * 2.0) * PI * 0.5
			if terra_t > 6.0:
				# un altro mammut arriva dal bordo del prato
				a_terra = false
				rotation.z = 0.0
				px = 130.0
				py = 150.0 + randf() * 400.0
				nuova_meta()
				anim_ora = ""
			position = tavolo.mondo(px, py, 0.0 if ap else 0.25 * minf(1.0, terra_t * 2.0))
			return
		var vel := 22.0
		if spaventato > 0.0:
			spaventato -= d
			vel = 95.0
			if ap == null:
				rotation.x = sin(fase * 22.0) * 0.08
		else:
			rotation.x = 0.0
		if pausa > 0.0 and spaventato <= 0.0:
			pausa -= d
		else:
			var v := Vector2(mx - px, my - py)
			if v.length() < 8.0:
				nuova_meta()
			else:
				v = v.normalized()
				px += v.x * vel * d
				py += v.y * vel * d
				dir = atan2(v.x, v.y)
				position.y += 0.0
		rotation.y = lerp_angle(rotation.y, dir, minf(1.0, d * 3.0))
		var cammina: bool = pausa <= 0.0 or spaventato > 0.0
		for k in zampe.size():
			zampe[k].rotation.x = sin(fase * (9.0 if spaventato > 0.0 else 4.0) + (0.0 if k in [0, 3] else PI)) * 0.45 if cammina else 0.0
		if ap:
			anima("Run" if spaventato > 0.0 else ("Walk" if cammina else "Idle2"), 1.0)
			position = tavolo.mondo(px, py, 0.02)
			return
		rotation.z = sin(fase * 3.0) * 0.03 if pausa <= 0.0 else 0.0
		position = tavolo.mondo(px, py, 0.02 + absf(sin(fase * 5.0)) * (0.03 if pausa <= 0.0 else 0.0))
