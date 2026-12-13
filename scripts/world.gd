extends Node2D
## 쿼터뷰 맵: 바닥 타일 그리기, 오브젝트 배치, 이동, 조우

signal encounter(foes: Array, boss: bool)
signal interact(kind: String)
signal moved

# T 나무, R 바위, b 덤불, ~ 물 (막힘) · . 풀숲(조우) · , 길 · V 화산 땅 · H 치료소 · E 장로 · B 화산왕
const MAP := [
	"RRRRRRRBRRRRRRRR",
	"RVVVVVV,VVVVVVVR",
	"RVVRVVV,VVVRVVVR",
	"RVVVVVV,VVVVVVVR",
	"TTTTTT~,~TTTTTTT",
	"T......,.......b",
	"T..T...,....T..b",
	"T......,.......b",
	"T....T.,..T....b",
	"T......,.......b",
	"T......,.......b",
	"T...,,,,,,,,...b",
	"T...,TTbbTT,...b",
	"T...,,H,E,,,...b",
	"T~~.,,,,,,,,.~~b",
	"bbbbbbbbbbbbbbbb",
]
const W := 16
const H := 16
const TW := 128.0
const TH := 64.0
const DEP := 18.0
const BLOCK := "TRb~"
const ENCOUNTER_RATE := 0.12
const STEP_TIME := 0.18

const TOP := {".": [Color("8fc657"), Color("84bc4c")], ",": [Color("ead095"), Color("e0c486")], "~": [Color("3f9bd0"), Color("3a92c8")],
	"V": [Color("8e4a32"), Color("844430")], "R": [Color("877668"), Color("7c6c5f")], "T": [Color("86bf50"), Color("7cb548")],
	"b": [Color("86bf50"), Color("7cb548")], "H": [Color("ead095"), Color("e0c486")], "E": [Color("ead095"), Color("e0c486")], "B": [Color("e0571f"), Color("d84f1a")]}

var ysort: Node2D
var player: Node2D
var player_spr: Sprite2D
var cam: Camera2D
var boss_node: Node2D
var fade_nodes: Array = []
var moving := false
var active := true
var face := 1

func iso(x: float, y: float) -> Vector2:
	return Vector2((x - y) * TW / 2.0, (x + y) * TH / 2.0)

func cell(x: int, y: int) -> String:
	if x < 0 or y < 0 or x >= W or y >= H:
		return "R"
	return MAP[y][x]

func hsh(x: int, y: int) -> float:
	return fposmod(sin(x * 12.9898 + y * 78.233) * 43758.5453, 1.0)

func _ready() -> void:
	ysort = Node2D.new()
	ysort.y_sort_enabled = true
	add_child(ysort)
	for y in H:
		for x in W:
			var c = cell(x, y)
			match c:
				"T": _obj("tree", x, y, 150.0, "", true)
				"R": _obj("rock", x, y, 112.0, "", false)
				"b": _obj("bush", x, y, 104.0, "", false)
				"H": _obj("hut", x, y, 160.0, "치료소", true)
				"E": _obj("man_2", x, y, 100.0, "장로", false)
				"B": boss_node = _obj("pet_rex", x, y, 160.0, "화산왕", false)
	player = Node2D.new()
	ysort.add_child(player)
	player_spr = Sprite2D.new()
	player.add_child(player_spr)
	cam = Camera2D.new()
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 8.0
	player.add_child(cam)
	refresh()

func _obj(key: String, x: int, y: int, width: float, label: String, fade: bool) -> Node2D:
	var n = Node2D.new()
	n.position = iso(x, y) + Vector2(0, TH * 0.22)
	var s = Sprite2D.new()
	var t = Data.tex(key)
	s.texture = t
	var sc = width / t.get_width()
	s.scale = Vector2(sc, sc)
	s.offset = Vector2(0, -t.get_height() / 2.0)
	if key == "pet_rex":
		s.flip_h = true
	n.add_child(s)
	if label != "":
		n.add_child(_name_tag(label, -t.get_height() * sc - 16))
	ysort.add_child(n)
	if fade:
		fade_nodes.append(n)
	return n

