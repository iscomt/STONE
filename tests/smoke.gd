extends Node
## 자동 플레이 테스트: 새 게임 → 전투 3번 → 메뉴 열기 → 이동. 오류 없이 끝나면 SMOKE OK

func _ready() -> void:
	Game.delete_save()
	Game.new_game("테스트", 0, [10, 0, 0, 0], [4, 8, 2, 6], "fire")
	var main = load("res://main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(0.5).timeout
	for n in 3:
		main._on_encounter([Data.mk_pet("dodo", 1), Data.mk_pet("snail", 2)], false)
		var b = main.battle
		var t = 0
		while b.visible and t < 900:
			if b.phase == "c" or b.phase == "p":
				b._choose("atk")
				if b.picking != "":
					b._on_foe_pressed(b._first_alive())
			await get_tree().create_timer(0.1).timeout
			t += 1
		print("SMOKE battle %d done: lv=%d pets=%d hp=%d" % [n, int(Game.S["lv"]), Game.S["pets"].size(), int(Game.S["hp"])])
	main.ui.show_pets()
	main.ui.show_character()
	main.ui.show_elder()
	main.ui.show_dex()
	main.ui.show_caught(Game.S["pets"][0])
	main.ui.close_modal()
	main.world.try_move(Vector2i(0, -1))
	await get_tree().create_timer(0.6).timeout
	Game.save()
	print("SMOKE saved=", Game.load_game())
	print("SMOKE OK")
	get_tree().quit()
