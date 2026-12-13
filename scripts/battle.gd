extends CanvasLayer
## 턴제 전투: 캐릭터와 펫이 각각 명령, 순발력 순서로 행동, 포획, 레벨업

signal finished(result: String, caught: Array)

const FOE_POS := [Vector2(110, 40), Vector2(360, 170), Vector2(120, 300)]
const PET_POS := Vector2(760, 130)
const CHAR_POS := Vector2(960, 300)
const UNIT_W := 230.0

var root: Control
var bg: TextureRect
var log_label: Label
var cmd_title: Label
var cmd_box: HBoxContainer
var units := []          # 전투 참가자 (Dictionary)
var C: Dictionary        # 캐릭터
var P = null             # 전투 펫 (없을 수 있음)
var F := []              # 적
var boss := false
var phase := "x"         # c: 캐릭터 명령, p: 펫 명령, x: 진행 중
var picking := ""
var cmd := {}
var time_left := 30.0
var fled := false
var caught := []

func _ready() -> void:
	layer = 5
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	visible = false

func _panel_style(bgc: Color, border: Color, radius := 12) -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = bgc
	sb.border_color = border
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb

func start(foes: Array, is_boss: bool) -> void:
	for ch in root.get_children():
		ch.queue_free()
	units.clear()
	F.clear()
	caught.clear()
	fled = false
	boss = is_boss
	visible = true
	bg = TextureRect.new()
	bg.texture = Data.tex("bg_volcano" if is_boss else "bg_field")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	root.add_child(bg)
	C = _unit("c", Game.S, Data.tex("man_%d" % int(Game.S["look"])), CHAR_POS, true)
	var bp: Variant = Game.battle_pet()
	P = _unit("p", bp, Data.pet_tex(bp["sp"]), PET_POS, true) if bp != null else null
	for i in foes.size():
		var f = _unit("f", foes[i], Data.pet_tex(foes[i]["sp"]), FOE_POS[i], false)
		f["idx"] = i
		F.append(f)
	# 아래쪽 로그와 명령 창
	var bottom = VBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -150
	bottom.add_theme_constant_override("separation", 0)
	root.add_child(bottom)
	log_label = Label.new()
	log_label.custom_minimum_size = Vector2(0, 54)
	log_label.add_theme_font_size_override("font_size", 22)
	log_label.add_theme_color_override("font_color", Color("2b1d10"))
	log_label.add_theme_stylebox_override("normal", _panel_style(Color("fff3d6"), Color("3a2414"), 0))
	log_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bottom.add_child(log_label)
	var cmdp = PanelContainer.new()
	cmdp.add_theme_stylebox_override("panel", _panel_style(Color("3a2414"), Color("3a2414"), 0))
	cmdp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bottom.add_child(cmdp)
	var hb = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	cmdp.add_child(hb)
	cmd_title = Label.new()
	cmd_title.custom_minimum_size = Vector2(300, 0)
	cmd_title.add_theme_font_size_override("font_size", 22)
	cmd_title.add_theme_color_override("font_color", Color("f6e7c4"))
	cmd_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.add_child(cmd_title)
	cmd_box = HBoxContainer.new()
	cmd_box.add_theme_constant_override("separation", 10)
	cmd_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	hb.add_child(cmd_box)
	_upd()
	say("땅이 울린다… 화산왕이 부하들을 데리고 나타났다!" if boss else "야생 공룡 %d마리가 나타났다!%s" % [F.size(), "" if P else " (전투 펫 없이 혼자 싸운다)"])
	phase_c(true)

