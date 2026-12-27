extends SceneTree
const P := preload("res://scripts/physio.gd")
const D := preload("res://scripts/data.gd")
const Samples := preload("res://tests/samples.gd")
const Model := preload("res://scripts/model.gd")
const S := preload("res://scripts/story.gd")
const Fight := preload("res://scripts/fight.gd")
var bad := 0
var n := 0
const T0 := 20000.0 * 86400.0 + 18.0 * 3600.0

func ok(c: bool, what: String) -> void:
	n += 1
	if not c:
		bad += 1
		print("FALLA: ", what)

func near(a: float, b: float, e := 0.01) -> bool:
	return absf(a - b) <= e

func mk(level := 0) -> RefCounted:
	var m = Model.new()
	m.path = "user://test_caldera.json"
	for x in ["", ".bak"]:
		if FileAccess.file_exists(m.path + x):
			DirAccess.remove_absolute(m.path + x)
	m.fake_now = T0
	m.d = m.fresh()
	m.d.profile = {"name": "Nico", "kg": 70.0, "cm": 175.0, "age": 30.0, "sex": "h", "level": level, "flag": false, "cleared": false}
	m.set_plan(level, 70.0)
	return m

func go(m, day: float) -> void:
	m.fake_now = T0 + day * 86400.0

func rate(m, i: int, s: Dictionary) -> float:
	var w := 0
	for k in 150:
		var g = Fight.new()
		g.setup(m.fighter(s), m.rival(i, s), k)
		while g.winner < 0:
			g.step()
		w += int(g.winner == 0)
	return w / 150.0

## Uso: -- reglas | -- combate | -- equilibrio (sin argumento, ambas)
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or "combate" in args:
		combat()
	if args.is_empty() or "reglas" in args:
		rules()
	if args.is_empty() or "ronda3" in args:
		round3()
	if "mezclas" in args:
		mixes(int(args[1]))
	if args.is_empty() or "equilibrio" in args:
		balance()
	print("%d pruebas, %d fallas" % [n, bad])
	quit(1 if bad else 0)

