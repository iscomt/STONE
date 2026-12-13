extends CanvasLayer
## HUD, 캐릭터 생성, 펫 카드, 캐릭터 능력치, 장로, 포획 카드 연출

signal started

const TIPS := [
	"풀숲에선 야생 공룡이 떼로 튀어나온단다. 매 턴 너와 펫이 각각 한 번씩 행동하지.",
	"지는 수를, 수는 화를, 화는 풍을, 풍은 지를 이긴다. 속성은 합쳐서 10이란다.",
	"체력을 깎아 둘수록 밧줄 포획이 잘 되지. 레벨 1짜리를 잡아야 바탕을 제대로 볼 수 있어.",
	"같은 종이라도 타고난 바탕이 다르다. 좋은 놈을 찾을 때까지 몇 번이고 잡아 보거라.",
	"펫이 기절하면 충성도가 떨어진다. 60 아래면 'NO!' 하고 말을 안 듣고, 바닥나면 떠나 버리지.",
	"북쪽 화산 꼭대기의 화산왕은 부하 둘을 끼고 있다. 레벨 10은 넘겨서 가거라.",
]
const INK := Color("2b1d10")

var world: Node2D
var hud_label: Label
var hud: Control
var toast_label: Label
var dim: ColorRect
var modal: PanelContainer
var modal_box: VBoxContainer
var tip_i := 0
var T := {}

func _ready() -> void:
	layer = 3
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud)
	var hp = PanelContainer.new()
	hp.add_theme_stylebox_override("panel", _style(Color(1, 0.95, 0.84, 0.94), INK, 12))
	hp.position = Vector2(16, 14)
	hud.add_child(hp)
	hud_label = _label("", 22)
	hp.add_child(hud_label)
	var btns = HBoxContainer.new()
	btns.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	btns.offset_left = -400
	btns.offset_right = -16
	btns.offset_top = 14
	btns.alignment = BoxContainer.ALIGNMENT_END
	btns.add_theme_constant_override("separation", 10)
	hud.add_child(btns)
	btns.add_child(_button("캐릭터", show_character))
	btns.add_child(_button("펫 카드", show_pets))
	btns.add_child(_button("도감", show_dex))
	toast_label = _label("", 22)
	toast_label.add_theme_stylebox_override("normal", _style(Color(1, 0.97, 0.9, 0.96), INK, 12))
	toast_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast_label.offset_left = -420
	toast_label.offset_right = 420
	toast_label.offset_top = -100
	toast_label.offset_bottom = -40
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.modulate.a = 0
	hud.add_child(toast_label)
	dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.visible = false
	add_child(dim)
	modal = PanelContainer.new()
	modal.add_theme_stylebox_override("panel", _style(Color("f8ecd0"), Color("3a2414"), 18, 5))
	modal.visible = false
	add_child(modal)
	var sc = ScrollContainer.new()
	sc.custom_minimum_size = Vector2(900, 560)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	modal.add_child(sc)
	modal_box = VBoxContainer.new()
	modal_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modal_box.add_theme_constant_override("separation", 10)
	sc.add_child(modal_box)

# ---------- 공용 ----------
func _style(bg: Color, border: Color, radius := 12, bw := 3) -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

func _label(t: String, size := 20, col := INK) -> Label:
	var l = Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _button(t: String, cb: Callable, disabled := false) -> Button:
	var b = Button.new()
	b.text = t
	b.disabled = disabled
	b.custom_minimum_size = Vector2(110, 48)
	b.add_theme_font_size_override("font_size", 20)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	return b

func toast(t: String) -> void:
	toast_label.text = t
	var tw = create_tween()
	tw.tween_property(toast_label, "modulate:a", 1.0, 0.15)
	tw.tween_interval(2.4)
	tw.tween_property(toast_label, "modulate:a", 0.0, 0.4)

func refresh_hud() -> void:
	if Game.S.is_empty():
		hud.visible = false
		return
	hud.visible = true
	var zone = "화산 지대" if int(Game.S["y"]) <= 3 else ("초원" if int(Game.S["y"]) <= 10 else "부족 마을")
	hud_label.text = "%s  Lv.%d   내구력 %d/%d   조개 %d   고기 %d   · %s%s" % [Game.S["name"], int(Game.S["lv"]), int(Game.S["hp"]), Game.cmax(), int(Game.S["shell"]), int(Game.S["meat"]), zone, ("   (포인트 %d)" % int(Game.S["free"])) if int(Game.S["free"]) > 0 else ""]

