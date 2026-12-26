extends SceneTree
## Foto del pulsante «Annulla mossa»: l'umano piazza un gruppo, si fotografa, si annulla, si fotografa.
func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.0).timeout
	main.veloce = true
	main._avvia({"giocatori": [{"nome": "Rossi", "tipo": "umano", "col": 0}, {"nome": "Blu", "tipo": "ia", "col": 1}], "seme": 7, "primo": 0}, "locale")
	await create_timer(3.0).timeout
	main._fai({"t": "piazza", "l": "foresta", "n": 3})
	var t := 0
	while (main.occupato or int(main.m.S["attesa"]["g"]) != 0) and t < 300:
		await create_timer(0.1).timeout
		t += 1
	await create_timer(1.5).timeout
	root.get_texture().get_image().save_png(dir + "/annulla_prima.png")
	print("prima: foresta ", main.m.quanti("foresta", 0), " pulsante ", main._puo_annullare())
	main._annulla_mossa()
	await create_timer(1.5).timeout
	root.get_texture().get_image().save_png(dir + "/annulla_dopo.png")
	# con molti pulsanti (numero di lavoratori) la barra deve restare in una riga leggibile
	main._fai({"t": "piazza", "l": "caccia", "n": 2})
	t = 0
	while (main.occupato or int(main.m.S["attesa"]["g"]) != 0) and t < 300:
		await create_timer(0.1).timeout
		t += 1
	await create_timer(3.0).timeout
	while main.occupato:
		await create_timer(0.1).timeout
	main.luogo_scelto = "foresta"
	main._scelte()
	print("subito: figli ", main.box_azioni.get_child_count(), " posti ", main.m.posti(), " attesa ", main.m.S["attesa"], " occupato ", main.occupato)
	await create_timer(1.0).timeout
	root.get_texture().get_image().save_png(dir + "/annulla_numeri.png")
	print("box ", main.box_azioni.get_child_count(), " ", main.box_azioni.get_global_rect(), " vis ", main.box_azioni.is_visible_in_tree(), " msg ", main.lab_messaggio.get_global_rect(), " vp ", root.get_visible_rect())
	for c in main.box_azioni.get_children(): print("  ", c.get_class(), " ", c.get_global_rect())
	print("dopo: foresta ", main.m.quanti("foresta", 0), " attesa ", main.m.S["attesa"], " pulsante ", main._puo_annullare())
	quit()
