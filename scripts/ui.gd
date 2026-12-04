class_name UI
## Stile dell'interfaccia: ocra, terra e pelle conciata come il tabellone. Macondo per i titoli, Alegreya Sans per i testi.

static var font_titoli: Font
static var font_testo: Font
static var font_grassetto: Font
static var cache := {}

const OCRA := Color(0.90, 0.68, 0.24)
const CREMA := Color(0.96, 0.90, 0.76)
const SCURO := Color(0.13, 0.085, 0.05)
const PANNELLO := Color(0.20, 0.135, 0.08, 0.95)
const BORDO := Color(0.62, 0.45, 0.20)
const ARGILLA := Color(0.80, 0.38, 0.18)
const GRIGIO := Color(0.70, 0.64, 0.54)
const VERDE := Color(0.45, 0.62, 0.25)

static func prepara() -> void:
	if font_titoli == null:
		font_titoli = load("res://assets/font/Macondo-Regular.ttf")
		font_testo = load("res://assets/font/AlegreyaSans-Medium.ttf")
		font_grassetto = load("res://assets/font/AlegreyaSans-Bold.ttf")

static func tema() -> Theme:
	prepara()
	var t := Theme.new()
	t.default_font = font_testo
	t.default_font_size = 24
	return t

static func img(percorso: String) -> Texture2D:
	if not cache.has(percorso):
		cache[percorso] = load(percorso) if ResourceLoader.exists(percorso) else null
	return cache[percorso]