func open_modal(title: String) -> VBoxContainer:
	for ch in modal_box.get_children():
		ch.queue_free()
	modal_box.add_child(_label(title, 34))
	dim.visible = true
	modal.visible = true
	modal.reset_size()
	modal.position = (get_viewport().get_visible_rect().size - Vector2(930, 590)) / 2
	if world: world.active = false
	return modal_box

func close_modal() -> void:
	dim.visible = false
	modal.visible = false
	if world: world.active = true
	refresh_hud()

func _row() -> HBoxContainer:
	var r = HBoxContainer.new()
	r.add_theme_constant_override("separation", 10)
	return r

func _tex_rect(t: Texture2D, s: float, flip := false) -> TextureRect:
	var tr = TextureRect.new()
	tr.texture = t
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(s, s)
	tr.flip_h = flip
	return tr

## 펫 카드: 테두리 = 급수(미감정은 나무색), 바탕 = 주 속성색
func card(p: Dictionary, width := 200.0) -> PanelContainer:
	var b = Data.SP[p["sp"]]
	var g = Data.shown_grade(p)
	var pc = PanelContainer.new()
	pc.custom_minimum_size = Vector2(width, 0)
	pc.add_theme_stylebox_override("panel", _style(Data.main_el_color(b["el"]).lerp(Color.WHITE, 0.65), Data.GRADE_COLOR[g], 14, 6))
	var vb = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	pc.add_child(vb)
	var top = _row()
	top.add_child(_label("%s급" % g if g != "?" else "미감정", 16, Data.GRADE_COLOR[g].darkened(0.2)))
	var sp = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	top.add_child(_label("★".repeat(int(b["r"])), 16, Color("c98a10")))
	vb.add_child(top)
	vb.add_child(_tex_rect(Data.pet_tex(p["sp"]), width - 40))
	vb.add_child(_label("%s  Lv.%d" % [b["n"], int(p["lv"])], 22))
	vb.add_child(_label(Data.el_text(b["el"]), 16, Data.main_el_color(b["el"]).darkened(0.3)))
	var s = Data.pst(p)
	vb.add_child(_label("공 %d  방 %d  순 %d\n내구 %d/%d  충성 %d" % [roundi(s.atk), roundi(s.def), roundi(s.spd), int(p["hp"]), roundi(s.hp), int(p["loyal"])], 16))
	return pc

# ---------- 캐릭터 생성 ----------
func show_create() -> void:
	T = {"name": "돌돌이", "look": 0, "el": 0, "pts": [0, 0, 0, 0], "st": ""}
	_draw_create()

func _draw_create() -> void:
	var box = open_modal("돌도끼 원정대")
	box.add_child(_label("공룡과 원시인이 함께 사는 작은 부족 마을. 캐릭터를 만들고 첫 펫과 함께 북쪽 화산의 화산왕을 물리치세요.", 18))
	var nr = _row()
	nr.add_child(_label("이름", 22))
	var le = LineEdit.new()
	le.text = T["name"]
	le.max_length = 6
	le.custom_minimum_size = Vector2(260, 44)
	le.add_theme_font_size_override("font_size", 22)
	le.text_changed.connect(func(t): T["name"] = t)
	nr.add_child(le)
	box.add_child(nr)
	box.add_child(_label("모습", 24))
	var lr = _row()
	for k in 2:
		var b = Button.new()
		b.icon = Data.tex("man_%d" % k)
		b.expand_icon = true
		b.custom_minimum_size = Vector2(110, 110)
		b.toggle_mode = true
		b.button_pressed = T["look"] == k
		b.focus_mode = Control.FOCUS_NONE
		var pick_look = func():
			T["look"] = k
			_draw_create()
		b.pressed.connect(pick_look)
		lr.add_child(b)
	box.add_child(lr)
	box.add_child(_label("속성 (합계 10)", 24))
	var er = HFlowContainer.new()
	for i in Data.ELOPT.size():
		var pick_el = func():
			T["el"] = i
			_draw_create()
		var b = _button(Data.el_text(Data.ELOPT[i]), pick_el)
		b.toggle_mode = true
		b.button_pressed = T["el"] == i
		er.add_child(b)
	box.add_child(er)
	var left = 20 - (T["pts"][0] + T["pts"][1] + T["pts"][2] + T["pts"][3])
	box.add_child(_label("능력치 20포인트 · 남은 %d   (체력 1 = 내구력 +4 · 완력 = 공격 · 건강 = 방어 · 스피드 = 순발)" % left, 22))
	var names = ["체력", "완력", "건강", "스피드"]
	for i in 4:
		var r = _row()
		var nl = _label(names[i], 22)
		nl.custom_minimum_size = Vector2(120, 0)
		r.add_child(nl)
		var minus = func():
			if T["pts"][i] > 0:
				T["pts"][i] -= 1
			_draw_create()
		r.add_child(_button("−", minus))
		var v = _label(str(T["pts"][i]), 22)
		v.custom_minimum_size = Vector2(50, 0)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		r.add_child(v)
		var plus = func():
			if left > 0:
				T["pts"][i] += 1
			_draw_create()
		r.add_child(_button("+", plus, left <= 0))
		box.add_child(r)
	box.add_child(_label("첫 펫 (Lv.1)", 24))
	var sr = _row()
	for s in Data.STARTERS:
		var b = Button.new()
		b.icon = Data.pet_tex(s)
		b.expand_icon = true
		b.text = "%s %s" % [Data.SP[s]["n"], Data.el_text(Data.SP[s]["el"])]
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.custom_minimum_size = Vector2(170, 190)
		b.toggle_mode = true
		b.button_pressed = T["st"] == s
		b.focus_mode = Control.FOCUS_NONE
		var pick_st = func():
			T["st"] = s
			_draw_create()
		b.pressed.connect(pick_st)
		sr.add_child(b)
	box.add_child(sr)
	box.add_child(_button("모험 시작", _start_game, left > 0 or T["st"] == ""))