func _unit(kind: String, ref: Dictionary, t: Texture2D, pos: Vector2, ally: bool) -> Dictionary:
	var u = {"k": kind, "r": ref, "def": false, "cap": false}
	u["n"] = Game.S["name"] if kind == "c" else Data.SP[ref["sp"]]["n"]
	u["e"] = Game.S["el"] if kind == "c" else Data.SP[ref["sp"]]["el"]
	var box = Control.new()
	var w = UNIT_W * (1.3 if (kind == "f" and ref["sp"] == "rex") else 1.0)
	box.position = pos
	box.size = Vector2(w, w + 70)
	root.add_child(box)
	var spr: Control
	if kind == "f":
		var b = Button.new()
		b.flat = true
		b.icon = t
		b.expand_icon = true
		b.focus_mode = Control.FOCUS_NONE
		b.size = Vector2(w, w)
		b.pressed.connect(_on_foe_pressed.bind(u))
		spr = b
	else:
		var tr = TextureRect.new()
		tr.texture = t
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.flip_h = ally
		tr.size = Vector2(w, w)
		spr = tr
	box.add_child(spr)
	var tag = PanelContainer.new()
	tag.add_theme_stylebox_override("panel", _panel_style(Color(1, 0.97, 0.88, 0.93), Color("3a2414"), 10))
	tag.position = Vector2(10, w - 14)
	tag.custom_minimum_size = Vector2(w - 20, 0)
	box.add_child(tag)
	var vb = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	tag.add_child(vb)
	var nl = Label.new()
	var lv = int(Game.S["lv"]) if kind == "c" else int(ref["lv"])
	nl.text = "%s  Lv.%d  %s" % [u["n"], lv, Data.el_text(u["e"])]
	nl.add_theme_font_size_override("font_size", 18)
	nl.add_theme_color_override("font_color", Color("2b1d10"))
	vb.add_child(nl)
	var bar = ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 12)
	var bgs = StyleBoxFlat.new()
	bgs.bg_color = Color("5a4636")
	bgs.set_corner_radius_all(5)
	bar.add_theme_stylebox_override("background", bgs)
	var fill = StyleBoxFlat.new()
	fill.bg_color = Color("4cbf4a")
	fill.set_corner_radius_all(5)
	bar.add_theme_stylebox_override("fill", fill)
	vb.add_child(bar)
	var hl = Label.new()
	hl.add_theme_font_size_override("font_size", 15)
	hl.add_theme_color_override("font_color", Color("5a4636"))
	hl.visible = ally
	vb.add_child(hl)
	u["box"] = box
	u["spr"] = spr
	u["bar"] = bar
	u["fill"] = fill
	u["hp_label"] = hl
	u["home"] = pos
	units.append(u)
	return u

func st(u: Dictionary) -> Dictionary:
	return Game.cst() if u["k"] == "c" else Data.pst(u["r"])

func mx(u: Dictionary) -> int:
	return roundi(st(u)["hp"])

func alive(u) -> bool:
	return u != null and int(u["r"]["hp"]) > 0 and not u["cap"]

func _upd() -> void:
	for u in units:
		var m = mx(u)
		var ratio = clampf(float(u["r"]["hp"]) / m, 0.0, 1.0)
		u["bar"].max_value = 100
		u["bar"].value = ratio * 100
		u["fill"].bg_color = Color("e0472a") if ratio < 0.3 else (Color("e8b030") if ratio < 0.6 else Color("4cbf4a"))
		u["hp_label"].text = "내구력 %d/%d" % [int(u["r"]["hp"]), m]
		if not alive(u):
			var a = 0.0 if u["k"] == "f" else 0.4
			create_tween().tween_property(u["box"], "modulate:a", a, 0.4)

func say(t: String) -> void:
	log_label.text = "  " + t

func _head(t: String) -> void:
	cmd_title.set_meta("t", t)
	cmd_title.text = "%s · %d초" % [t, ceili(time_left)]

func _buttons(list: Array) -> void:
	for ch in cmd_box.get_children():
		ch.queue_free()
	for item in list:
		var b = Button.new()
		b.text = item[1]
		b.custom_minimum_size = Vector2(120, 56)
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(_choose.bind(item[0]))
		cmd_box.add_child(b)

func phase_c(fresh := false) -> void:
	phase = "c"
	picking = ""
	if fresh:
		cmd = {}
		time_left = 30.0
	_head("%s의 명령" % Game.S["name"])
	_buttons([["atk", "공격"], ["def", "방어"], ["cap", "포획"], ["meat", "고기 %d" % int(Game.S["meat"])], ["run", "도망"]])

func phase_p() -> void:
	phase = "p"
	picking = ""
	_head("%s의 명령" % P["n"])
	_buttons([["atk", "공격"], ["sk", Data.SP[P["r"]["sp"]]["sk"]], ["def", "방어"]])

func _process(dt: float) -> void:
	if not visible or phase == "x":
		return
	time_left -= dt
	cmd_title.text = "%s · %d초" % [cmd_title.get_meta("t", ""), maxi(0, ceili(time_left))]
	if time_left <= 0:
		var f: Variant = _first_alive()
		if not cmd.has("c"):
			cmd["c"] = {"t": "atk", "f": f}
		if alive(P) and not cmd.has("p"):
			cmd["p"] = {"t": "atk", "f": f}
		resolve()

