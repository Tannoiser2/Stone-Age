extends SceneTree
## Una partita animata con l'espansione fra 5 IA: controlla che animazioni e interfaccia non diano errori.
func _init() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.0).timeout
	main.veloce = true
	var gg := []
	for i in 5:
		gg.append({"nome": Dati.NOMI_COLORI[i], "tipo": "ia", "col": i})
	main._avvia({"giocatori": gg, "seme": 9, "primo": 0, "esp": true, "sb": true}, "locale")
	await create_timer(80.0).timeout
	print("round ", main.m.S["round"], " fase ", main.m.S["fase"], " avviso: ", main.lab_avviso.text)
	main.tavolo.margini = main._margini(true)
	main.tavolo.imposta_2d(true)
	main._ridisegna()
	await create_timer(5.0).timeout
	print("2D ok, round ", main.m.S["round"])
	quit()