func _start_game() -> void:
	var nm = T["name"].strip_edges()
	if nm == "":
		nm = "돌돌이"
	Game.new_game(nm, T["look"], Data.ELOPT[T["el"]].duplicate(), T["pts"].duplicate(), T["st"])
	close_modal()
	started.emit()
	toast("방향키(↗↘↙↖)나 마우스를 누르고 있으면 걸어요. 풀숲에서 야생 공룡이 나와요!")

# ---------- 캐릭터 ----------
func show_character() -> void:
	var box = open_modal("%s  Lv.%d  %s" % [Game.S["name"], int(Game.S["lv"]), Data.el_text(Game.S["el"])])
	var s = Game.cst()
	box.add_child(_label("내구력 %d/%d · 공격력 %d · 방어력 %d · 순발력 %d · 경험치 %d/%d" % [int(Game.S["hp"]), roundi(s.hp), roundi(s.atk), roundi(s.def), int(s.spd), int(Game.S["exp"]), Data.need(Game.S["lv"])], 20))
	box.add_child(_label("능력치 포인트 %d" % int(Game.S["free"]), 24))
	var names = ["체력", "완력", "건강", "스피드"]
	for i in 4:
		var r = _row()
		var nl = _label("%s  %d" % [names[i], int(Game.S["pts"][i])], 22)
		nl.custom_minimum_size = Vector2(200, 0)
		r.add_child(nl)
		var add_pt = func():
			var o = Game.cmax()
			Game.S["pts"][i] = int(Game.S["pts"][i]) + 1
			Game.S["free"] = int(Game.S["free"]) - 1
			Game.S["hp"] = int(Game.S["hp"]) + Game.cmax() - o
			Game.save()
			show_character()
		r.add_child(_button("+1", add_pt, int(Game.S["free"]) <= 0))
		box.add_child(r)
	var br = _row()
	var eat = func():
		Game.S["meat"] = int(Game.S["meat"]) - 1
		Game.S["hp"] = mini(Game.cmax(), int(Game.S["hp"]) + 40)
		Game.save()
		show_character()
	br.add_child(_button("고기 먹기 (%d)" % int(Game.S["meat"]), eat, int(Game.S["meat"]) <= 0))
	br.add_child(_button("닫기", close_modal))
	br.add_child(_button("처음부터", _confirm_reset))
	box.add_child(br)

func _confirm_reset() -> void:
	var b2 = open_modal("정말 처음부터 다시 할까요?")
	b2.add_child(_label("저장된 진행 상황이 모두 지워져요.", 20))
	var r2 = _row()
	r2.add_child(_button("지우고 새로 시작", _do_reset))
	r2.add_child(_button("취소", show_character))
	b2.add_child(r2)

func _do_reset() -> void:
	Game.delete_save()
	refresh_hud()
	show_create()

