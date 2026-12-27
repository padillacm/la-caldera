extends RefCounted
## Estado del juego. Todo progreso se DERIVA del diario real, así que
## registrar tarde el entrenamiento de ayer corrige también la penalización.

const P := preload("res://scripts/physio.gd")
const D := preload("res://scripts/data.gd")
const S := preload("res://scripts/story.gd")
const E := preload("res://scripts/events.gd")
const C := preload("res://scripts/calle.gd")

## Meta media del año respecto a la inicial, por nivel (incluye semanas suaves).
const YEAR_LOAD := [1.36, 0.96, 0.76]

var path := "user://caldera.json"
var fake_now := -1.0
var d := {}
var note := "" # aviso al cargar
var conflict := false # otra ventana guardó después

func fresh() -> Dictionary:
	return {"v": 1, "profile": {}, "start": today(), "log": {}, "owned": [], "spent": 0.0,
		"won": 0, "results": [], "next_fight": 4, "vol": 5, "look": 0, "months_seen": 0, "pages": 0, "page_day": -1, "tries": 0, "best": 0, "rev": 0, "health": [], "health_day": -1, "hide_body": false, "last_min": 30, "last_rpe": 5, "last_act": 0, "acts": {}, "last_day": -1, "scene": {}, "ending": {}, "calle": {"read": {}, "final": {}, "day": -1, "n": 0}, "planb": {}, "full": false, "ill_from": -1, "plans": [], "equip": ["jab", "directo"]}

func now() -> float:
	return fake_now if fake_now >= 0.0 else float(Time.get_unix_time_from_datetime_string(Time.get_datetime_string_from_system()))

## El día cambia a las 4:00, para que entrenar a medianoche cuente bien.
func today() -> int:
	return int(floor((now() - 4.0 * 3600.0) / 86400.0))

func read_file(p: String) -> Dictionary:
	if not FileAccess.file_exists(p):
		return {}
	var j = JSON.parse_string(FileAccess.get_file_as_string(p))
	return j if j is Dictionary and j.has("log") and j.has("profile") else {}