func _name_tag(text: String, y: float) -> Control:
	var l = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", Color("fff3cf"))
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.17, 0.11, 0.06, 0.82)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	l.add_theme_stylebox_override("normal", sb)
	l.position = Vector2(-40, y)
	l.size = Vector2(80, 26)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

## 저장 상태에 맞춰 플레이어 위치·모습·보스를 다시 그린다
func refresh() -> void:
	if Game.S.is_empty():
		return
	player.position = iso(Game.S["x"], Game.S["y"]) + Vector2(0, TH * 0.22)
	var t = Data.tex("man_%d" % int(Game.S["look"]))
	player_spr.texture = t
	var sc = 100.0 / t.get_width()
	player_spr.scale = Vector2(sc * face, sc)
	player_spr.offset = Vector2(0, -t.get_height() / 2.0)
	if boss_node:
		boss_node.visible = not Game.S["boss"]
	cam.reset_smoothing()

func _draw() -> void:
	for s in range(W + H - 1):
		for x in W:
			var y = s - x
			if y >= 0 and y < H:
				_tile(x, y)

func _tile(x: int, y: int) -> void:
	var c = cell(x, y)
	var p = iso(x, y)
	var h = hsh(x, y)
	var water = c == "~"
	if not water:
		var sd = [Color("a06e3c"), Color("764a26")]
		if c == "V" or c == "B":
			sd = [Color("5a2a1a"), Color("3e1a0e")]
		elif c == "R":
			sd = [Color("5a4e46"), Color("40372f")]
		draw_colored_polygon(PackedVector2Array([p + Vector2(-TW / 2, 0), p + Vector2(0, TH / 2), p + Vector2(0, TH / 2 + DEP), p + Vector2(-TW / 2, DEP)]), sd[0])
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, TH / 2), p + Vector2(TW / 2, 0), p + Vector2(TW / 2, DEP), p + Vector2(0, TH / 2 + DEP)]), sd[1])
	var o = Vector2(0, 10) if water else Vector2.ZERO
	var top = PackedVector2Array([p + o + Vector2(0, -TH / 2), p + o + Vector2(TW / 2, 0), p + o + Vector2(0, TH / 2), p + o + Vector2(-TW / 2, 0)])
	draw_colored_polygon(top, TOP[c][0 if h < 0.5 else 1])
	draw_polyline(PackedVector2Array([top[0], top[1], top[2], top[3], top[0]]), Color(0, 0, 0, 0.07), 1.0)
	if c in [".", "T", "b"]:
		for i in 3:
			var q = p + Vector2((hsh(x + i * 7, y + 3) - 0.5) * TW * 0.5, (hsh(x + 1, y + i * 5) - 0.5) * TH * 0.45)
			draw_polyline(PackedVector2Array([q + Vector2(-8, -6), q + Vector2(-3, 2), q + Vector2(0, -10), q + Vector2(3, 2), q + Vector2(8, -6)]), Color("5f9a35"), 3.0)
		if h > 0.82:
			var fq = p + Vector2((h - 0.9) * 180, (h - 0.9) * 60)
			var fc = Color.WHITE if h > 0.9 else Color("ff9ab8")
			for d in [Vector2(-5, 0), Vector2(5, 0), Vector2(0, -5), Vector2(0, 5)]:
				draw_circle(fq + d, 4.0, fc)
			draw_circle(fq, 3.2, Color("ffd23a"))
	elif c in [",", "H", "E"]:
		for i in 2:
			draw_circle(p + Vector2((hsh(x + i, y * 3) - 0.5) * TW * 0.45, (hsh(x * 5, y + i) - 0.5) * TH * 0.4), 4.0, Color("c9ad74"))
	elif c == "V":
		var a = p + Vector2((h - 0.5) * 40, (hsh(y, x) - 0.5) * 16)
		draw_polyline(PackedVector2Array([a + Vector2(-20, -4), a + Vector2(-6, 4), a + Vector2(6, -6), a + Vector2(22, 2)]), Color("ff9a3a"), 4.0)
	elif water:
		draw_arc(p + o + Vector2(12, -6), 12.0, PI * 1.15, PI * 1.85, 8, Color(1, 1, 1, 0.6), 3.0)
		draw_arc(p + o + Vector2(-14, 8), 12.0, PI * 1.15, PI * 1.85, 8, Color(1, 1, 1, 0.6), 3.0)
	elif c == "B":
		for i in 3:
			draw_circle(p + Vector2((i - 1) * 24, -6 if i % 2 == 0 else 8), 5.0, Color("ffb03a"))