# ---------- 펫 카드 ----------
func show_pets() -> void:
	var box = open_modal("펫 카드 (%d/5)" % Game.S["pets"].size())
	box.add_child(_label("테두리 색 = 급수 (S 금 · A 보라 · B 파랑 · C 초록 · D 회색 · 미감정 나무). 급수는 마을 장로에게 감정받으세요.", 17))
	var grid = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	box.add_child(grid)
	for p in Game.S["pets"]:
		var col = VBoxContainer.new()
		col.add_child(card(p))
		var is_b = p["id"] == Game.S["bp"]
		if is_b:
			col.add_child(_label("전투 펫", 18, Color("b04010")))
		else:
			var set_bp = func():
				Game.S["bp"] = p["id"]
				Game.save()
				show_pets()
			col.add_child(_button("전투 펫으로", set_bp))
		var feed = func():
			Game.S["meat"] = int(Game.S["meat"]) - 1
			p["hp"] = mini(Data.mhp(p), int(p["hp"]) + 40)
			p["loyal"] = mini(100, int(p["loyal"]) + 3)
			Game.save()
			show_pets()
		col.add_child(_button("고기 주기 (%d)" % int(Game.S["meat"]), feed, int(Game.S["meat"]) <= 0))
		if Game.S["pets"].size() > 1:
			var release = func():
				Game.S["pets"].erase(p)
				if Game.S["bp"] == p["id"]:
					Game.S["bp"] = Game.S["pets"][0]["id"]
				Game.save()
				show_pets()
			col.add_child(_button("놓아주기", release))
		grid.add_child(col)
	box.add_child(_button("닫기", close_modal))

func show_dex() -> void:
	var box = open_modal("도감")
	var keys = Data.FIELD_POOL
	var have = 0
	for k in keys:
		if Game.S["dex"].has(k): have += 1
	box.add_child(_label("%d/%d종" % [have, keys.size()], 20))
	var grid = GridContainer.new()
	grid.columns = 6
	box.add_child(grid)
	for k in keys:
		var vb = VBoxContainer.new()
		var tr = _tex_rect(Data.pet_tex(k), 130)
		var known = Game.S["dex"].has(k)
		if not known:
			tr.modulate = Color(0, 0, 0, 0.35)
		vb.add_child(tr)
		vb.add_child(_label(Data.SP[k]["n"] if known else "???", 18))
		grid.add_child(vb)
	box.add_child(_button("닫기", close_modal))

# ---------- 마을 ----------
func on_interact(kind: String) -> void:
	match kind:
		"heal":
			Game.heal_all()
			Game.save()
			refresh_hud()
			toast("치료소: 너와 펫 모두 회복했다!")
		"elder":
			show_elder(true)

func show_elder(next_tip := false) -> void:
	if next_tip:
		tip_i += 1
	var box = open_modal("부족 장로")
	var r = _row()
	r.add_child(_tex_rect(Data.tex("man_2"), 120))
	r.add_child(_label("\"%s\"" % TIPS[tip_i % TIPS.size()], 20))
	r.get_child(1).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(r)
	box.add_child(_label("펫 감정 · 조개 20개 (가진 조개 %d)" % int(Game.S["shell"]), 24))
	box.add_child(_label("같은 종이라도 타고난 바탕(급수)이 달라요. S급은 625마리 중 1마리꼴.", 17))
	for p in Game.S["pets"]:
		var pr = _row()
		var nl = _label("%s Lv.%d   급수 %s" % [Data.SP[p["sp"]]["n"], int(p["lv"]), Data.shown_grade(p)], 22)
		nl.custom_minimum_size = Vector2(420, 0)
		pr.add_child(nl)
		var appraise = func():
			Game.S["shell"] = int(Game.S["shell"]) - 20
			p["appr"] = true
			Game.save()
			show_elder()
		pr.add_child(_button("감정", appraise, p.get("appr", false) or int(Game.S["shell"]) < 20))
		box.add_child(pr)
	box.add_child(_button("닫기", close_modal))

# ---------- 전투 후 ----------
func show_caught(p: Dictionary) -> void:
	var box = open_modal("새 펫 카드!")
	var holder = CenterContainer.new()
	holder.custom_minimum_size = Vector2(860, 440)
	box.add_child(holder)
	var c = card(p, 260)
	holder.add_child(c)
	c.pivot_offset = Vector2(130, 200)
	c.scale = Vector2(0.05, 1)
	var tw = create_tween()
	tw.tween_property(c, "scale", Vector2(1, 1), 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	box.add_child(_label("%s %s · 급수는 장로에게 감정받으면 카드 테두리 색으로 보여요." % [Data.SP[p["sp"]]["n"], "★".repeat(int(Data.SP[p["sp"]]["r"]))], 18))
	box.add_child(_button("확인", close_modal))

func show_ending() -> void:
	var box = open_modal("원정 성공!")
	box.add_child(_label("화산왕을 쓰러뜨리고 부족의 영웅이 되었다. 여기까지가 버티컬 슬라이스 범위예요. 좋은 바탕의 펫을 찾아 계속 사냥해 보세요.", 22))
	box.add_child(_button("확인", close_modal))