func _first_alive() -> Variant:
	for f in F:
		if alive(f):
			return f
	return null

func _set_cmd(o: Dictionary) -> void:
	if phase == "c":
		cmd["c"] = o
		if alive(P):
			phase_p()
		else:
			resolve()
	else:
		cmd["p"] = o
		resolve()

func _choose(t: String) -> void:
	if phase == "x":
		return
	if t == "back":
		picking = ""
		if phase == "c": phase_c()
		else: phase_p()
		return
	if t == "cap" and boss:
		say("화산왕 일당은 포획할 수 없다!")
		return
	if t == "meat" and int(Game.S["meat"]) <= 0:
		say("고기가 없다!")
		return
	if t == "run" and boss:
		say("도망칠 수 없다!")
		return
	if t in ["atk", "cap", "sk"]:
		var live = F.filter(func(f): return alive(f))
		if live.size() == 1:
			_set_cmd({"t": t, "f": live[0]})
			return
		picking = t
		_head("대상 공룡을 누르세요")
		_buttons([["back", "취소"]])
		return
	_set_cmd({"t": t})

func _on_foe_pressed(u: Dictionary) -> void:
	if picking == "" or not alive(u) or phase == "x":
		return
	var t = picking
	picking = ""
	_set_cmd({"t": t, "f": u})

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func resolve() -> void:
	if phase == "x":
		return
	phase = "x"
	_buttons([])
	cmd_title.text = "전투 진행 중…"
	var acts = []
	acts.append({"u": C, "c": cmd.get("c", {"t": "atk"})})
	if alive(P):
		acts.append({"u": P, "c": cmd.get("p", {"t": "atk"})})
	for f in F:
		if alive(f):
			acts.append({"u": f, "c": {"t": "atk"}})
	for a in acts:
		var t = a["c"]["t"]
		var k = st(a["u"])["spd"] * randf_range(0.8, 1.2)
		if t == "def": k += 1000
		if t == "sk" and Data.SP[a["u"]["r"]["sp"]]["sk"] == "강타": k -= 1000
		a["k"] = k
	acts.sort_custom(func(a, b): return a["k"] > b["k"])
	for a in acts:
		if fled or not alive(C) or _first_alive() == null:
			break
		await _act(a["u"], a["c"])
	for u in units:
		u["def"] = false
	if fled:
		await _wait(0.3)
		_end("fled")
		return
	if not alive(C):
		await _lose()
		return
	if _first_alive() == null:
		await _win()
		return
	phase_c(true)

func _target(c: Dictionary) -> Variant:
	var f: Variant = c.get("f", null)
	if f != null and alive(f):
		return f
	return _first_alive()