func rules() -> void:
	ok(near(P.bmr(70, 175, 30, "h"), 1648.75), "Mifflin h")
	ok(near(P.bmr(70, 175, 30, "m"), 1482.75), "Mifflin m")
	ok(near(P.active_kcal(5.3, 70, 60, 1648.75), 371.0 - 68.698), "kcal activas")
	ok(P.active_kcal(0.5, 70, 60, 1648.75) == 0.0, "sin kcal negativas")
	ok(P.recovery_hours(6, 8) == 48.0 and P.recovery_hours(9, 8) == 72.0 and P.recovery_hours(6, 5) == 60.0, "horas")
	ok(P.residual(9, 30, 80, 8) == 0.0 and P.residual(9, 30, 10, 8) > 0.5, "residual")
	ok(P.readiness(0, 8, 0) == 100.0 and P.readiness(1, 4, 8) < 40.0, "preparacion")
	ok(P.detrain("poder", 20) == 1.0 and P.detrain("resistencia", 20) < 1.0, "desentreno")
	ok(near(pow(P.detrain("poder", 40), 28), 0.927, 0.003), "fuerza semana 8")

	# Semana de principiante: F C R F C R R
	var m = mk()
	ok(m.sim().miss == 0 and m.sim().today == "F", "empieza con fuerza")
	go(m, 1); ok(m.sim().miss == 0, "el dia de inicio no castiga")
	go(m, 2); var s = m.sim()
	ok(s.miss == 1 and s.fire == 35.0 and s.rhythm < 1.0, "falta 1")
	ok(s.stats.poder == 5.0, "una falta no quita estadisticas")
	go(m, 3); ok(m.sim().miss == 1, "el descanso del calendario no castiga")
	go(m, 5); ok(m.sim().miss == 3 and m.sim().students < 3, "3 faltas: se van alumnos")
	go(m, 9); ok(m.sim().out and m.sim().fire == 0.0, "4 faltas: apagada")
	m.add_session(Samples.ROUTINES[0], 20, 5)
	ok(not m.sim().out and m.sim().fire > 0.0 and m.sim().can_fight, "el regreso enciende y permite pelear")

	m = mk(); go(m, 2)
	m.add_session(Samples.ROUTINES[0], 20, 5, 0.0, 1)
	ok(m.sim().miss == 0, "registrar ayer corrige la falta")

	m = mk(); go(m, 12)
	ok(m.sim().out and m.sim().today != "R", "apagada: nunca pide descanso")
	m = mk(); m.set_limited(true); go(m, 20)
	ok(m.sim().misses == 0, "sin visto bueno medico no hay faltas")
	m.set_limited(false); go(m, 40)
	ok(m.sim().misses > 0 and m.sim().misses < 14, "las faltas cuentan solo desde el visto bueno")

	# Calorias solo en dias de entrenamiento
	m = mk(); m.add_session(Samples.ROUTINES[5], 60, 3, 400.0)
	ok(m.sim().embers == 0.0 and m.sim().today_kcal == 0.0, "movilidad no da calorias")
	m.add_session(D.ACTIVITIES[0], 5, 3, 50.0)
	ok(m.sim().embers == 0.0, "menos de 10 min no da calorias")
	m.add_session(Samples.ROUTINES[3], 20, 5, 100.0)
	ok(near(m.sim().today_kcal, 100.0 + m.kcal_top(D.ACTIVITIES[0], 5)), "al entrenar suma el ejercicio, no la movilidad")
	# Dias sin registrar
	m = mk(); go(m, 3)
	var t0: int = m.today()
	ok(m.pending_days() == [t0 - 3, t0 - 2, t0 - 1], "pregunta por los dias en blanco")
	m.entry(t0 - 3).asked = true; m.add_session(Samples.ROUTINES[1], 20, 6, 90.0, 2); m.entry(t0 - 1).ill = true
	ok(m.pending_days().is_empty() and m.sim().trained == 1 and m.sim().miss == 0, "respondidos: ya no pregunta y corrige la falta")
	ok(m.peek(t0 - 2).sessions[0].kcal == 90.0, "guarda las kcal en su dia")
	go(m, 30); ok(m.pending_days().size() == 7, "como maximo 7 dias atras")
	m = mk(); m.add_session(Samples.ROUTINES[1], 40, 9); go(m, 6); m.add_session(Samples.ROUTINES[1], 20, 6, 0.0, 5)
	ok(m.peek(m.today() - 5).sessions[0].q < 1.0, "la fatiga se mide en la fecha de la sesion")

	# Alternancia
	m = mk(); m.add_session(Samples.ROUTINES[1], 20, 6)
	go(m, 1); ok(m.sim().today == "C", "tras fuerza pide cardio")
	m.add_session(Samples.ROUTINES[3], 20, 5); var e_alt: float = m.sim().embers
	ok(m.sim().alt and m.sim().weeks == 0, "alternar da bono")
	go(m, 2); ok(m.sim().today == "R", "luego descanso")
	go(m, 3); ok(m.sim().today == "F", "fuerza otra vez"); m.add_session(Samples.ROUTINES[2], 20, 6)
	go(m, 4); m.add_session(Samples.ROUTINES[0], 20, 5)
	ok(m.sim().weeks == 1 and m.next_page(m.sim()) == 0, "2 fuerza + 2 cardio cumplen la semana y abren pagina")
	go(m, 7); ok(m.sim().miss == 0 and m.sim().hist == [true], "semana cerrada sin faltas")
	m = mk()
	for i in 6:
		go(m, i); m.add_session(Samples.ROUTINES[3], 20, 5)
	ok(m.sim().weeks == 0 and m.sim().today == "F", "solo cardio no cumple la semana")
	m = mk(); m.add_session(Samples.ROUTINES[3], 20, 5); go(m, 1)
	ok(m.sim().today == "C" or m.sim().today == "F", "sugiere algo tras cambiar el orden")
	m = mk(); m.add_session(Samples.ROUTINES[4], 20, 7); go(m, 1); m.add_session(Samples.ROUTINES[4], 20, 7)
	ok(m.sim().w.F == 1 and m.sim().w.C == 1, "lo mixto cuenta como lo que falta")

	m = mk()
	m.add_session(Samples.ROUTINES[0], 20, 5)
	var v0: float = m.sim().stats.velocidad
	ok(v0 == 5.0 and m.sim().pending > 0.0, "mejora pendiente hasta descansar")
	go(m, 1); m.check_in(8, 0); var good: float = m.sim().stats.velocidad
	m.check_in(5, 0); var poor: float = m.sim().stats.velocidad
	ok(good > poor and poor > 5.0, "dormir poco reduce la mejora")

	m = mk()
	m.add_session(D.ACTIVITIES[3], 180, 9)
	s = m.sim()
	ok(near(s.embers, s.goal * 1.5), "tope 150%")
	ok(m.readiness() < 60.0, "sesion enorme baja la preparacion")
	m.d.log = {}
	m.add_session(Samples.ROUTINES[0], 10, 5, 99999.0)
	ok(m.peek(m.today()).sessions[0].kcal <= 16.0 * 70 / 6.0 + 0.1, "kcal de reloj limitadas")

	m = mk()
	for i in range(0, 7):
		go(m, i); m.check_in(8, 0); m.mark_rest()
	go(m, 7); s = m.sim()
	ok(s.misses == 4, "3 descansos por semana, el resto son faltas: %d" % s.misses)

	m = mk(); go(m, 1); m.set_ill(true); go(m, 9)
	ok(m.sim().miss == 0 and m.sim().fire == 60.0, "enfermedad congela")
	m.set_ill(false); go(m, 10)
	ok(m.sim().miss == 0 and m.sim().back == 7 and m.sim().goal < m.base_goal() * 0.6, "tras el alta: regreso suave y sin faltas")
	go(m, 25); ok(m.sim().misses > 0 and m.sim().back == 0, "despues vuelve a contar")

	m = mk()
	for i in [0, 1, 3, 4]:
		go(m, i); m.add_session(Samples.ROUTINES[2 if i in [0, 3] else 3], 20, 6)
	var before = m.sim()
	go(m, 5); m.set_plan(2, 70.0); ok(near(m.sim().embers, before.embers) and m.sim().weeks == 1, "cambiar de nivel no reescribe el pasado")

	# Cambiar de nivel a mitad del plan no debe disparar la meta.
	m = mk()
	for day in 140:
		go(m, day)
		var k: String = D.LEVELS[0].week[day % 7]
		if k != "R":
			m.add_session(Samples.ROUTINES[1 if k == "F" else 3], 25, 6)
	go(m, 140)
	var g0: float = m.sim().goal
	m.set_plan(2, 70.0); var g2: float = m.sim().goal
	print("meta principiante semana 21: %d, al pasar a avanzado: %d (base %d)" % [g0, g2, m.base_goal()])
	ok(g2 <= maxf(g0, m.base_goal()) + 0.1, "subir de nivel no dispara la meta")
	ok(m.sim().weeks == 20, "subir de nivel conserva las semanas")
	m = mk(2)
	for day in 70:
		go(m, day)
		var k: String = D.LEVELS[2].week[day % 7]
		if k != "R":
			m.add_session(Samples.ROUTINES[1 if k == "F" else 3], 40, 6)
	go(m, 70); m.set_plan(0, 70.0)
	ok(m.sim().goal <= m.base_goal() + 0.1, "bajar de nivel baja la meta a su base")

	m = mk()
	ok(not m.buy(D.SHOP[0]), "sin brasas no compra")
	for i in 6:
		go(m, i); m.add_session(D.ACTIVITIES[2], 40, 6)
	ok(m.buy(D.SHOP[0]) and not m.buy(D.SHOP[0]) and m.sim().embers >= 0.0, "compra una vez")
	ok(m.save(), "guarda")
	var m2 = Model.new(); m2.path = m.path; m2.fake_now = m.fake_now; m2.load_game()
	ok(near(m2.sim().embers, m.sim().embers) and near(m2.sim().stats.resistencia, m.sim().stats.resistencia), "carga igual")

	# Combate mensual
	m = mk(); var fake := {"weeks": 4}
	ok(m.weeks_to_fight({"weeks": 3}) == 1 and m.rival_ready(fake), "combate a las 4 semanas")
	m.finish_fight(false)
	ok(m.d.won == 1 and m.losses() == 1 and not m.rival_ready(fake) and m.next_page({"weeks": 5}) == 0, "perder no frena la historia ni da revancha")
	m = mk()
	for day in 64:
		go(m, day)
		var k: String = D.LEVELS[0].week[day % 7]
		if k != "R":
			m.add_session(Samples.ROUTINES[1 if k == "F" else 3], 25, 6)
	var late: int = m.sim().weeks
	m.finish_fight(true)
	ok(late == 9 and m.weeks_to_fight(m.sim()) == 3, "pelear con retraso no permite dos seguidos")
	m = mk(); m.d.results = [false]
	m.d.won = 11; m.d.next_fight = 48; m.finish_fight(false)
	ok(m.d.won == 11 and m.d.next_fight == m.sim().weeks + 4, "ante El Otro se espera otro mes")
	m.finish_fight(true); ok(m.d.won == 12 and m.current_rival() == 11, "final y revancha mensual")

	# Evolucion mensual segun comportamiento
	var paths := {}
	for kind in ["bueno", "irregular", "malo", "remonta"]:
		m = mk()
		for day in 337:
			go(m, day)
			var month := day / 28
			var wk := day / 7
			var plays: bool = kind == "bueno" or (kind == "irregular" and wk % 2 == 0) or (kind == "malo" and day % 28 == 0) or (kind == "remonta" and month >= 3)
			m.check_in(7.5 if plays else 6.0, 0)
			var k: String = D.LEVELS[0].week[day % 7]
			if plays and k != "R":
				var src: Dictionary = Samples.ROUTINES[1 if k == "F" else 3]
				m.add_session(src, clampf(m.sim().goal / P.active_kcal(src.met, 70, 1, m.bmr()) + 1.0, 10, 90), 6)
		paths[kind] = m.sim()
		print(kind, ": notas ", paths[kind].months.map(func(x): return x.grade), " gimnasio %.2f El Otro %+.2f semanas %d" % [paths[kind].level, paths[kind].threat, paths[kind].weeks])
	ok(paths.bueno.months.size() == 12 and paths.bueno.gym == 4, "constante: legendario")
	ok(paths.malo.gym == 0 and paths.malo.threat > 0.15, "abandono: ruinas y El Otro crece")
	ok(paths.irregular.gym == 1 and paths.irregular.threat > 0.05 and paths.irregular.months.all(func(x): return x.grade == 1), "irregular: humo")
	ok(paths.remonta.gym >= 2, "se puede remontar tras 3 meses malos")
	m = mk()
	go(m, 27); ok(m.sim().months.is_empty(), "no evalua antes de 28 dias")
	go(m, 28); s = m.sim()
	ok(s.months.size() == 1 and s.last == 0 and s.goal < m.base_goal(), "tras un mes malo la meta baja, nunca sube")
	m = mk(); m.set_limited(true); go(m, 28)
	ok(m.sim().last == -1 and m.sim().level == 1.0, "pausa medica no se evalua")
	var gm: Dictionary = Model.new_month()
	gm.excused = 20; gm.goal = 100.0; gm.credit = 100.0
	Model.grade_month(gm); ok(gm.grade == 3, "en pausa, un buen mes si cuenta")
	m = mk(); m.set_ill(true); go(m, 60); ok(m.sim().months.is_empty(), "enfermo: el mes no avanza")

	# Ronda 1 de revision
	m = mk()
	for i in [0, 1, 3, 4]:
		go(m, i); m.add_session(Samples.ROUTINES[1 if i in [0, 3] else 3], 25, 6)
	var pre_ill = m.sim(); m.set_ill(true)
	ok(near(m.sim().embers, pre_ill.embers) and m.sim().weeks == 1, "enfermar no borra el entrenamiento de hoy")
	go(m, 6); m.set_ill(false)
	ok(near(m.sim().embers, pre_ill.embers) and m.sim().weeks == 1, "ni al recuperarse")
	m = mk(); go(m, 1); m.set_ill(true); go(m, 3); m.set_ill(false); m.add_session(Samples.ROUTINES[3], 30, 5, 200.0, 1)
	ok(m.sim().trained == 0, "entrenar en un dia marcado enfermo no se premia")
	m.undo_entry(m.today() - 1, "ill"); ok(m.sim().trained == 1, "si quitas la marca de enfermo, vuelve a contar")
	m = mk(); go(m, 60); var irr = m.sim(); m.set_limited(true); m.set_limited(false)
	ok(m.sim().misses == irr.misses and m.sim().months.size() == irr.months.size() and m.sim().months[0].grade == irr.months[0].grade, "el visto bueno no reescribe el pasado")
	m = mk()
	for i in [0, 1, 3, 4, 7, 8, 10, 11]:
		go(m, i); m.add_session(Samples.ROUTINES[1 if i % 7 in [0, 3] else 3], 25, 6)
	m.settle(); m.entry(m.today() - 6).ill = true
	ok(m.sim().weeks == 2, "declarar tarde una enfermedad no quita semanas")
	m = mk()
	for i in [0, 1, 3]:
		go(m, i); m.add_session(Samples.ROUTINES[1 if i in [0, 3] else 3], 25, 6)
	go(m, 7); ok(m.sim().weeks == 1 and m.sim().hist == [false] and m.sim().misses == 1, "semana casi cumplida avanza la historia y conserva la falta")
	m = mk(); go(m, 0); m.add_session(Samples.ROUTINES[3], 20, 5); go(m, 1); m.add_session(Samples.ROUTINES[3], 20, 5); go(m, 3); m.add_session(Samples.ROUTINES[1], 20, 6)
	go(m, 4); ok(m.sim().today == "R", "nunca fuerza dos dias seguidos")
	go(m, 5); ok(m.sim().misses == 0, "y ese descanso no es falta")
	m = mk(); m.check_in(3.0, 0); ok(m.readiness() < 40 and m.sim().today == "R", "dormir 3 h: hoy descanso")
	go(m, 1); m.check_in(8, 8); go(m, 2); ok(m.sim().misses == 0, "dolor intenso: descansar no es falta")
	m = mk(); ok(m.sim().goal < m.base_goal() and m.sim().goal > m.base_goal() * 0.6, "la meta de fuerza es algo menor")
	m = mk(); go(m, -5); ok(m.sim().has("today") and m.sim().goal > 0.0, "reloj atrasado no rompe")
	m = mk(); m.d.plans = []; m.save(); m2 = Model.new(); m2.path = m.path; m2.fake_now = m.fake_now; m2.load_game()
	ok(m2.sim().goal > 0.0, "partida antigua sin planes")
	m2.d.vol = 3; ok(m2.save() and not m.save() and m.conflict, "dos ventanas: no pisa la partida mas nueva")
	var bf := FileAccess.open(m.path, FileAccess.WRITE); bf.store_string("{roto"); bf.close()
	m.load_game(); ok(m.has_profile() and m.note != "", "archivo roto: recupera la copia y avisa")
	m = mk(); m.d.won = 11; s = m.sim().duplicate(true); s.recent = 12; s.threat = 0.2
	ok(m.rival(11, s).stats.poder <= m.average(s) * 1.1 + 0.01, "El Otro tiene tope")
	m.finish_fight(false); ok(m.rival(11, s).stats.poder < m.average(s) * 1.07, "y cada intento lo hace mas facil")
	for lvl in 3:
		for prob in [0.6, 0.75, 0.9]:
			m = mk(lvl); var rng := RandomNumberGenerator.new(); rng.seed = 7
			for day in 336:
				go(m, day); m.check_in(7.5, 1)
				var q = m.sim()
				if q.today != "R" and rng.randf() < prob:
					var src: Dictionary = Samples.ROUTINES[1 if q.today == "F" else 3]
					m.add_session(src, clampf(q.goal / P.active_kcal(src.met, 70, 1, m.bmr()), 10, 90), 6)
			s = m.sim()
			print("nivel %d cumple %d%%: notas %s gimnasio %.1f semanas %d faltas %d" % [lvl, prob * 100, s.months.map(func(x): return x.grade), s.level, s.weeks, s.misses])

	# Ronda 2 de revision
	m = mk(); m.set_limited(true); go(m, 5); m.add_session(D.ACTIVITIES[0], 30, 4); go(m, 28); s = m.sim()
	ok(s.last == -1 and s.embers == 0.0 and s.weeks == 0 and s.stats.resistencia <= 5.0, "sin visto bueno: se anota pero no se premia")
	m = mk(); m.add_session(D.ACTIVITIES[2], 30, 5); var had: float = m.sim().embers; m.set_limited(true)
	ok(near(m.sim().embers, had) and had > 0.0, "limitarte hoy no quita lo ya ganado")
	m = mk(); m.set_ill(true); go(m, 20); m.set_ill(false); go(m, 21); m.set_ill(true); go(m, 22); m.set_ill(false)
	ok(m.sim().back >= 13, "recaer no acorta el regreso: %d" % m.sim().back)
	m = mk(); m.set_limited(true); go(m, 30); m.set_limited(false)
	ok(m.sim().back == 28 and m.sim().goal < m.base_goal() * 0.51, "tras el visto bueno tambien hay regreso suave")
	m = mk()
	for i in 18:
		go(m, i)
		if i == 10: m.set_ill(true)
		if i == 13: m.set_ill(false)
		if i < 10 and D.LEVELS[0].week[i % 7] != "R": m.add_session(Samples.ROUTINES[1 if D.LEVELS[0].week[i % 7] == "F" else 3], 25, 6)
	var mi: int = m.sim().misses; var em: float = m.sim().embers
	m.add_session(D.ACTIVITIES[0], 30, 4, 0.0, 6)
	ok(m.sim().misses <= mi and near(m.sim().embers, em), "registrar en un dia enfermo ni suma ni crea faltas")
	m = mk()
	for i in [0, 1, 3]:
		go(m, i); m.add_session(Samples.ROUTINES[1 if i in [0, 3] else 3], 25, 6)
	go(m, 7); m.set_plan(1, 70.0); ok(m.sim().weeks == 1, "subir de nivel no reabre la semana cerrada")
	m = mk()
	for i in 9:
		go(m, i); m.add_session(D.ACTIVITIES[2 if i % 2 else 5], 30, 5)
		if i == 6: em = m.sim().embers
	ok(near(m.sim().embers, em) and m.sim().today == "R", "tras 7 dias seguidos, sin mas brasas hasta descansar")
	go(m, 10); ok(m.sim().miss == 0, "y descansar no es falta")
	m = mk(); go(m, 3); ok(m.costs(m.today() - 2) and not m.costs(m.today() - 1), "distingue descanso de falta")
	m = mk(); var top: float = m.kcal_top(D.ACTIVITIES[5], 60); m.add_session(D.ACTIVITIES[5], 60, 5, 1100.0)
	ok(near(m.peek(m.today()).sessions[0].kcal, top) and top < 400.0, "calorias increibles se limitan")
	m = mk(); m.d.spent = 50.0; m.settle(); ok(m.sim().embers >= 0.0, "nunca quedas debiendo brasas")
	for share in [1.0, 0.6, 0.4]:
		m = mk()
		for day in 337:
			go(m, day); m.check_in(7.5, 0)
			if D.LEVELS[0].week[day % 7] != "R":
				var src: Dictionary = Samples.ROUTINES[1 if D.LEVELS[0].week[day % 7] == "F" else 3]
				m.add_session(src, maxf(10.0, share * m.sim().goal / P.active_kcal(src.met, 70, 1, m.bmr())), 6)
		s = m.sim(); print("todos los dias, %d%% de la meta: notas %s gimnasio %.1f" % [share * 100, s.months.map(func(x): return x.grade), s.level])
	ok(s.level < 2.0, "ir todos los dias quemando poco no es legendario")

	# Composicion corporal: formulas
	ok(near(P.fat_pct(70, 175, 30, "h"), 1.2 * 22.857 + 6.9 - 16.2), "Deurenberg")
	var f := 0.0
	for i in 365:
		f = P.fat_step(f, 23.9 / 0.72)
	ok(near(f, -0.5, 0.01), "Hall: mitad de 1 kg en un ano (%.2f)" % f)
	ok(P.fat_step(-1.0, 0.0) > -1.0, "sin gasto la grasa vuelve")
	var mu := 0.0
	for i in 24:
		mu = P.muscle_step(mu, 1.53, 1.0)
	ok(mu > 0.9 and mu < 1.53, "musculo en 12 semanas: %.2f" % mu)
	ok(P.muscle_idle(1.0, 21) == 1.0 and P.muscle_idle(1.0, 30) < 1.0, "el musculo aguanta 3 semanas")
	# La bascula corrige la cifra, no el dibujo
	m = mk()
	for i in [0, 1, 3, 4]:
		go(m, i); m.add_session(Samples.ROUTINES[1 if i in [0, 3] else 3], 25, 6)
	go(m, 7); var pre = m.sim()
	m.set_plan(0, 60.0); var post = m.sim()
	ok(near(post.fat_part, pre.fat_part, 0.001) and post.look == pre.look, "bajar de peso no premia el dibujo")
	ok(post.fat_seen < -9.0, "pero corrige la cifra")
	ok(near(m.sim().muscle, pre.muscle, 0.001) and pre.muscle > 0.0, "musculo ganado")

	ok(S.CHAPTERS.size() == 12, "12 capitulos")
	for c in S.CHAPTERS:
		ok(c.pages.size() == 4, "4 paginas en " + c.title)
		for k in c.moves:
			ok(D.MOVES.has(k), "golpe valido " + k)
	for lv in D.LEVELS:
		ok(lv.week.count("F") == lv.F and lv.week.count("C") == lv.C and lv.F + lv.C == lv.days and lv.F >= 2, "semana coherente " + lv.name)
		ok(not (lv.week + lv.week).contains("FF"), "sin fuerza dos dias seguidos " + lv.name)
	_glyphs()

