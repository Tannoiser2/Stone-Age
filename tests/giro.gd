extends SceneTree
func _init() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.0).timeout
	main.veloce = true
	main._avvia({"giocatori": [{"nome": "Rossi", "tipo": "ia", "col": 0}, {"nome": "Blu", "tipo": "ia", "col": 1}], "seme": 7, "primo": 0}, "locale")
	await create_timer(50.0).timeout
	print("round ", main.m.S["round"], " tiro visibile ", main.tiro.visible, " avviso: ", main.lab_avviso.text, " | ", main.lab_tiro.text)
	quit()
