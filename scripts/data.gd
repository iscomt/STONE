extends Node
## 종 데이터와 계산 공식. 웹 시제품(돌도끼 원정대)의 공식을 그대로 옮겼다.

const EN := ["지", "수", "화", "풍"]
const ELC := [Color("4f9a3a"), Color("3a86c8"), Color("d9542b"), Color("c9900e")]
const GRADE_COLOR := {"S": Color("e8b020"), "A": Color("a060d8"), "B": Color("3a86d8"), "C": Color("4fa040"), "D": Color("8a8a8a"), "?": Color("7a5430")}

# b = 체/공/방/순 바탕 계수, el = 지/수/화/풍 (합 10)
const SP := {
	"fire": {"n": "꼬리불", "b": [22, 40, 14, 22], "el": [0, 0, 10, 0], "sk": "강타", "r": 1},
	"bronto": {"n": "물방울룡", "b": [32, 28, 20, 16], "el": [0, 10, 0, 0], "sk": "강타", "r": 1},
	"horn": {"n": "바위뿔", "b": [26, 28, 30, 14], "el": [10, 0, 0, 0], "sk": "강타", "r": 1},
	"dodo": {"n": "도도링", "b": [20, 32, 14, 30], "el": [0, 0, 0, 10], "sk": "연속공격", "r": 1},
	"boar": {"n": "멧돌돼지", "b": [28, 36, 18, 18], "el": [5, 0, 0, 5], "sk": "강타", "r": 1},
	"snail": {"n": "달팽돌", "b": [30, 22, 34, 12], "el": [5, 5, 0, 0], "sk": "강타", "r": 1},
	"rex": {"n": "화산왕", "b": [30, 46, 24, 22], "el": [0, 0, 10, 0], "sk": "강타", "r": 4},
}
const FIELD_POOL := ["fire", "bronto", "horn", "dodo", "boar", "snail"]
const STARTERS := ["fire", "bronto", "horn"]
const ELOPT := [[10, 0, 0, 0], [5, 5, 0, 0], [0, 10, 0, 0], [0, 5, 5, 0], [0, 0, 10, 0], [0, 0, 5, 5], [0, 0, 0, 10], [5, 0, 0, 5]]

var _tex := {}

func tex(key: String) -> Texture2D:
	if not _tex.has(key):
		_tex[key] = load("res://assets/%s.svg" % key)
	return _tex[key]

func pet_tex(sp: String) -> Texture2D:
	return tex("pet_" + sp)

func need(lv) -> int:
	lv = int(lv)
	return int(round(lv * lv * 4 + lv * 6 + 10))

func split10() -> Array:
	var a = [0, 0, 0, 0]
	for i in 10:
		a[randi() % 4] += 1
	return a

func pst(p: Dictionary) -> Dictionary:
	var r = p["raw"]
	return {
		"hp": r[0] * 4 + r[1] + r[2] + r[3],
		"atk": r[0] * 0.1 + r[1] + r[2] * 0.1 + r[3] * 0.05,
		"def": r[0] * 0.1 + r[1] * 0.1 + r[2] + r[3] * 0.05,
		"spd": r[3],
	}

func mhp(p: Dictionary) -> int:
	return roundi(pst(p)["hp"])

## 레벨업 1회. 표시 능력치(내구/공/방/순)가 몇 올랐는지 돌려준다.
func grow(p: Dictionary) -> Array:
	var o = pst(p)
	var rk = randi_range(470, 520)
	var a = split10()
	for k in 4:
		p["raw"][k] += (p["base"][k] + a[k]) * rk / 10000.0
	var n = pst(p)
	return [roundi(n.hp) - roundi(o.hp), roundi(n.atk) - roundi(o.atk), roundi(n.def) - roundi(o.def), roundi(n.spd) - roundi(o.spd)]

func mk_pet(sp: String, lv: int) -> Dictionary:
	var b = SP[sp]["b"]
	var base = []
	var raw = []
	var gd = 0
	var s10 = split10()
	for i in 4:
		var d = randi_range(-2, 2)
		gd += d
		base.append(b[i] + d)
		raw.append(26.0 * (b[i] + d + s10[i]) / 100.0)
	var p = {"id": "%d_%d" % [Time.get_ticks_usec(), randi() % 100000], "sp": sp, "lv": 1, "exp": 0,
		"base": base, "gd": gd, "raw": raw, "loyal": 70, "appr": false, "hp": 0}
	for l in range(2, lv + 1):
		grow(p)
		p["lv"] = l
	p["hp"] = mhp(p)
	return p

func grade(p: Dictionary) -> String:
	var g = int(p["gd"])
	if g >= 8: return "S"
	if g >= 5: return "A"
	if g >= 1: return "B"
	if g >= -3: return "C"
	return "D"

func shown_grade(p: Dictionary) -> String:
	return grade(p) if p.get("appr", false) else "?"

## 속성 배율: 유리하면 최대 1.3, 불리하면 최대 0.7
func elm(a: Array, d: Array) -> float:
	var s = 0.0
	for i in 4:
		for j in 4:
			if a[i] == 0 or d[j] == 0:
				continue
			if (i + 1) % 4 == j:
				s += a[i] * d[j]
			elif (j + 1) % 4 == i:
				s -= a[i] * d[j]
	return 1.0 + 0.3 * s / 100.0

func el_text(e: Array) -> String:
	var parts = []
	for i in 4:
		if e[i] > 0:
			parts.append("%s%d" % [EN[i], int(e[i])])
	return " ".join(parts)

func main_el_color(e: Array) -> Color:
	var best = 0
	for i in 4:
		if e[i] > e[best]:
			best = i
	return ELC[best]