## Porcentaje de victorias de a contra b.
func duel(a: Dictionary, b: Dictionary, n := 800) -> float:
	var w := 0
	for k in n:
		var g = Fight.new()
		g.setup(a, b, k)
		while g.winner < 0:
			g.step()
		w += int(g.winner == 0)
	return 100.0 * w / n

func boxer(v: float, strat := "tecnica", moves := ["jab", "directo"], extra := {}) -> Dictionary:
	var st := {"poder": v, "resistencia": v, "velocidad": v, "temple": v}
	st.merge(extra, true)
	return {"name": "x", "stats": st, "moves": moves, "strat": strat, "mult": 1.0, "hp": 1.0, "aim": 0.0, "cheer": 0.0}

## Las estrategias empatan; las estadísticas y los golpes deciden.
func combat() -> void:
	for v in [5.0, 15.0, 25.0]:
		for a in Fight.STRAT:
			for b in Fight.STRAT:
				var w := duel(boxer(v, a), boxer(v, b))
				ok(absf(w - 50.0) < 6.0, "%s contra %s a nivel %d: %.0f%%" % [a, b, v, w])
		for foe in [0.9, 1.1]:
			var ws := []
			for a in Fight.STRAT:
				ws.append(duel(boxer(v, a), boxer(v * foe)))
			print("nivel %d contra rival x%.1f: presion/tecnica/defensa %s" % [v, foe, ws.map(func(x): return int(x))])
			ok(ws.max() - ws.min() < 7.0, "ninguna estrategia destaca")
		ok(duel(boxer(v * 1.25), boxer(v)) > 62.0, "mejores estadisticas ganan")
	var best := {}
	for prof in [{"poder": 25.0}, {"velocidad": 25.0}, {"resistencia": 25.0}, {"temple": 25.0}, {"velocidad": 20.0, "temple": 20.0}]:
		var st: Dictionary = boxer(12.0, "tecnica", [], prof).stats
		var ks: Array = D.MOVES.keys()
		ks.sort_custom(func(x, y): return Fight.power(x, st) > Fight.power(y, st))
		best[ks[0]] = true
		print("con ", prof, " los mejores golpes son ", ks.slice(0, 3))
		ok(duel(boxer(12.0, "tecnica", ks.slice(0, 3), prof), boxer(12.0, "tecnica", ks.slice(4), prof)) > 55.0, "equipar segun tus estadisticas ayuda")
	ok(best.size() >= 3, "el mejor golpe depende de las estadisticas")
	var low: Dictionary = boxer(5.0).stats
	ok(Fight.power("jab", low) >= Fight.power("giro", low) * 0.85, "los golpes simples sirven al empezar")
	var gain := []
	for kc in [30.0, 60.0]:
		var m = mk(); m.add_session(D.ACTIVITIES[5], 30, 5, kc); go(m, 1); m.check_in(8, 0)
		gain.append(m.sim().stats.poder - 5.0)
	ok(near(gain[1], gain[0] * 2.0, 0.02) and gain[0] > 0.0, "el doble de calorias mejora el doble")
	var m = mk(); m.add_session(D.ACTIVITIES[15], 60, 3); go(m, 1)
	ok(m.sim().stats.temple <= 5.0, "lo pasivo no mejora estadisticas")