func _process(_dt: float) -> void:
	if not active or Game.S.is_empty():
		return
	for n in fade_nodes:
		var d = n.position - player.position
		n.modulate.a = 0.45 if (d.y > 0 and d.y < 220 and absf(d.x) < 90) else 1.0
	if moving:
		return
	var dir = Vector2i.ZERO
	# 쿼터뷰라서 화면 대각선 = 맵 한 칸. 위/오른쪽/아래/왼쪽 키를 ↗ ↘ ↙ ↖ 로 쓴다
	if Input.is_action_pressed("ui_up"): dir = Vector2i(0, -1)
	elif Input.is_action_pressed("ui_right"): dir = Vector2i(1, 0)
	elif Input.is_action_pressed("ui_down"): dir = Vector2i(0, 1)
	elif Input.is_action_pressed("ui_left"): dir = Vector2i(-1, 0)
	elif Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and get_viewport().gui_get_hovered_control() == null:
		var v = get_global_mouse_position() - player.global_position
		if v.length() > 30:
			if v.x >= 0:
				dir = Vector2i(0, -1) if v.y < 0 else Vector2i(1, 0)
			else:
				dir = Vector2i(-1, 0) if v.y < 0 else Vector2i(0, 1)
	if dir != Vector2i.ZERO:
		try_move(dir)

func try_move(dir: Vector2i) -> void:
	var nx = int(Game.S["x"]) + dir.x
	var ny = int(Game.S["y"]) + dir.y
	var sx = dir.x - dir.y
	if sx != 0:
		face = 1 if sx > 0 else -1
		player_spr.scale.x = absf(player_spr.scale.x) * face
	var c = cell(nx, ny)
	if c in BLOCK:
		return
	if c == "E":
		interact.emit("elder")
		return
	if c == "B":
		if not Game.S["boss"]:
			encounter.emit([Data.mk_pet("fire", 9), Data.mk_pet("rex", 14), Data.mk_pet("boar", 9)], true)
		return
	Game.S["x"] = nx
	Game.S["y"] = ny
	moving = true
	var tw = create_tween()
	tw.tween_property(player, "position", iso(nx, ny) + Vector2(0, TH * 0.22), STEP_TIME)
	tw.parallel().tween_property(player_spr, "position:y", -10.0, STEP_TIME / 2).set_trans(Tween.TRANS_SINE)
	tw.chain().tween_property(player_spr, "position:y", 0.0, STEP_TIME / 2).set_trans(Tween.TRANS_SINE)
	await tw.finished
	moving = false
	moved.emit()
	if c == "H":
		interact.emit("heal")
	elif c == "." and randf() < ENCOUNTER_RATE:
		var n = 1 if randf() < 0.5 else (2 if randf() < 0.7 else 3)
		var foes = []
		for i in n:
			foes.append(Data.mk_pet(Data.FIELD_POOL[randi() % Data.FIELD_POOL.size()], randi_range(1, 5)))
		encounter.emit(foes, false)
	Game.save()