func load_game() -> void:
	d = fresh()
	note = ""
	for p in [path, path + ".bak"]:
		var j := read_file(p)
		if not j.is_empty():
			d.merge(j, true)
			upgrade()
			if p != path and FileAccess.file_exists(path):
				note = "Tu partida estaba dañada. Se recuperó la copia anterior: revisa el último día."
			return
	for p in [path, path + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.rename_absolute(p, p + ".corrupto-%d" % int(now()))
			note = "No se pudo leer tu partida. Se guardó aparte con el nombre .corrupto; no se borró."

## Completa partidas de versiones anteriores y limpia marcas de un reloj adelantado.
func upgrade() -> void:
	if not has_profile():
		return
	if d.plans.is_empty():
		d.plans = [{"day": d.start, "level": d.profile.level, "kg": d.profile.kg}]
	if d.health.is_empty() and d.profile.get("flag", false):
		d.health = [{"day": d.start, "limited": true}]
		if d.profile.get("cleared", false):
			d.health.append({"day": d.profile.get("cleared_day", d.start), "limited": false})
	# Con el reloj atrasado no se limpia nada: antes hay que preguntar por la fecha.
	var sane: bool = today() >= int(d.last_day)
	if sane:
		d.ill_from = mini(int(d.ill_from), today())
	for k in d.log:
		if sane and int(k) > today():
			d.log[k].erase("ill")
		for s in d.log[k].get("sessions", []):
			s.merge({"name": "Entrenamiento", "min": 0.0, "rpe": 5.0, "kcal": 0.0, "zones": [], "gain": {}, "met": 3.8, "kind": "C", "q": 1.0, "rest": false, "ref": 120.0, "at": int(k) * 86400.0 + 64800.0})

## No pisa una partida más nueva (otra ventana) ni cambia un archivo bueno por uno a medias.
func save() -> bool:
	var disk := read_file(path)
	conflict = int(disk.get("rev", 0)) > int(d.rev)
	if conflict:
		return false
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	d.rev = int(d.rev) + 1
	f.store_string(JSON.stringify(d))
	var bad := f.get_error() != OK
	f.close()
	if bad or read_file(path + ".tmp").is_empty():
		d.rev -= 1
		return false
	if not disk.is_empty():
		DirAccess.copy_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(path + ".tmp", path) == OK

func has_profile() -> bool:
	return not d.profile.is_empty()

func entry(day: int) -> Dictionary:
	var k := str(day)
	if not d.log.has(k):
		d.log[k] = {}
	return d.log[k]

func peek(day: int) -> Dictionary:
	return d.log.get(str(day), {})

## Historial de nivel y peso: cambiarlos hoy no reescribe el pasado.
func set_plan(lv: int, kg: float) -> void:
	d.profile.level = lv
	d.profile.kg = kg
	# Si hoy ya entrenaste, rige desde mañana: no cambia una semana que acabas de cumplir.
	var from := today() + int(trained(peek(today())))
	d.plans = d.plans.filter(func(x): return int(x.day) < from)
	d.plans.append({"day": from, "level": lv, "kg": kg})

func plan_at(day: int) -> Dictionary:
	var out: Dictionary = d.plans[0]
	for x in d.plans:
		if int(x.day) <= day:
			out = x
	return out

func level() -> Dictionary:
	return D.LEVELS[int(plan_at(today()).level)]

func rest_kcal(kg: float) -> float:
	return P.bmr(kg, d.profile.cm, d.profile.age, d.profile.sex)

func bmr() -> float:
	return rest_kcal(d.profile.kg)

func base_goal(day := -1) -> float:
	return plan_goal(plan_at(today() if day < 0 else day))

func plan_goal(x: Dictionary) -> float:
	var lv: Dictionary = D.LEVELS[int(x.level)]
	return P.active_kcal(lv.met, x.kg, lv.min, rest_kcal(x.kg))

## Historial médico: cambiarlo hoy no reescribe los meses pasados.
## Sin visto bueno no hay faltas: el juego nunca debe empujar a entrenar.
func set_limited(on: bool) -> void:
	d.health = d.health.filter(func(x): return int(x.day) != today())
	d.health.append({"day": today(), "limited": on})

func excused(day: int) -> bool:
	var out := false
	for x in d.health:
		if int(x.day) <= day:
			out = x.limited
	return out

func limited() -> bool:
	return excused(today())

func check_in(sleep: float, sore: float, ago := 0) -> void:
	var e := entry(today() - ago)
	e.sleep = sleep
	e.sore = sore
	e.needed = readiness(ago) < 40.0

func set_ill(on: bool) -> void:
	sync_ill()
	d.ill_from = today() if on else -1
	if on:
		entry(today()).ill = true
	else:
		entry(today()).erase("ill")

func sync_ill() -> void:
	if int(d.ill_from) >= 0:
		for day in range(int(d.ill_from), today() + 1):
			entry(day).ill = true

## ago: días atrás, para valorar bien una sesión registrada tarde.
func fatigue(ago := 0) -> Dictionary:
	var out := {}
	var ref := today() - ago
	var at := now() - 86400.0 * ago
	var sleep: float = peek(ref).get("sleep", 0.0)
	for z in D.ZONES:
		out[z] = 0.0
	for day in range(ref - 5, ref + 1):
		for s in peek(day).get("sessions", []):
			var r := P.residual(s.rpe, s.min, (at - s.at) / 3600.0, sleep)
			for z in s.zones:
				out[z] = minf(1.0, out[z] + r)
	return out

func readiness(ago := 0) -> float:
	var e := peek(today() - ago)
	return P.readiness(fatigue(ago).values().max(), e.get("sleep", 0.0), e.get("sore", 0.0))

## Día en que el juego pide no entrenar: enfermo o con dolor intenso.
static func unwell(e: Dictionary) -> bool:
	return e.get("ill", false) or e.get("sore", 0.0) >= 7.0

## ¿Esta sesión cuenta? No suma lo pasivo, lo hecho sin visto bueno médico ("lim") ni lo
## entrenado ya enfermo o con dolor intenso ("sick"). Si se corrige esa marca, vuelve a contar.
static func pays(e: Dictionary, s: Dictionary) -> bool:
	return not (s.get("rest", false) or s.get("lim", false) or (s.get("sick", false) and unwell(e)))

static func trained(e: Dictionary) -> bool:
	var m := 0.0
	for s in e.get("sessions", []):
		if pays(e, s):
			m += s.min
	return m >= 10.0

static func is_rest(e: Dictionary) -> bool:
	return e.get("rest", false) and not trained(e)

func mark_rest(hand := false) -> void:
	var e := entry(today())
	if hand:
		e.hand = true
	if e.get("rest", false):
		return
	e.needed = e.get("needed", false) or readiness() < 40.0
	e.rest = true

## REGLA DE JUEGO: lo máximo creíble para una sesión, el doble de la estimación.
func kcal_top(src: Dictionary, minutes: float) -> float:
	return minf(2.0 * P.active_kcal(src.met, d.profile.kg, minutes, bmr()), 16.0 * d.profile.kg * minutes / 60.0)

func add_session(src: Dictionary, minutes: float, rpe: float, watch_kcal := 0.0, ago := 0) -> Dictionary:
	var k := P.active_kcal(src.met, d.profile.kg, minutes, bmr())
	if watch_kcal > 0.0:
		k = minf(watch_kcal, kcal_top(src, minutes))
	var worst := 0.0
	var f := fatigue(ago)
	for z in src.zones:
		worst = maxf(worst, f[z])
	var s := {"name": src.name, "min": minutes, "rpe": rpe, "kcal": k, "zones": src.zones, "gain": src.gain, "met": src.met, "kind": src.kind,
		"at": now() - 86400.0 * ago, "q": 0.6 if worst > 0.5 else 1.0,
		"rest": src.kind == "R", "lim": excused(today() - ago), "sick": unwell(peek(today() - ago)),
		"ref": level().min * 6.0 * level().days / 4.0}
	if s.rest and ago == 0:
		mark_rest()
	var e := entry(today() - ago)
	if s.rest and ago > 0:
		e.rest = true
	if not e.has("sessions"):
		e.sessions = []
	e.sessions.append(s)
	return s

## Qué toca hoy según la semana tipo, lo ya hecho y los descansos que quedan.
static func suggest(lv: Dictionary, w: Dictionary, pos: int) -> String:
	var k: String = lv.week[pos]
	if w.F >= lv.F and w.C >= lv.C:
		return "R"
	var need: int = maxi(0, lv.F - w.F) + maxi(0, lv.C - w.C)
	if k == "R":
		if w.R < 7 - int(lv.days) and (7 - pos > need or (w.last == "F" and w.C >= lv.C)):
			return "R"
		k = "F" if w.last != "F" else "C"
	if w[k] >= lv[k]:
		k = "C" if k == "F" else "F"
	# Nunca fuerza dos días seguidos, aunque hayas movido la semana.
	if k == "F" and w.prev == "F":
		k = "C" if w.C < lv.C else "R"
	return k

## Tipo que se acredita al día. Lo mixto cuenta como lo que falte.
static func day_kind(e: Dictionary, lv: Dictionary, w: Dictionary) -> String:
	var mins := {"F": 0.0, "C": 0.0, "M": 0.0}
	for s in e.get("sessions", []):
		if mins.has(s.kind):
			mins[s.kind] += s.min
	var need := "F" if w.F < lv.F and (w.last != "F" or w.C >= lv.C) else "C"
	mins[need] += mins.M
	if mins.F >= 10.0 and mins.C >= 10.0:
		return need
	return "F" if mins.F > mins.C else "C"

## Días pasados (hasta 7) de los que el juego no sabe nada, del más viejo al más nuevo.
func pending_days() -> Array:
	sync_ill()
	var out := []
	for day in range(maxi(int(d.start), today() - 7), today()):
		var e := peek(day)
		if blank(e):
			out.append(day)
	return out

static func blank(e: Dictionary) -> bool:
	return not (e.has("sessions") or e.get("rest", false) or e.get("ill", false) or e.get("asked", false))

## Días en blanco seguidos hasta ayer: una ausencia larga se pregunta de una sola vez.
func gap_days() -> Array:
	sync_ill()
	var out := []
	var day := today() - 1
	while day >= int(d.start) and blank(peek(day)):
		out.push_front(day)
		day -= 1
	return out

## El reloj del PC estaba mal: mueve toda la partida para que su último día sea hoy.
func shift_days(by: int) -> void:
	var log := {}
	for k in d.log:
		for s in d.log[k].get("sessions", []):
			s.at += by * 86400.0
		log[str(int(k) + by)] = d.log[k]
	d.log = log
	for k in ["start", "last_day"]:
		d[k] = int(d[k]) + by
	for k in ["health_day", "page_day", "ill_from"]:
		if int(d[k]) >= 0:
			d[k] = int(d[k]) + by
	for x in d.plans + d.health:
		x.day = int(x.day) + by
	for x in [d.calle, d.planb]:
		for k in ["day", "miss"]:
			if int(x.get(k, -1)) >= 0:
				x[k] = int(x[k]) + by

## El reloj solo se adelantó un tiempo: el diario se queda en su sitio y se borra lo futuro.
func trim_future() -> void:
	var t := today()
	for k in d.log.keys():
		if int(k) > t:
			d.log.erase(k)
	for k in ["start", "last_day", "health_day", "page_day", "ill_from"]:
		d[k] = mini(int(d[k]), t)
	for x in d.plans + d.health:
		x.day = mini(int(x.day), t)
	for x in [d.calle, d.planb]:
		for k in ["day", "miss"]:
			if x.has(k):
				x[k] = mini(int(x[k]), t)

func future_sessions() -> int:
	var out := 0
	for k in d.log:
		if int(k) > today():
			out += d.log[k].get("sessions", []).size()
	return out

# ---------------------------------------------------------------- corregir el diario
## Quita algo de un día. Devuelve false, sin tocar nada, si esas brasas ya se gastaron.
func undo_entry(day: int, what: String, i := 0) -> bool:
	var snap: Dictionary = d.log.duplicate(true)
	var had: float = sim().embers
	var e := entry(day)
	if what == "session":
		var s: Dictionary = e.sessions[i]
		e.sessions.remove_at(i)
		# El descanso sigue si lo marcaste a mano o queda otra sesión pasiva.
		if s.get("rest", false) and not e.get("hand", false) and not e.sessions.any(func(x): return x.get("rest", false)):
			e.erase("rest")
		if e.sessions.is_empty():
			e.erase("sessions")
		if not trained(e):
			e.erase("calor")
	else:
		e.erase(what)
		if what == "rest":
			e.erase("hand")
	if had >= 0.0 and sim().embers < -0.01:
		d.log = snap
		return false
	return true

# ---------------------------------------------------------------- La calle
## Calor de cada vecino, derivado del diario: 1 por día entrenado, 2 al volver tras
## 4 días o más, y como máximo 4 días por semana para no premiar el exceso.
func heat() -> Dictionary:
	var h := {}
	var week := {}
	var last := -1
	for day in range(int(d.start), today() + 1):
		var e := peek(day)
		if not trained(e):
			continue
		var wk := (day - int(d.start)) / 7
		if e.get("calor", "") != "" and week.get(wk, 0) < 4:
			week[wk] = week.get(wk, 0) + 1
			h[e.calor] = h.get(e.calor, 0) + (2 if last >= 0 and day - last >= 4 else 1)
		last = day
	return {"by": h, "week": week}

func arrived(x: Dictionary) -> bool:
	return today() - int(d.start) >= int(x.week) * 7

## Vecinos que todavía pueden recibir calor (24 = sus 8 escenas).
func cold_ones() -> Array:
	var h: Dictionary = heat().by
	return C.PEOPLE.filter(func(x): return arrived(x) and h.get(x.id, 0) < 24)

## Día entrenado (hasta 7 atrás) que aún no tiene ventana elegida, o -1.
func heat_day() -> int:
	if cold_ones().is_empty():
		return -1
	var week: Dictionary = heat().week
	for day in range(maxi(int(d.start), today() - 7), today() + 1):
		if trained(peek(day)) and not peek(day).has("calor") and week.get((day - int(d.start)) / 7, 0) < 4:
			return day
	return -1

func scenes_read(id: String) -> int:
	return int(d.calle.read.get(id, 0))

func scenes_ready(id: String) -> int:
	return maxi(0, mini(8, heat().by.get(id, 0) / 3) - scenes_read(id))

## Las visitas son para los días sin entrenar: dos como máximo.
func can_visit() -> bool:
	return not trained(peek(today())) and (int(d.calle.day) != today() or int(d.calle.n) < 2)

func visit(id: String) -> void:
	d.calle.n = int(d.calle.n) + 1 if int(d.calle.day) == today() else 1
	d.calle.day = today()
	d.calle.read[id] = scenes_read(id) + 1

func someone_waits() -> String:
	if can_visit():
		for x in C.PEOPLE:
			if scenes_ready(x.id) > 0:
				return x.name.get_slice(",", 0)
	return ""

static func new_month() -> Dictionary:
	return {"days": 0, "weeks": 0, "miss": 0, "slept": 0, "slept_ok": 0, "excused": 0, "kcal": 0.0, "goal": 0.0, "credit": 0.0, "near": 0, "full": 0.0, "trained": 0, "spells": 0, "score": 0, "grade": 0}

## REGLA DE JUEGO: nota del mes (28 días). 60 calorías entrenadas frente
## a la meta , 25 sin faltas, 15 sueño.
## -1 = pausa: medio mes o más sin visto bueno médico no se evalúa, salvo para bien.
static func grade_month(mo: Dictionary) -> void:
	var share: float = minf(1.0, mo.credit / maxf(1.0, mo.goal))
	var rest: float = share * (7.5 if mo.slept == 0 else 15.0 * mo.slept_ok / mo.slept)
	mo.score = int(round(60.0 * share + maxf(0.0, 25.0 - 3.0 * mo.miss) + rest))
	# Casi todo el mes en pausa, regreso suave o cuerpo agotado: no hay con qué evaluar.
	var thin: bool = mo.goal <= 0.0 or (mo.goal < 0.4 * mo.full and mo.trained < 6)
	# REGLA DE JUEGO: enfermar 4 veces o más en un mes tampoco se evalúa. Una enfermedad larga sí.
	if thin or mo.spells >= 4 or (mo.excused >= 14 and mo.score < 60):
		mo.grade = -1
	else:
		mo.grade = 3 if mo.score >= 85 else (2 if mo.score >= 65 else (1 if mo.score >= 35 else 0))

## Suceso que corresponde al último mes, según el camino recorrido.
static func event_of(months: Array, won := 0) -> String:
	var g: int = months[-1].grade
	if g < 0:
		return E.PAUSED
	var before: int = months[-2].grade if months.size() > 1 else -1
	var nth := -1
	for x in months:
		if x.grade == g or (g >= 2 and x.grade >= 2):
			nth += 1
	var after := won >= 12
	var list: Array = ([E.AFTER.low, E.AFTER.low, E.AFTER.good, E.AFTER.good] if after else [E.BAD, E.MIXED, E.GOOD, E.GOOD])[g]
	var out: String = list[nth % list.size()]
	if g >= 2 and before == 0:
		out = (E.AFTER.back if after else E.COMEBACK) + "\n\n" + out
	elif g == 0 and before >= 2 and not after:
		out = E.FALL + "\n\n" + out
	return out

## Recorre el diario completo y devuelve la situación actual.
func sim() -> Dictionary:
	sync_ill()
	var r := {"fire": 60.0, "miss": 0, "misses": 0, "trained": 0, "rhythm": 1.0, "embers": 0.0,
		"students": 3.0, "goal": 0.0, "today_kcal": 0.0, "streak": 0, "pending": 0.0, "gains": {}, "recent": 0,
		"fat": 0.0, "fat_seen": 0.0, "muscle": 0.0, "weeks": 0, "hist": [], "marks": [], "days": [], "comebacks": 0, "extra": false}
	var st := {"poder": 5.0, "resistencia": 5.0, "velocidad": 5.0, "temple": 5.0}
	var t := maxi(today(), int(d.start))
	var mult := 1.0
	var last_plan := plan_at(int(d.start))
	var mo := new_month()
	r.months = []
	r.level = 1.0 # estado del gimnasio, 0-4
	r.threat = 0.0 # terreno que gana El Otro
	r.last = -1
	var idle := 0
	var run := 0 # días enfermo seguidos
	var back := 0 # días de regreso suave que quedan
	var back0 := 1
	var seq := 0 # días seguidos entrenando
	var idle_f := 0
	var away := 0 # días sin entrenar, para contar regresos
	var p0 := plan_at(int(d.start))
	var pct := P.fat_pct(p0.kg, d.profile.cm, d.profile.age, d.profile.sex)
	var cap := P.muscle_cap(p0.kg, pct)
	var pos := -1
	var block := 0
	var kept := {} # meta alcanzada en cada nivel, por si vuelves a él
	var w := {"F": 0, "C": 0, "R": 0, "last": "", "done": false, "t": 0, "got": 0.0, "prev": ""}
	var drop := 19.0 if "ladrillo" in d.owned else 25.0
	var draw := 26.0 if "tiro" in d.owned else 20.0
	for day in range(int(d.start), t + 1):
		var e := peek(day)
		var lv: Dictionary = D.LEVELS[int(plan_at(day).level)]
		# Enfermar congela, pero nunca borra lo que ya entrenaste ese día.
		var sick: bool = e.get("ill", false)
		var ill: bool = sick and not trained(e)
		if sick and run == 0:
			mo.spells += 1
		if ill and day < t:
			run += 1
			w.prev = ""
			seq = 0
			r.days.append("P")
			away += 1
			continue
		# Entrenado y enfermo el mismo día: suma, pero no mueve el calendario.
		var frozen: bool = sick and pos >= 0
		if frozen and day < t or excused(day):
			run += 1
		elif run > 0 and not sick:
			# REGLA DE JUEGO: regreso suave de tantos días como duró la pausa, entre 3 y 14
			# (28 si fue de 4 semanas o más). Recaer nunca lo acorta.
			back = maxi(back, clampi(run, 3, 28 if run >= 28 else 14))
			back0 = back
			if run >= 28:
				mult = minf(mult, 1.0)
			elif run >= 14:
				mult = maxf(mult * 0.8, 0.7)
			run = 0
		if not frozen:
			pos += 1
		if pos == 7:
			# La semana se cierra con el nivel que tenía, no con el que elijas hoy.
			var old: Dictionary = D.LEVELS[int(last_plan.level)]
			r.hist.append(w.done)
			if w.done:
				# La meta sube a medio paso si no la estás alcanzando.
				var up: bool = w.got >= 0.8 * mini(w.t, int(old.days))
				mult = minf(mult * ((1.03 if up else 1.015) if block % 4 != 3 else 1.0), old.cap)
			elif w.t >= int(old.days) - 1 and w.F > 0 and w.C > 0:
				# Semana casi cumplida: la historia avanza, pero la meta no sube.
				r.weeks += 1
				mo.near += 1
			elif w.t == 0:
				mult = maxf(mult * 0.9, 0.7)
			pos = 0
			block += 1
			w = {"F": 0, "C": 0, "R": 0, "last": w.last, "done": false, "t": 0, "got": 0.0, "prev": w.prev}
			r.marks = []
		# Al cambiar de nivel: subir continúa desde la meta actual; bajar vuelve a la base,
		# o a la que ya tenías en ese nivel.
		var pl := plan_at(day)
		if int(pl.level) != int(last_plan.level):
			kept[int(last_plan.level)] = mult
			if int(pl.level) > int(last_plan.level):
				mult = clampf(plan_goal(last_plan) * mult / base_goal(day), 1.0, lv.cap)
			else:
				mult = maxf(minf(mult, 1.0), minf(kept.get(int(pl.level), 0.0), lv.cap))
		# Un peso nuevo de la báscula corrige la cifra de grasa, pero no el dibujo.
		if not is_equal_approx(pl.kg, last_plan.kg):
			r.fat_seen = pl.kg - p0.kg - r.muscle
		last_plan = pl
		if mo.days == 28 and not frozen:
			grade_month(mo)
			r.months.append(mo)
			r.last = mo.grade
			if mo.grade >= 0:
				match mo.grade:
					0: r.level = maxf(0.0, r.level - 0.5)
					# Entrenar a medias desgasta hasta dejarlo humilde.
					1: r.level = maxf(1.0, r.level - 0.25)
					# BRASA no pasa de querido: lo legendario exige meses de FUEGO.
					2: r.level = maxf(r.level, minf(3.0, r.level + 0.2))
					3: r.level = minf(4.0, r.level + 0.3)
				r.threat = clampf(r.threat + [0.03, 0.01, 0.0, -0.01][mo.grade], -0.04, 0.2)
			mo = new_month()
		mo.days += int(not frozen)
		mo.excused += int(excused(day))
		if e.get("sleep", 0.0) > 0.0:
			mo.slept += 1
			mo.slept_ok += int(e.sleep >= 7.0)
		var easy := block % 4 == 3
		var ease: float = (0.8 if r.last == 0 else 1.0) * ((0.5 if back * 2 > back0 else 0.75) if back > 0 else 1.0)
		var goal_c: float = base_goal(day) * mult * (0.7 if easy else 1.0) * ease
		# La fuerza gasta menos por minuto: misma duración que el cardio, meta de kcal menor.
		var goal_f: float = goal_c * P.active_kcal(3.5, pl.kg, lv.min, rest_kcal(pl.kg)) / base_goal(day)
		var limit := goal_c * 1.5
		r.goal = goal_c
		# Meta y calorías del mes cuentan los mismos días: nada se premia ni se exige en pausa.
		var counted: bool = back == 0 and not sick and not excused(day)
		var share: float = (goal_f * lv.F + goal_c * lv.C) / 7.0
		if not frozen and day < t:
			mo.full += share
			if counted and (trained(e) or not e.get("needed", false)):
				mo.goal += share
		if day == t:
			r.today = suggest(lv, w, pos)
			if r.miss >= 4 and r.today == "R":
				r.today = "F" if w.last == "C" else "C"
			r.tired = readiness() < 40.0
			r.seq = seq
			if r.tired or seq >= 7:
				r.today = "R"
			r.back = back
			r.limit = limit
			if r.today == "F":
				r.goal = goal_f
			r.limit = r.goal * 1.5
			r.rests = maxi(0, 7 - int(lv.days) - int(w.R))
			r.easy = easy
			r.pos = pos
			r.block = block
			if ill:
				r.days.append("P")
				break
		if trained(e):
			r.goal = goal_f if day_kind(e, lv, w) == "F" else goal_c
			limit = r.goal * 1.5
			r.limit = limit
		# Las estadísticas suben con las calorías de entrenamiento: 1.0 = la meta inicial de ese día.
		var kcal := 0.0
		# Subir de nivel nunca hace que tus calorías valgan menos; si bajas, la vara baja contigo.
		var ref: float = plan_goal({"level": mini(int(p0.level), int(pl.level)), "kg": pl.kg}) * (goal_f / goal_c if trained(e) and day_kind(e, lv, w) == "F" else 1.0)
		for s in e.get("sessions", []):
			# Lo pasivo (descanso, movilidad, yoga) nunca suma calorías.
			if trained(e) and pays(e, s):
				kcal += s.kcal
		# REGLA DE JUEGO: con dolor intenso no hay premio por pasarse de la meta.
		if e.get("sore", 0.0) >= 7.0:
			limit = r.goal
			r.limit = limit
		var credit := minf(kcal, limit)
		# Días de más (7 seguidos, o ya cumplidos los de tu nivel): cuidan el fuego, sin brasas ni mejoras.
		var extra := false
		if trained(e):
			var dk := day_kind(e, lv, w)
			extra = seq >= 7 or (w.t >= int(lv.days) and w[dk] >= lv[dk])
		if day == t:
			r.extra = extra
		for s in e.get("sessions", []):
			if extra or kcal <= 0.0 or not pays(e, s):
				continue
			var l: float = s.kcal * credit / kcal / ref
			for k in s.gain:
				var g: float = 0.55 * s.gain[k] * l * s.q / (1.0 + st[k] / 12.0)
				if day < t:
					st[k] += g * P.sleep_factor(peek(day + 1).get("sleep", 0.0))
				else:
					r.pending += g
					r.gains[k] = r.gains.get(k, 0.0) + g
		if day == t:
			r.today_kcal = kcal
		if day < t:
			r.fat = P.fat_step(r.fat, credit) # el dibujo no premia pasarse
			r.fat_seen = P.fat_step(r.fat_seen, kcal)
			var lift := 0.0
			for s in e.get("sessions", []):
				if s.gain.get("poder", 0.0) >= 0.5 and s.min >= 10.0 and pays(e, s):
					lift = maxf(lift, s.q)
			idle_f = 0 if lift > 0.0 else idle_f + 1
			if lift > 0.0:
				r.muscle = P.muscle_step(r.muscle, cap, lift * P.sleep_factor(peek(day + 1).get("sleep", 0.0)))
			r.muscle = P.muscle_idle(r.muscle, idle_f)
		if trained(e):
			var kind := day_kind(e, lv, w)
			r.days.append(kind)
			r.comebacks += int(away >= 4 and r.trained > 0)
			away = 0
			# Alternar fuerza y cardio da 20% más de brasas.
			r.alt = w.last != "" and w.last != kind
			r.embers += (0.0 if extra else credit) * (1.2 if r.alt else 1.0) * (1.1 if r.last == 3 else 1.0)
			w[kind] += 1
			w.t += 1
			seq += 1
			w.last = kind
			w.prev = kind
			if not w.done and w.F >= lv.F and w.C >= lv.C:
				w.done = true
				r.weeks += 1
				mo.weeks += 1
			if not frozen:
				r.marks.append(kind)
			r.fire = minf(100.0, r.fire + draw * credit / r.goal)
			r.miss = 0
			r.trained += 1
			mo.trained += 1
			mo.kcal += kcal
			if not extra:
				w.got += minf(1.0, kcal / r.goal)
			if counted and not extra: # los días de más no compensan los que faltaron
				mo.credit += minf(kcal, r.goal) # pasarse un día no compensa faltar otro
			r.streak += 1
			r.rhythm = minf(1.0, r.rhythm + 0.15)
			r.students = minf(15.0, r.students + 0.15)
			idle = 0
		else:
			idle += 1
			# No gasta descansos: cuerpo agotado, regreso de una enfermedad o ayer hubo fuerza.
			var need: bool = e.get("needed", false) or back > 0 or seq >= 7 or (lv.week[pos] != "R" and w.prev == "F" and suggest(lv, w, pos) == "R")
			w.prev = ""
			seq = 0
			var ok: bool = need or ((is_rest(e) or lv.week[pos] == "R" or w.done) and w.R < 7 - int(lv.days))
			if ok and not need:
				w.R += 1
			if day == int(d.start) or excused(day):
				ok = true
			r.days.append("P" if excused(day) or sick else ("H" if day == t and not is_rest(e) else ("R" if ok else "X")))
			away += 1
			if day < t:
				r.marks.append("R" if ok else "X")
				if not ok:
					r.miss += 1
					r.misses += 1
					mo.miss += 1
					r.streak = 0
					r.fire = maxf(0.0, r.fire - drop)
					r.rhythm = maxf(0.7, r.rhythm - 0.08)
					if r.miss >= 2:
						r.students = maxf(0.0, r.students - 1.0)
					if t - day <= 28:
						r.recent += 1
			for k in st:
				st[k] *= P.detrain(k, idle)
		back = maxi(0, back - 1)
	# Declarar tarde una enfermedad no quita semanas ya cumplidas.
	r.weeks = maxi(r.weeks, int(d.best))
	r.month = mo
	r.gym = int(r.level + 0.001)
	r.out = r.miss >= 4
	if r.out:
		r.fire = 0.0
	r.stats = st
	# Lo que este plan puede lograr en 48 semanas, según la misma fórmula.
	var lv0: Dictionary = D.LEVELS[int(p0.level)]
	r.fat_ref = base_goal(int(d.start)) * YEAR_LOAD[int(p0.level)] * lv0.days / 7.0 * P.KEPT / P.KCAL_PER_KG * (1.0 - exp(-336.0 / P.FAT_TAU))
	r.fat_part = -r.fat / r.fat_ref
	r.muscle_part = r.muscle / cap
	r.cap = cap
	r.pct0 = pct
	r.kg0 = p0.kg
	r.look_fat = 0
	r.look_muscle = 0
	for i in D.FAT.size():
		if r.fat_part >= D.FAT[i].from:
			r.look_fat = i
	for i in D.MUSCLE.size():
		if r.muscle_part >= D.MUSCLE[i].from:
			r.look_muscle = i
	r.look = r.look_fat * 3 + r.look_muscle
	r.w = w
	r.embers -= d.spent
	r.students = maxi(0, int(r.students) + (r.gym - 1) * 2) + (3 if "cartel" in d.owned else 0)
	# El combate del mes se disputa un día en que hayas entrenado.
	r.can_fight = trained(peek(t)) and not r.out and peek(t).get("sore", 0.0) < 7.0
	return r

## Se llama al entrar al gimnasio: fija lo ya logrado para que corregir el pasado no lo quite.
func settle() -> Dictionary:
	var s := sim()
	d.best = maxi(int(d.best), s.weeks)
	d.months_seen = mini(int(d.months_seen), s.months.size())
	if int(d.health_day) < 0:
		d.health_day = today()
	if s.embers < 0.0:
		d.spent += s.embers
		s.embers = 0.0
	return s

func read_page(p: int) -> void:
	d.pages = p + 1
	d.page_day = today()

## ¿Ese día sin registrar cuenta como falta, o era descanso?
func costs(day: int) -> bool:
	var e := entry(day)
	var had: bool = e.get("needed", false)
	e.needed = false
	var with: int = sim().misses
	e.needed = true
	var out: bool = sim().misses < with
	e.needed = had
	return out

## Página de historia pendiente de leer, o -1. Exige haber vencido al rival anterior.
func next_page(s: Dictionary) -> int:
	var p := int(d.pages)
	if int(d.page_day) == today():
		return -1 # una página al día, aunque haya varias pendientes
	return p if p < 48 and p < s.weeks and p / 4 <= int(d.won) else -1

## Un solo combate por mes de plan (4 semanas cumplidas). "won" = capítulos disputados.
func weeks_to_fight(s: Dictionary) -> int:
	return maxi(0, maxi(mini(int(d.won) + 1, 12) * 4, int(d.next_fight)) - s.weeks)

func rival_ready(s: Dictionary) -> bool:
	return weeks_to_fight(s) == 0

func current_rival() -> int:
	return mini(int(d.won), 11)

func losses() -> int:
	return d.results.count(false)

## Cierra el combate del mes. Perder no frena la historia, salvo ante El Otro.
func finish_fight(win: bool) -> void:
	# El siguiente, en el próximo mes del plan, aunque este llegara con retraso.
	d.next_fight = (int(sim().weeks) / 4 + 1) * 4
	if int(d.won) < 11 or (int(d.won) == 11 and win):
		d.won += 1
		d.results.append(win)
	elif int(d.won) == 11:
		d.tries = int(d.tries) + 1

func price(item: Dictionary) -> float:
	return roundf(item.days * base_goal(int(d.start)))

func buy(item: Dictionary) -> bool:
	if item.id in d.owned or sim().embers < price(item):
		return false
	d.spent += price(item)
	d.owned.append(item.id)
	if item.get("move", false) and d.equip.size() < 3:
		d.equip.append(item.id)
	return true

func fighter(s: Dictionary) -> Dictionary:
	return {"name": d.profile.name, "stats": s.stats, "moves": d.equip, "strat": "tecnica",
		"mult": s.rhythm * (1.0 + (0.04 if "saco" in d.owned else 0.0) + (0.04 if "vendas" in d.owned else 0.0)),
		"hp": 1.04 if "lona" in d.owned else 1.0, "aim": 0.02 if "cuerda" in d.owned else 0.0, "cheer": minf(0.2, s.students * 0.01)}

func average(s: Dictionary) -> float:
	var avg := 0.0
	for k in s.stats:
		avg += s.stats[k] / 4.0
	return avg

func rival(i: int, s: Dictionary) -> Dictionary:
	var r: Dictionary = S.CHAPTERS[i]
	var v: float = r.stat
	if v <= 0.0:
		# El Otro: tu propio nivel, según tus faltas y derrotas,
		# con tope del 110%. Cada intento contra él lo hace más previsible.
		v = average(s) * (minf(1.1, 0.9 + 0.04 * minf(s.recent, 12) + 0.015 * losses() + s.threat) - 0.04 * mini(int(d.tries), 4))
	else:
		# Un mes de fuego pone nervioso al rival; uno de ceniza lo crece.
		v *= 0.97 if s.last == 3 else (1.03 if s.last == 0 else 1.0)
	return {"name": r.rival, "stats": {"poder": v, "resistencia": v, "velocidad": v, "temple": v},
		"moves": r.moves, "strat": r.strat, "mult": 1.0, "hp": 1.0, "aim": 0.0, "cheer": 0.0}

## Últimos 7 días frente a la OMS: minutos equivalentes (vigoroso = doble) y días de fuerza.
func who_week() -> Dictionary:
	var mins := 0.0
	var strong := 0
	for day in range(today() - 6, today() + 1):
		var has := false
		for x in peek(day).get("sessions", []):
			var met: float = x.get("met", 3.0)
			if x.kind in ["C", "M"]:
				mins += x.min * (2.0 if met >= 6.0 else 1.0) * (0.5 if x.kind == "M" else 1.0)
			has = has or (x.kind in ["F", "M"] and x.min >= 10.0)
		strong += int(has)
	return {"min": mins, "strength": strong}