## Sigue el plan los días dados con dos actividades (fuerza, cardio).
func play(m, from: int, to: int, a := 5, b := 1, share := 1.0) -> void:
	for day in range(from, to):
		go(m, day); m.check_in(7.5, 1)
		var k: String = D.LEVELS[int(m.plan_at(m.today()).level)].week[day % 7]
		if k != "R":
			var src: Dictionary = D.ACTIVITIES[a if k == "F" else b]
			m.add_session(src, clampf(share * m.sim().goal / P.active_kcal(src.met, 70, 1, m.bmr()) + 0.5, 10, 120), 6)

func round3() -> void:
	# Nunca descansar no da ventaja; los días de más cuidan el fuego y nada más
	var a = mk(); play(a, 0, 112)
	var b = mk()
	for day in 112:
		go(b, day); b.check_in(7.5, 1); b.add_session(D.ACTIVITIES[5 if day % 2 == 0 else 1], 40, 6)
	print("media en 16 semanas: plan %.1f, sin descansar nunca %.1f" % [a.average(a.sim()), b.average(b.sim())])
	ok(b.average(b.sim()) < a.average(a.sim()) * 1.05, "no descansar nunca no da ventaja")
	var m = mk(); play(m, 0, 5); go(m, 5); var e0: float = m.sim().embers; m.add_session(D.ACTIVITIES[2], 30, 5)
	ok(m.sim().extra and near(m.sim().embers, e0) and m.sim().fire > 0.0, "dia de mas: sin brasas")
	m = mk(); m.check_in(8, 10); m.add_session(D.ACTIVITIES[5], 90, 6)
	ok(not m.sim().can_fight and near(m.sim().embers, 0.0), "con dolor intenso ni combate ni premio")
	m.check_in(8, 2); ok(m.sim().embers > 0.0, "corregir la molestia devuelve el premio")
	round4()
	# Niveles
	var ends := []
	for lv in [0, 1, 2]:
		m = mk()
		for day in 230:
			go(m, day); m.check_in(7.5, 0)
			if day == 147 and lv > 0: m.set_plan(lv, 70.0)
			if D.LEVELS[0].week[day % 7] != "R": m.add_session(D.ACTIVITIES[5 if D.LEVELS[0].week[day % 7] == "F" else 1], 60, 5, 200.0)
		ends.append(m.average(m.sim()))
	print("mismas calorias, segun nivel: ", ends)
	ok(ends[1] >= ends[0] * 0.97 and ends[2] >= ends[0] * 0.97, "subir de nivel no perjudica")
	var goals := []
	for ill in [false, true]:
		m = mk(); play(m, 0, 147); go(m, 147)
		if ill: m.set_ill(true); go(m, 148)
		m.set_plan(1, 70.0)
		if ill: go(m, 149); m.set_ill(false)
		go(m, 156); m.set_limited(false); goals.append(m.sim().goal)
	print("meta al subir de nivel, sano y enfermo: ", goals)
	ok(goals[1] <= goals[0] * 1.12, "subir de nivel enfermo no dispara la meta")
	m = mk(); play(m, 0, 5); var wk: int = m.sim().weeks; m.set_plan(2, 70.0)
	ok(m.sim().weeks == wk and wk == 1 and m.level().days == 4, "el nivel rige desde manana si hoy entrenaste")
	go(m, 5); ok(m.level().days == 6, "y manana ya rige")
	m = mk(); play(m, 0, 113, 5, 1, 0.75); print("al 75% de la meta: ", m.sim().months.map(func(x): return x.grade))
	ok(m.sim().months.all(func(x): return x.grade < 3), "quemar el 75% no es fuego")
	# Ausencia larga por enfermedad
	m = mk(); play(m, 0, 28); go(m, 50)
	var f0: float = m.sim().misses
	ok(m.gap_days().size() >= 21 and f0 > 5, "detecta la ausencia larga")
	for x in m.gap_days(): m.entry(x).ill = true
	ok(m.sim().misses == 0 and m.sim().back > 0 and m.sim().fire > 0.0, "declararla tarde quita las faltas")
	# Reloj
	m = mk(); play(m, 0, 20); m.d.last_day = m.today(); var was = m.sim(); go(m, 19 - 400); m.shift_days(m.today() - int(m.d.last_day))
	ok(m.sim().trained == was.trained and near(m.sim().embers, was.embers) and int(m.d.last_day) == m.today(), "corregir el reloj conserva la partida")
	# Corregir el diario
	m = mk(); play(m, 0, 5); go(m, 5); var t: int = m.today(); e0 = m.sim().embers
	ok(m.undo_entry(t - 1, "session", 0) and m.sim().embers < e0 and not m.peek(t - 1).has("sessions"), "quita una sesion")
	m = mk(); play(m, 0, 12); m.d.spent = m.sim().embers; e0 = m.sim().embers
	ok(not m.undo_entry(m.today() - 1, "session", 0) and near(m.sim().embers, 0.0), "no deja borrar brasas gastadas")
	# Mural
	m = mk(); play(m, 0, 10); go(m, 10); var dd: Array = m.sim().days
	ok(dd.size() == 11 and dd.slice(0, 7) == ["F", "C", "R", "F", "C", "R", "R"], "un ladrillo por dia: %s" % [dd])
	m.set_ill(true); go(m, 14); ok(m.sim().days.size() == 15 and m.sim().days.count("P") == 5, "la salud tambien pone ladrillo")
	m = mk(); play(m, 0, 5); go(m, 12); m.add_session(D.ACTIVITIES[0], 20, 4); ok(m.sim().comebacks == 1, "cuenta los regresos")
	# La calle
	var C = preload("res://scripts/calle.gd")
	ok(C.PEOPLE.size() == 8, "8 vecinos")
	for x in C.PEOPLE:
		ok(x.scenes.size() == 8 and x.opts.size() == 2 and x.ends.size() == 2, "escenas de " + x.name)
	m = mk()
	for day in 9:
		play(m, day, day + 1)
		if m.heat_day() >= 0: m.entry(m.heat_day()).calor = "vecina"
	ok(m.heat().by.vecina == 6 and m.scenes_ready("vecina") == 2, "3 calores, una escena")
	ok(not m.can_visit(), "no hay visitas el dia que entrenas")
	go(m, 9); m.visit("vecina"); ok(m.scenes_read("vecina") == 1 and m.can_visit(), "se visita en descanso")
	m.visit("vecina"); ok(not m.can_visit() and m.scenes_ready("vecina") == 0, "dos visitas al dia")
	go(m, 20); ok(m.heat().by.vecina == 6, "faltar no enfria")
	m.add_session(D.ACTIVITIES[0], 20, 4); m.entry(m.today()).calor = "vecina"; ok(m.heat().by.vecina == 8, "volver calienta doble")
	m = mk()
	for day in 7:
		go(m, day); m.add_session(D.ACTIVITIES[0], 20, 4)
		if m.heat_day() >= 0: m.entry(m.today()).calor = "vecina"
	ok(m.heat().by.vecina == 4 and m.heat_day() == -1, "maximo 4 por semana")
	m = mk(); go(m, 55); var few: int = m.cold_ones().size(); go(m, 230); ok(few == 3 and m.cold_ones().size() == 8, "van llegando vecinos")
	# Despues del final
	ok(Model.event_of([{"grade": 3}, {"grade": 0}], 12) in Model.E.AFTER.low, "el mundo recuerda el final")
	m = mk(); m.path = "user://test_ronda3.json"; m.d.scene = {"i": 11, "win": true, "again": false}; m.d.ending = {"gym": 2, "road": "x"}; m.save()
	var m2 = Model.new(); m2.path = m.path; m2.fake_now = m.fake_now; m2.load_game()
	ok(int(m2.d.scene.i) == 11 and m2.d.ending.road == "x", "el final pendiente se guarda")
	for x in ["", ".bak"]:
		if FileAccess.file_exists(m.path + x): DirAccess.remove_absolute(m.path + x)