func _act(u: Dictionary, c: Dictionary) -> void:
	if not alive(u):
		return
	if u["k"] == "f":
		var opts = [C]
		if alive(P):
			opts.append(P)
			opts.append(P)
		await _hit(u, opts[randi() % opts.size()], 1.0, "")
		return
	if u["k"] == "p" and int(u["r"]["loyal"]) < 60 and randf() < (60 - int(u["r"]["loyal"])) / 60.0 + 0.15:
		say("%s: \"NO!\" 말을 듣지 않는다… (충성도 %d)" % [u["n"], int(u["r"]["loyal"])])
		_pop(u, "NO!", Color.WHITE)
		_shake(u)
		await _wait(0.8)
		return
	match c["t"]:
		"def":
			u["def"] = true
			say("%s은(는) 방어 자세를 취했다." % u["n"])
			_pop(u, "방어", Color("8fd8ff"))
			await _wait(0.5)
		"atk":
			var d: Variant = _target(c)
			if d: await _hit(u, d, 1.0, "")
		"sk":
			var d: Variant = _target(c)
			if d == null: return
			if Data.SP[u["r"]["sp"]]["sk"] == "강타":
				await _hit(u, d, 1.6, "강타")
			else:
				await _hit(u, d, 0.65, "연속공격")
				if alive(d): await _hit(u, d, 0.65, "연속공격")
		"meat":
			if int(Game.S["meat"]) <= 0: return
			Game.S["meat"] = int(Game.S["meat"]) - 1
			var tg = C
			if alive(P) and float(P["r"]["hp"]) / mx(P) < float(C["r"]["hp"]) / mx(C):
				tg = P
			tg["r"]["hp"] = mini(mx(tg), int(tg["r"]["hp"]) + 40)
			say("고기를 먹였다! %s 내구력 +40" % tg["n"])
			_pop(tg, "+40", Color("6fe06a"))
			_upd()
			await _wait(0.7)
		"run":
			var fs = 0.0
			for f in F:
				if alive(f): fs = maxf(fs, st(f)["spd"])
			var ok = randf() < clampf(0.55 + (st(C)["spd"] - fs) / 50.0, 0.2, 0.9)
			say("무사히 도망쳤다!" if ok else "도망치지 못했다!")
			fled = ok
			await _wait(0.7)
		"cap":
			var d: Variant = _target(c)
			if d == null: return
			var ch = clampf(0.08 + 0.75 * (1.0 - float(d["r"]["hp"]) / mx(d)) - maxf(0, int(d["r"]["lv"]) - int(Game.S["lv"])) * 0.04, 0.03, 0.9)
			say("%s이(가) %s에게 밧줄을 던졌다…" % [Game.S["name"], d["n"]])
			_lunge(C)
			_shake(d)
			await _wait(0.9)
			if randf() < ch:
				if Game.S["pets"].size() >= 5:
					say("잡았지만 펫 자리가 꽉 찼다! (최대 5마리) 풀어 주었다.")
				else:
					d["r"]["loyal"] = randi_range(55, 70)
					d["r"]["exp"] = 0
					Game.S["pets"].append(d["r"])
					Game.S["dex"][d["r"]["sp"]] = true
					caught.append(d["r"])
					say("포획 성공! %s Lv.%d이(가) 동료가 되었다!" % [d["n"], int(d["r"]["lv"])])
				_pop(d, "포획!", Color("ffd23a"))
				d["cap"] = true
				_upd()
				await _wait(1.0)
			else:
				_pop(d, "실패", Color.WHITE)
				say("밧줄이 풀려 버렸다!")
				await _wait(0.65)

func _hit(A: Dictionary, D: Dictionary, m: float, sk: String) -> void:
	var a = st(A)
	var d = st(D)
	var nm = "%s%s의 %s!" % ["적 " if A["k"] == "f" else "", A["n"], sk if sk != "" else "공격"]
	_lunge(A)
	await _wait(0.16)
	if randf() < 0.03 + clampf((d["spd"] - a["spd"]) / 120.0, 0.0, 0.2):
		say("%s %s이(가) 피했다. MISS" % [nm, D["n"]])
		_pop(D, "MISS", Color.WHITE)
		_dodge(D)
		await _wait(0.65)
		return
	var cr = randf() < 0.04 + clampf((a["spd"] - d["spd"]) / 100.0, 0.0, 0.15)
	var em = Data.elm(A["e"], D["e"])
	var v = (a["atk"] * 1.75 if cr else a["atk"] * 1.4 - d["def"] * 0.6) * em * m * randf_range(0.9, 1.1)
	if D["def"]:
		v *= 0.6 if cr else 0.4
	var dmg = maxi(1, roundi(v))
	D["r"]["hp"] = maxi(0, int(D["r"]["hp"]) - dmg)
	_shake(D)
	_flash(D)
	_pop(D, str(dmg) + ("!" if cr else ""), Color("ffd23a") if cr else (Color.WHITE if D["k"] == "f" else Color("ff8a7a")))
	var note = ""
	if cr: note += " 크리티컬!"
	if em > 1.05: note += " (속성 유리)"
	elif em < 0.95: note += " (속성 불리)"
	if D["def"]: note += " (방어)"
	say("%s %s에게 %d%s" % [nm, D["n"], dmg, note])
	_upd()
	await _wait(0.72)
	if int(D["r"]["hp"]) <= 0:
		if D["k"] == "f":
			say("%s을(를) 쓰러뜨렸다!" % D["n"])
		elif D["k"] == "p":
			D["r"]["loyal"] = maxi(0, int(D["r"]["loyal"]) - 6)
			say("%s이(가) 기절했다… (충성도 -6)" % D["n"])
		else:
			say("%s이(가) 쓰러졌다…" % Game.S["name"])
		await _wait(0.7)

