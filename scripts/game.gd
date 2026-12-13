extends Node
## 플레이어 상태와 저장

const SAVE_PATH := "user://save.json"
var S: Dictionary = {}

func new_game(nm: String, look: int, el: Array, pts: Array, starter: String) -> void:
	S = {"name": nm, "look": look, "el": el, "pts": pts, "free": 0, "lv": 1, "exp": 0,
		"shell": 30, "meat": 3, "pets": [], "bp": "", "x": 7, "y": 13, "boss": false, "dex": {}}
	var p = Data.mk_pet(starter, 1)
	p["loyal"] = 100
	S["pets"].append(p)
	S["bp"] = p["id"]
	S["dex"][starter] = true
	S["hp"] = cmax()
	save()

func cst() -> Dictionary:
	var p = S["pts"]
	return {
		"hp": 20 + p[0] * 4 + p[1] + p[2] + p[3],
		"atk": p[0] * 0.1 + p[1] + p[2] * 0.1 + p[3] * 0.05,
		"def": p[0] * 0.1 + p[1] * 0.1 + p[2] + p[3] * 0.05,
		"spd": p[3],
	}

func cmax() -> int:
	return roundi(cst()["hp"])

func pet_by_id(id: String) -> Variant:
	for p in S["pets"]:
		if p["id"] == id:
			return p
	return null

func battle_pet() -> Variant:
	var p: Variant = pet_by_id(S["bp"])
	if p != null and p["hp"] > 0:
		return p
	return null

func heal_all() -> void:
	S["hp"] = cmax()
	for p in S["pets"]:
		p["hp"] = Data.mhp(p)

func save() -> void:
	var f = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(S))

func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(d) != TYPE_DICTIONARY or not d.has("pets"):
		return false
	S = d
	# JSON은 숫자를 실수로 읽으므로 정수로 되돌린다
	for k in ["lv", "exp", "free", "shell", "meat", "x", "y", "hp", "look"]:
		S[k] = int(S[k])
	for p in S["pets"]:
		for k in ["lv", "exp", "hp", "loyal", "gd"]:
			p[k] = int(p[k])
	return true

func delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	S = {}