## Cumplir el plan tiene que alcanzar con cualquier mezcla de ejercicios.
func mixes(lv: int) -> void:
	for mix in [[5, 0], [5, 1], [12, 2], [6, 3], [5, 4], [5, 7], [12, 8], [5, 9], [5, 11], [13, 13]]:
		var m = mk(lv); var out := []; var one := []
		for c in 12:
			play(m, c * 28, c * 28 + 27, mix[0], mix[1])
			var s = m.sim()
			for it in D.SHOP: m.buy(it)
			var ks: Array = ["jab", "directo"] + m.d.owned.filter(func(x): return D.MOVES.has(x))
			ks.sort_custom(func(x, y): return Fight.power(x, s.stats) > Fight.power(y, s.stats))
			m.d.won = c
			m.d.equip = ks.slice(0, 3); out.append(int(100 * rate(m, c, s)))
			m.d.equip = ks.slice(0, 1); one.append(int(100 * rate(m, c, s)))
			go(m, c * 28 + 27)
		print("%-24s+ %-28s %s  un golpe %s" % [D.ACTIVITIES[mix[0]].name, D.ACTIVITIES[mix[1]].name, out, one])
		ok(out.min() >= 45, "se puede ganar siempre")
		var better := 0
		for c in 12: better += int(out[c] >= one[c] - 4)
		ok(better >= 10, "tres golpes rinden al menos como uno")