static func riquadro(col: Color, bordo := Color(0, 0, 0, 0), spess := 0, raggio := 10, margine := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.border_color = bordo
	s.set_border_width_all(spess)
	s.set_corner_radius_all(raggio)
	s.set_content_margin_all(margine)
	return s

## Una lastra a tema preistorico: pietra o pelle conciata con i bordi irregolari, la grana e il contorno scuro inciso.
## È una texture generata una volta sola e usata come riquadro a nove pezzi.
static var _lastre := {}

static func lastra(col: Color, bordo: Color, margine := 10, grana := 0.16) -> StyleBoxTexture:
	var chiave := "%s_%s_%d_%.2f" % [col.to_html(), bordo.to_html(), margine, grana]
	if not _lastre.has(chiave):
		var lato := 96
		var raggio := 20.0
		var rumore := FastNoiseLite.new()
		rumore.seed = hash(chiave) % 1000
		rumore.frequency = 0.07
		var fine := FastNoiseLite.new()
		fine.seed = 7
		fine.frequency = 0.45
		var im := Image.create(lato, lato, false, Image.FORMAT_RGBA8)
		for y in lato:
			for x in lato:
				# distanza dal bordo di un rettangolo arrotondato, mosso dal rumore: il contorno viene scheggiato
				var qx := absf(x + 0.5 - lato / 2.0) - (lato / 2.0 - raggio - 3.0)
				var qy := absf(y + 0.5 - lato / 2.0) - (lato / 2.0 - raggio - 3.0)
				var d := Vector2(maxf(qx, 0.0), maxf(qy, 0.0)).length() + minf(maxf(qx, qy), 0.0) - raggio
				d += rumore.get_noise_2d(x * 2.0, y * 2.0) * 2.2
				var n := rumore.get_noise_2d(x, y) * grana + fine.get_noise_2d(x, y) * grana * 0.45
				var c := col
				c.r = clampf(c.r * (1.0 + n), 0, 1)
				c.g = clampf(c.g * (1.0 + n), 0, 1)
				c.b = clampf(c.b * (1.0 + n * 0.8), 0, 1)
				# luce in alto, ombra in basso: la lastra ha spessore
				c = c.lightened(0.10 * clampf(1.0 - y / 26.0, 0, 1)).darkened(0.16 * clampf((y - lato + 26.0) / 26.0, 0, 1))
				if d > -4.5:
					c = c.lerp(bordo, clampf((d + 4.5) / 2.5, 0, 1))
				c.a = col.a * clampf(-d, 0, 1) if d > -1.0 else col.a
				if d > -4.5:
					c.a = clampf(-d, 0, 1) * maxf(col.a, 0.95)
				im.set_pixel(x, y, c)
		var sb := StyleBoxTexture.new()
		sb.texture = ImageTexture.create_from_image(im)
		sb.set_texture_margin_all(30)
		sb.set_content_margin_all(margine)
		_lastre[chiave] = sb
	return _lastre[chiave]

static func testo(t: String, px := 24, col := CREMA, titolo := false) -> Label:
	prepara()
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", font_titoli if titolo else font_testo)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## Testo che va a capo: ha sempre una larghezza minima, così non si schiaccia in colonna.
static func paragrafo(t: String, larghezza: float, px := 22, col := CREMA) -> Label:
	var l := testo(t, px, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = larghezza
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

static func bottone(t: String, azione: Callable, larg := 220.0, px := 26, col := OCRA) -> Button:
	prepara()
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(larg, px * 2.2)
	b.add_theme_font_override("font", font_grassetto)
	b.add_theme_font_size_override("font_size", px)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, SCURO)
	b.add_theme_color_override("font_disabled_color", Color(0.32, 0.27, 0.22))
	# pulsanti come lastre di pietra chiara incise
	var scuro := Color(0.16, 0.10, 0.05)
	b.add_theme_stylebox_override("normal", lastra(col.lerp(Color(0.72, 0.66, 0.56), 0.25), scuro, 8))
	b.add_theme_stylebox_override("hover", lastra(col.lerp(Color(0.72, 0.66, 0.56), 0.25).lightened(0.2), scuro, 8))
	b.add_theme_stylebox_override("pressed", lastra(col.lerp(Color(0.72, 0.66, 0.56), 0.25).darkened(0.22), scuro, 8))
	b.add_theme_stylebox_override("disabled", lastra(Color(0.40, 0.36, 0.31), Color(0.2, 0.16, 0.12), 8))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if azione.is_valid():
		b.pressed.connect(azione)
	return b

static func pannello(col := PANNELLO, bordo := BORDO, margine := 12) -> PanelContainer:
	var p := PanelContainer.new()
	# pannelli come pelli scure tese, con il bordo del colore dato
	p.add_theme_stylebox_override("panel", lastra(col, bordo.darkened(0.25), margine + 4, 0.22))
	return p

static func immagine(percorso: String, dim: Vector2, azione := Callable()) -> TextureButton:
	var b := TextureButton.new()
	b.texture_normal = img(percorso)
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.custom_minimum_size = dim
	b.focus_mode = Control.FOCUS_NONE
	if azione.is_valid():
		b.pressed.connect(azione)
	else:
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b

static func riga(sep := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return h

static func colonna(sep := 6) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v

## Icona disegnata più numero (risorse, cibo, lavoratori...).
static func gettone(tipo: String, valore: String, px := 22, lato := 26.0, col := CREMA) -> HBoxContainer:
	var h := riga(3)
	var ic := Icona.new()
	ic.tipo = tipo
	ic.custom_minimum_size = Vector2(lato, lato)
	h.add_child(ic)
	var l := testo(valore, px, col)
	l.add_theme_font_override("font", font_grassetto)
	h.add_child(l)
	return h

static func svuota(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


## Icone disegnate a mano (niente simboli di font): risorse, cibo, lavoratore, attrezzo, campo, punti, carta, capanna.
class Icona extends Control:
	var tipo := "l"
	var colore := Color.WHITE

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var s := minf(size.x, size.y)
		var o := (size - Vector2(s, s)) / 2.0
		var nero := Color(0.1, 0.07, 0.04)
		match tipo:
			"cibo":
				draw_circle(o + Vector2(s, s) / 2, s * 0.46, Color(0.16, 0.36, 0.14))
				draw_circle(o + Vector2(s, s) / 2, s * 0.36, Color(0.36, 0.60, 0.22))
				draw_circle(o + Vector2(s * 0.42, s * 0.42), s * 0.1, Color(0.75, 0.2, 0.2))
				draw_circle(o + Vector2(s * 0.6, s * 0.58), s * 0.09, Color(0.75, 0.2, 0.2))
			"l":
				_poli(o, s, [[0.05, 0.62], [0.62, 0.18], [0.95, 0.36], [0.38, 0.84]], Color(0.45, 0.24, 0.12), nero)
				_poli(o, s, [[0.05, 0.62], [0.62, 0.18], [0.72, 0.24], [0.15, 0.68]], Color(0.60, 0.34, 0.18), Color(0, 0, 0, 0))
			"a":
				_poli(o, s, [[0.08, 0.5], [0.6, 0.24], [0.94, 0.4], [0.94, 0.62], [0.42, 0.86], [0.08, 0.7]], Color(0.82, 0.36, 0.16), nero)
				_poli(o, s, [[0.08, 0.5], [0.6, 0.24], [0.94, 0.4], [0.42, 0.66]], Color(0.93, 0.50, 0.26), Color(0, 0, 0, 0))
			"p":
				_poli(o, s, [[0.28, 0.14], [0.72, 0.14], [0.95, 0.42], [0.86, 0.84], [0.2, 0.86], [0.05, 0.46]], Color(0.62, 0.64, 0.68), nero)
				_poli(o, s, [[0.28, 0.14], [0.72, 0.14], [0.95, 0.42], [0.5, 0.5], [0.05, 0.46]], Color(0.82, 0.84, 0.88), Color(0, 0, 0, 0))
			"o":
				_poli(o, s, [[0.3, 0.2], [0.78, 0.2], [0.96, 0.8], [0.06, 0.8]], Color(0.86, 0.66, 0.08), nero)
				_poli(o, s, [[0.3, 0.2], [0.78, 0.2], [0.84, 0.42], [0.22, 0.42]], Color(1.0, 0.88, 0.3), Color(0, 0, 0, 0))
			"lav":
				draw_circle(o + Vector2(s * 0.5, s * 0.22), s * 0.17, colore)
				_poli(o, s, [[0.36, 0.34], [0.64, 0.34], [0.95, 0.5], [0.9, 0.64], [0.68, 0.58], [0.82, 0.96], [0.58, 0.96], [0.5, 0.76], [0.42, 0.96], [0.18, 0.96], [0.32, 0.58], [0.1, 0.64], [0.05, 0.5]], colore, nero)
				draw_arc(o + Vector2(s * 0.5, s * 0.22), s * 0.17, 0, TAU, 20, nero, 1.5, true)
			"attrezzo":
				draw_line(o + Vector2(s * 0.25, s * 0.9), o + Vector2(s * 0.68, s * 0.22), Color(0.55, 0.34, 0.16), s * 0.12, true)
				_poli(o, s, [[0.42, 0.1], [0.86, 0.06], [0.96, 0.36], [0.66, 0.46], [0.5, 0.34]], Color(0.75, 0.76, 0.8), nero)
			"campo":
				draw_rect(Rect2(o + Vector2(s * 0.08, s * 0.14), Vector2(s * 0.84, s * 0.72)), Color(0.93, 0.80, 0.42))
				draw_rect(Rect2(o + Vector2(s * 0.08, s * 0.14), Vector2(s * 0.84, s * 0.72)), Color(0.45, 0.27, 0.1), false, 3.0)
				draw_line(o + Vector2(s * 0.28, s * 0.74), o + Vector2(s * 0.72, s * 0.28), Color(0.5, 0.36, 0.1), 2.5, true)
				for k in 4:
					var c := o + Vector2(s * (0.4 + k * 0.09), s * (0.62 - k * 0.09))
					draw_line(c, c + Vector2(-s * 0.12, -s * 0.03), Color(0.5, 0.36, 0.1), 2.0, true)
					draw_line(c, c + Vector2(s * 0.03, s * 0.12), Color(0.5, 0.36, 0.1), 2.0, true)
			"pv":
				draw_circle(o + Vector2(s, s) / 2, s * 0.46, Color(0.34, 0.2, 0.09))
				draw_circle(o + Vector2(s, s) / 2, s * 0.37, Color(0.62, 0.40, 0.18))
				draw_arc(o + Vector2(s, s) / 2, s * 0.2, 0, TAU, 20, Color(0.34, 0.2, 0.09), 2.0, true)
			"carta":
				draw_style_box(UI.riquadro(Color(0.90, 0.72, 0.30), Color(0.45, 0.3, 0.1), 2, 4, 0), Rect2(o + Vector2(s * 0.2, s * 0.06), Vector2(s * 0.6, s * 0.88)))
				draw_rect(Rect2(o + Vector2(s * 0.3, s * 0.18), Vector2(s * 0.4, s * 0.3)), Color(0.55, 0.75, 0.9))
			"freccia":
				var ocra := Color(0.93, 0.70, 0.25)
				draw_rect(Rect2(Vector2(size.x * 0.05, size.y * 0.38), Vector2(size.x * 0.55, size.y * 0.24)), ocra)
				draw_colored_polygon(PackedVector2Array([Vector2(size.x * 0.55, size.y * 0.12), Vector2(size.x * 0.97, size.y * 0.5), Vector2(size.x * 0.55, size.y * 0.88)]), ocra)
			"d":
				# dente: una zanna bianca ricurva
				_poli(o, s, [[0.18, 0.08], [0.48, 0.04], [0.7, 0.26], [0.78, 0.54], [0.7, 0.8], [0.42, 0.97], [0.5, 0.72], [0.48, 0.48], [0.34, 0.26]], Color(0.95, 0.92, 0.84), nero)
				_poli(o, s, [[0.26, 0.1], [0.44, 0.08], [0.6, 0.28], [0.66, 0.5], [0.56, 0.5], [0.5, 0.3]], Color(1, 1, 0.96), Color(0, 0, 0, 0))
			"anello":
				draw_arc(o + Vector2(s, s) / 2, s * 0.34, 0, TAU, 28, nero, s * 0.24, true)
				draw_arc(o + Vector2(s, s) / 2, s * 0.34, 0, TAU, 28, Color(0.94, 0.92, 0.86), s * 0.17, true)
			"scambio":
				# la lastra degli scambi con due frecce opposte
				_poli(o, s, [[0.06, 0.2], [0.94, 0.14], [0.98, 0.82], [0.04, 0.88]], Color(0.66, 0.66, 0.68), nero)
				var c1 := Color(0.25, 0.2, 0.15)
				draw_colored_polygon(PackedVector2Array([o + Vector2(0.2, 0.4) * s, o + Vector2(0.62, 0.4) * s, o + Vector2(0.62, 0.3) * s, o + Vector2(0.82, 0.44) * s, o + Vector2(0.62, 0.58) * s, o + Vector2(0.62, 0.48) * s, o + Vector2(0.2, 0.48) * s]), c1)
				draw_colored_polygon(PackedVector2Array([o + Vector2(0.8, 0.62) * s, o + Vector2(0.38, 0.62) * s, o + Vector2(0.38, 0.54) * s, o + Vector2(0.18, 0.68) * s, o + Vector2(0.38, 0.82) * s, o + Vector2(0.38, 0.72) * s, o + Vector2(0.8, 0.72) * s]), c1)
			"jolly":
				# la ruota delle risorse a scelta
				var cc := o + Vector2(s, s) / 2
				var cols := [Color(0.82, 0.36, 0.16), Color(0.45, 0.24, 0.12), Color(0.95, 0.75, 0.15), Color(0.75, 0.76, 0.8)]
				for k in 4:
					var pts := PackedVector2Array([cc])
					for t in 7:
						var ang := (k + t / 6.0) * TAU / 4.0 - PI / 4
						pts.append(cc + Vector2(cos(ang), sin(ang)) * s * 0.42)
					draw_colored_polygon(pts, cols[k])
				draw_arc(cc, s * 0.43, 0, TAU, 5, Color(0.4, 0.24, 0.1), s * 0.09, true)
			"capanna":
				_poli(o, s, [[0.2, 0.55], [0.8, 0.55], [0.8, 0.92], [0.2, 0.92]], Color(0.78, 0.58, 0.28), nero)
				_poli(o, s, [[0.5, 0.06], [0.98, 0.58], [0.02, 0.58]], Color(0.95, 0.78, 0.25), nero)
				draw_rect(Rect2(o + Vector2(s * 0.42, s * 0.68), Vector2(s * 0.16, s * 0.24)), nero)

	func _poli(o: Vector2, s: float, p: Array, col: Color, bordo: Color) -> void:
		var v := PackedVector2Array()
		for q in p:
			v.append(o + Vector2(q[0], q[1]) * s)
		draw_colored_polygon(v, col)
		if bordo.a > 0:
			v.append(v[0])
			draw_polyline(v, bordo, 1.5, true)


## Dadi disegnati: facce bianche con i puntini.
class Dadi extends Control:
	var valori: Array = []
	var lato := 46.0
	var scelto := -1

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func imposta(v: Array, l := 46.0) -> void:
		valori = v
		lato = l
		custom_minimum_size = Vector2(maxf(1, v.size()) * (l + 8), l)
		queue_redraw()

	func _draw() -> void:
		var punti := {1: [[0.5, 0.5]], 2: [[0.28, 0.28], [0.72, 0.72]], 3: [[0.26, 0.26], [0.5, 0.5], [0.74, 0.74]],
			4: [[0.28, 0.28], [0.72, 0.28], [0.28, 0.72], [0.72, 0.72]], 5: [[0.26, 0.26], [0.74, 0.26], [0.5, 0.5], [0.26, 0.74], [0.74, 0.74]],
			6: [[0.28, 0.24], [0.72, 0.24], [0.28, 0.5], [0.72, 0.5], [0.28, 0.76], [0.72, 0.76]]}
		for i in valori.size():
			var r := Rect2(Vector2(i * (lato + 8), 0), Vector2(lato, lato))
			draw_style_box(UI.riquadro(Color(0.97, 0.94, 0.84), Color(0.3, 0.2, 0.1), 2, int(lato * 0.18), 0), r)
			for p in punti[int(valori[i])]:
				draw_circle(r.position + Vector2(p[0], p[1]) * lato, lato * 0.09, Color(0.12, 0.08, 0.05))


## Dadi che entrano da destra rotolando e si fermano in fila a sinistra.
class DadiRotolanti extends Control:
	signal fermi
	var valori: Array = []
	var lato := 56.0
	var durata := 0.9
	var t := 0.0
	const SCARTO := 0.08

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
		set_process(false)

	func lancia(v: Array, l := 56.0, dur := 0.9) -> void:
		valori = v
		lato = l
		durata = maxf(0.05, dur)
		t = 0.0
		custom_minimum_size = Vector2(maxf(1, v.size()) * (l + 10) + l * 0.4, l * 1.5)
		set_process(not v.is_empty())
		queue_redraw()

	func tempo_totale() -> float:
		return durata + SCARTO * maxf(0, valori.size() - 1)

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()
		if t >= tempo_totale():
			set_process(false)
			fermi.emit()

	func _draw() -> void:
		var punti := {1: [[0.5, 0.5]], 2: [[0.28, 0.28], [0.72, 0.72]], 3: [[0.26, 0.26], [0.5, 0.5], [0.74, 0.74]],
			4: [[0.28, 0.28], [0.72, 0.28], [0.28, 0.72], [0.72, 0.72]], 5: [[0.26, 0.26], [0.74, 0.26], [0.5, 0.5], [0.26, 0.74], [0.74, 0.74]],
			6: [[0.28, 0.24], [0.72, 0.24], [0.28, 0.5], [0.72, 0.5], [0.28, 0.76], [0.72, 0.76]]}
		var sb := UI.riquadro(Color(0.97, 0.94, 0.84), Color(0.3, 0.2, 0.1), 2, int(lato * 0.18), 0)
		for i in valori.size():
			var ti := clampf((t - i * SCARTO) / durata, 0.0, 1.0)
			if ti <= 0.0:
				continue
			var e := 1.0 - pow(1.0 - ti, 3.0)
			var x_fin := lato * 0.7 + i * (lato + 10)
			var x_ini := size.x + lato
			var x := lerpf(x_ini, x_fin, e)
			var salto := absf(sin(ti * PI * 3.0)) * (1.0 - ti) * lato * 0.3
			var rot := -(x - x_fin) / (lato * 0.5)
			var faccia := int(valori[i])
			if ti < 0.8:
				faccia = 1 + (int(t * 16.0) + i * 5) % 6
			draw_set_transform(Vector2(x, lato * 0.9 - salto), rot, Vector2.ONE)
			draw_style_box(sb, Rect2(Vector2(-lato / 2, -lato / 2), Vector2(lato, lato)))
			for p in punti[faccia]:
				draw_circle(Vector2(p[0] - 0.5, p[1] - 0.5) * lato, lato * 0.09, Color(0.12, 0.08, 0.05))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Codice QR disegnato da una stringa di 0 e 1.
class QR extends Control:
	var dati := ""

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)
		var n := int(round(sqrt(float(dati.length()))))
		if n < 5:
			return
		var c := (minf(size.x, size.y) - 24.0) / n
		for y in n:
			for x in n:
				if dati[y * n + x] == "1":
					draw_rect(Rect2(12 + x * c, 12 + y * c, c + 0.5, c + 0.5), Color.BLACK)