func _win() -> void:
	var ex = 0
	var sh = 0
	for f in F:
		if not f["cap"] and int(f["r"]["hp"]) <= 0:
			ex += int(f["r"]["lv"]) * 6 + 4
			sh += int(f["r"]["lv"]) * 2 + randi_range(0, 3)
	if boss:
		ex *= 3
	Game.S["shell"] = int(Game.S["shell"]) + sh
	say("승리! 경험치 +%d, 조개 +%d" % [ex, sh])
	await _wait(1.1)
	Game.S["exp"] = int(Game.S["exp"]) + ex
	while int(Game.S["exp"]) >= Data.need(Game.S["lv"]):
		Game.S["exp"] = int(Game.S["exp"]) - Data.need(Game.S["lv"])
		Game.S["lv"] = int(Game.S["lv"]) + 1
		Game.S["free"] = int(Game.S["free"]) + 3
		Game.S["hp"] = Game.cmax()
		say("%s 레벨 업! Lv.%d · 능력치 포인트 +3 (내구력 전부 회복)" % [Game.S["name"], int(Game.S["lv"])])
		_pop(C, "LEVEL UP", Color("ffd23a"))
		_flash(C)
		_upd()
		await _wait(1.3)
	if alive(P):
		var p = P["r"]
		p["exp"] = int(p["exp"]) + ex
		while int(p["exp"]) >= Data.need(p["lv"]):
			p["exp"] = int(p["exp"]) - Data.need(p["lv"])
			var o = Data.mhp(p)
			var g = Data.grow(p)
			p["lv"] = int(p["lv"]) + 1
			p["hp"] = maxi(0, int(p["hp"]) + Data.mhp(p) - o)
			p["loyal"] = mini(100, int(p["loyal"]) + 2)
			say("%s Lv.%d!  내구 +%d  공 +%d  방 +%d  순 +%d" % [P["n"], int(p["lv"]), g[0], g[1], g[2], g[3]])
			_pop(P, "LEVEL UP", Color("ffd23a"))
			_flash(P)
			_upd()
			await _wait(1.6)
	if boss:
		Game.S["boss"] = true
		say("화산왕을 쓰러뜨렸다! 부족의 영웅이 되었다!")
		await _wait(1.8)
	var keep = []
	for p in Game.S["pets"]:
		if int(p["loyal"]) <= 10:
			say("%s이(가) 주인을 떠났다… Leave" % Data.SP[p["sp"]]["n"])
			await _wait(1.4)
		else:
			keep.append(p)
	Game.S["pets"] = keep
	if Game.pet_by_id(Game.S["bp"]) == null and keep.size() > 0:
		Game.S["bp"] = keep[0]["id"]
	_end("win")

func _lose() -> void:
	say("눈앞이 캄캄해진다… 마을 치료소에서 깨어났다. (조개 10% 잃음)")
	await _wait(1.8)
	Game.S["shell"] = int(int(Game.S["shell"]) * 0.9)
	Game.heal_all()
	Game.S["x"] = 7
	Game.S["y"] = 13
	_end("lose")

func _end(result: String) -> void:
	phase = "x"
	visible = false
	Game.save()
	finished.emit(result, caught.duplicate())

# ---------- 연출 ----------
func _lunge(u: Dictionary) -> void:
	var b = u["box"]
	var dir = Vector2(36, 14) if u["k"] == "f" else Vector2(-36, -14)
	var tw = create_tween()
	tw.tween_property(b, "position", u["home"] + dir, 0.14)
	tw.tween_property(b, "position", u["home"], 0.16)

func _shake(u: Dictionary) -> void:
	var b = u["box"]
	var tw = create_tween()
	for x in [-12, 12, -6, 0]:
		tw.tween_property(b, "position", u["home"] + Vector2(x, 0), 0.07)

func _dodge(u: Dictionary) -> void:
	var b = u["box"]
	var tw = create_tween()
	tw.tween_property(b, "position", u["home"] + Vector2(26, -10), 0.15)
	tw.tween_property(b, "position", u["home"], 0.18)

func _flash(u: Dictionary) -> void:
	var s = u["spr"]
	var tw = create_tween()
	tw.tween_property(s, "modulate", Color(2.2, 2.2, 2.2), 0.12)
	tw.tween_property(s, "modulate", Color.WHITE, 0.2)

func _pop(u: Dictionary, text: String, col: Color) -> void:
	var l = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 40)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color("2b1d10"))
	l.add_theme_constant_override("outline_size", 8)
	l.position = u["box"].position + Vector2(u["box"].size.x / 2 - 50, 30)
	l.size = Vector2(100, 50)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(l)
	var tw = create_tween()
	tw.tween_property(l, "position:y", l.position.y - 50, 0.9)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.3)
	tw.tween_callback(l.queue_free)