func balance() -> void:
	var args := OS.get_cmdline_user_args()
	for lv in 3:
		if args.size() < 2 or args[1] == str(lv):
			year(lv)

## Un año completo siguiendo el plan, comprando y peleando.
func year(lv: int) -> void:
	var m = mk(lv)
	print("nivel ", lv)
	var L: Dictionary = D.LEVELS[lv]
	var looks := []
	for day in 336:
		go(m, day); m.check_in(7.5, 1)
		var k: String = L.week[day % 7]
		if k != "R":
			var g: float = m.sim().goal
			var src: Dictionary = Samples.ROUTINES[(1 if day % 2 == 0 else 2) if k == "F" else (0 if day % 2 == 0 else 3)]
			m.add_session(src, clampf(g / P.active_kcal(src.met, 70, 1, m.bmr()), 10, 90), 6)
		if day % 7 == 6:
			var q = m.sim()
			if looks.is_empty() or looks[-1][1] != q.look_fat or looks[-1][2] != q.look_muscle:
				looks.append([day / 7 + 1, q.look_fat, q.look_muscle])
		if day % 28 != 26:
			continue
		var s = m.sim()
		for it in D.SHOP:
			m.buy(it)
		var known: Array = ["jab", "directo"] + m.d.owned.filter(func(x): return D.MOVES.has(x))
		known.sort_custom(func(x, y): return Fight.power(x, s.stats) > Fight.power(y, s.stats))
		m.d.equip = known.slice(0, 3)
		var i: int = m.d.won
		ok(m.rival_ready(s), "rival listo mes %d" % (i + 1))
		var w := rate(m, i, s)
		m.finish_fight(true)
		ok(not m.rival_ready(m.sim()) and m.weeks_to_fight(m.sim()) == 4, "un combate por mes")
		var mins := 0.0
		for q in range(m.today() - 6, m.today() + 1):
			for z in m.peek(q).get("sessions", []):
				mins += z.min
		print("mes %2d media %.1f (%.1f %.1f %.1f %.1f) vs %-16s %.1f victoria %3d%% | meta %d kcal, %d min/sem | mejoras %d brasas %d" % [i + 1, m.average(s), s.stats.poder, s.stats.resistencia, s.stats.velocidad, s.stats.temple, S.CHAPTERS[i].rival, m.rival(i, s).stats.poder, int(w * 100), int(s.goal), int(mins), m.d.owned.size(), int(m.sim().embers)])
		if i > 0:
			ok(w > 0.6 and w < 0.995, "mes %d equilibrado (%d%%)" % [i + 1, int(w * 100)])
		if i == 11:
			ok(s.weeks == 48 and s.misses == 0, "48 semanas, 0 faltas")
			var idle: Dictionary = s.duplicate(true)
			idle.recent = 8
			ok(rate(m, 11, idle) < w - 0.2, "El Otro crece con tus faltas")
	print("contextura [semana, grasa, musculo]: ", looks)
	var e = m.sim()
	print("ano: grasa %.2f kg (%.0f%%), musculo %.2f kg (%.0f%%)" % [e.fat, e.fat_part * 100, e.muscle, e.muscle_part * 100])
	ok(looks[0][1] == 0 and looks[-1][1] == 3 and looks[-1][2] == 2, "de gordito a delgado y muy fuerte")
	ok(e.fat_part > 0.85 and e.fat_part < 1.35, "avance de grasa calibrado")
	go(m, 336 + 14); ok(m.sim().look == e.look, "dos semanas de pausa no cambian el cuerpo")
	go(m, 336 + 180); ok(m.sim().look_muscle < 2 and m.sim().fat > e.fat, "medio ano parado retrocede")

