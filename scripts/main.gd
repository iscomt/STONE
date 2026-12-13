extends Node2D
## 월드, 전투, UI를 묶는다

var world: Node2D
var battle: CanvasLayer
var ui: CanvasLayer

func _ready() -> void:
	randomize()
	var has_save = Game.load_game()
	world = preload("res://scripts/world.gd").new()
	add_child(world)
	battle = preload("res://scripts/battle.gd").new()
	add_child(battle)
	ui = preload("res://scripts/ui.gd").new()
	add_child(ui)
	ui.world = world
	world.encounter.connect(_on_encounter)
	world.interact.connect(ui.on_interact)
	world.moved.connect(ui.refresh_hud)
	battle.finished.connect(_on_battle_end)
	ui.started.connect(_on_started)
	if has_save:
		world.refresh()
		ui.refresh_hud()
	else:
		ui.refresh_hud()
		ui.show_create()

func _on_started() -> void:
	world.refresh()
	world.active = true
	ui.refresh_hud()

func _on_encounter(foes: Array, is_boss: bool) -> void:
	world.active = false
	ui.hud.visible = false
	battle.start(foes, is_boss)

func _on_battle_end(result: String, caught: Array) -> void:
	world.active = true
	world.refresh()
	ui.refresh_hud()
	if caught.size() > 0:
		ui.show_caught(caught[0])
	elif result == "win" and Game.S["boss"] and not Game.S.get("ending_seen", false):
		Game.S["ending_seen"] = true
		Game.save()
		ui.show_ending()