func _glyphs() -> void:
	# Todo texto del juego debe existir en la fuente pixel.
	var font = load("res://assets/pixel.fnt")
	for file in ["data", "story", "events", "main", "fight", "calle"]:
		if FileAccess.file_exists("res://scripts/%s.gd" % file):
			for c in FileAccess.get_file_as_string("res://scripts/%s.gd" % file):
				if c.unicode_at(0) > 32 and not font.has_char(c.unicode_at(0)):
					ok(false, "falta el glifo '%s' (%s)" % [c, file])

func faults(s: Dictionary) -> int:
	return s.days.count("X")

## Cuarta revisión: salud, reloj, registros repetidos y niveles.
func round4() -> void:
	var m = mk(); play(m, 0, 15); go(m, 15); m.set_ill(true)
	var e0: float = m.sim().embers
	for i in range(15, 22):
		go(m, i); m.sync_ill(); m.add_session(D.ACTIVITIES[1], 30, 5)
	go(m, 22); m.set_ill(false); m.add_session(D.ACTIVITIES[1], 30, 5, 0.0, 2)
	ok(near(m.sim().embers, e0) and faults(m.sim()) == 0, "entrenar enfermo no paga ni penaliza")
	m = mk()
	for i in 28:
		go(m, i); m.check_in(7.5, 8); m.add_session(D.ACTIVITIES[1], 30, 5)
	ok(near(m.sim().embers, 0.0) and faults(m.sim()) == 0, "un mes con dolor intenso: ni premio ni faltas")
	m = mk(2)
	for i in 5:
		go(m, i); m.check_in(7.5, 0); m.add_session(D.ACTIVITIES[3], 180, 10)
	go(m, 5); m.check_in(7.5, 0)
	ok(m.sim().tired and m.sim().today == "R", "agotado: toca descansar (%d)" % m.readiness())
	m = mk(); play(m, 0, 60); go(m, 60); m.d.last_day = m.today() + 5
	for i in 3: m.entry(m.today() + 1 + i).sleep = 7.0
	var a = m.sim(); m.trim_future(); var b = m.sim()
	ok(faults(b) == 0 and near(a.fire, b.fire) and a.streak == b.streak and int(m.d.last_day) == m.today(), "reloj adelantado: el diario queda igual")
	m = mk(); play(m, 0, 60)
	for i in range(30, 50): m.d.log[str(20000 + i)] = {"ill": true}
	go(m, 60); m.d.last_day = m.today(); a = m.sim(); go(m, 15); m.upgrade(); go(m, 60)
	ok(faults(m.sim()) == faults(a) and near(m.sim().embers, a.embers), "abrir con el reloj atrasado no borra enfermedades")
	m = mk(); play(m, 0, 10); go(m, 10); m.add_session(D.ACTIVITIES[14], 15, 3); m.add_session(D.ACTIVITIES[14], 15, 3)
	var day: int = m.today(); go(m, 11); m.undo_entry(day, "session", 1)
	ok(m.peek(day).get("rest", false), "quitar una movilidad repetida conserva el descanso")
	m.undo_entry(day, "session", 0); ok(not m.peek(day).get("rest", false), "quitar la ultima, no")
	go(m, 12); m.mark_rest(true); m.add_session(D.ACTIVITIES[15], 15, 3); m.undo_entry(m.today(), "session", 0)
	ok(m.peek(m.today()).get("rest", false), "el descanso marcado a mano se conserva")
	m = mk(); play(m, 0, 100); go(m, 107); var same: float = m.sim().goal
	m = mk(); play(m, 0, 100); go(m, 100); m.check_in(7.5, 0)
	m.set_plan(2, 70.0); m.add_session(D.ACTIVITIES[1], 30, 5); go(m, 101); m.set_plan(0, 70.0)
	go(m, 107); print("dia 107: meta sin cambiar de nivel %.0f, tras probar otro un dia %.0f" % [same, m.sim().goal])
	ok(m.sim().goal > same * 0.9, "probar otro nivel un dia no borra la meta")
	var w0 := []
	for lv in [0, 2]:
		m = mk(lv); play(m, 0, 28)
		go(m, 28); m.set_plan(0, 70.0); var wins := []
		for c in range(1, 11):
			play(m, c * 28, c * 28 + 27, 5, 1)
			for it in D.SHOP: m.buy(it)
			var s = m.sim(); var ks: Array = ["jab", "directo"] + m.d.owned.filter(func(x): return D.MOVES.has(x))
			ks.sort_custom(func(x, y): return Fight.power(x, s.stats) > Fight.power(y, s.stats))
			m.d.equip = ks.slice(0, 3); wins.append(int(100 * rate(m, c, s)))
		w0.append(wins); print("empieza en nivel %d y sigue en principiante: %s" % [lv, wins])
	ok(w0[1].min() >= 40, "bajar de nivel no arruina los combates")
	for honest in [true, false]:
		var r := RandomNumberGenerator.new(); r.seed = 5; m = mk()
		for i in 168:
			go(m, i); m.check_in(7.5, 0)
			if m.sim().today != "R":
				if r.randf() < 0.5: m.add_session(D.ACTIVITIES[5 if m.sim().today == "F" else 1], 25, 5)
				else: m.entry(m.today())["asked" if honest else "ill"] = true
		print("entrena la mitad, %s: notas %s gimnasio %.1f" % ["honesto" if honest else "marca enfermo", m.sim().months.map(func(x): return x.grade), m.sim().level])
	ok(m.sim().level <= 1.5, "marcar enfermo en cada falta no mejora el gimnasio")
