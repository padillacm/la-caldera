extends SceneTree
## Recorre todas las pantallas con una partida ficticia y guarda capturas. Uso: -- carpeta flujo|arte|cap0|cap1|cap2
const Model := preload("res://scripts/model.gd")
const D := preload("res://scripts/data.gd")
const Samples := preload("res://tests/samples.gd")
var dir := ""
var g

## Avisa de textos fuera de pantalla y de controles que se pisan.
func check(n: String) -> void:
	var cs := []
	for c in g.ui.get_children():
		if (c is Button or c is Label) and c.text != "":
			var r := Rect2(c.position, c.size)
			if not Rect2(0, 0, 640, 361).encloses(r):
				print("FALLA fuera de pantalla ", n, ": ", c.text.left(40), " ", r)
			for o in cs:
				if r.grow(-1).intersects(o[1].grow(-1)):
					print("FALLA solape ", n, ": ", c.text.left(30), " / ", o[0].text.left(30))
			cs.append([c, r])

func shot(n: String, wait := 6) -> void:
	for i in wait:
		await process_frame
	check(n)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dir + "/" + n + ".png")

func press(t: String) -> void:
	for b in g.ui.get_children():
		if b is Button and b.text.contains(t) and not b.disabled:
			b.pressed.emit()
			return
	print("FALLA: no hay boton activo ", t)

func _initialize() -> void:
	dir = OS.get_cmdline_user_args()[0]
	var m = Model.new()
	m.path = "user://shots_%s.json" % OS.get_cmdline_user_args()[1]
	m.fake_now = 20000.0 * 86400.0 + 64800.0
	for x in ["", ".bak"]:
		if FileAccess.file_exists(m.path + x):
			DirAccess.remove_absolute(m.path + x)
	m.d = m.fresh()
	g = load("res://main.tscn").instantiate()
	g.m = m
	root.add_child(g)
	if OS.get_cmdline_user_args()[1] == "flujo":
		await flow(m)
	elif OS.get_cmdline_user_args()[1].begins_with("cap"):
		await chapters(m, int(OS.get_cmdline_user_args()[1].trim_prefix("cap")))
	elif OS.get_cmdline_user_args()[1] == "portada":
		await cover(m)
	elif OS.get_cmdline_user_args()[1] == "cuarta":
		await fourth(m)
	elif OS.get_cmdline_user_args()[1] == "nuevo":
		await fresh_screens(m)
	else:
		await art(m)
	print("CAPTURAS LISTAS ", OS.get_cmdline_user_args()[1])
	quit()

func flow(m) -> void:
	await shot("01_perfil")
	press("Continuar"); await shot("02_cribado")
	press("Encender"); await shot("03_intro")
	press("Saltar"); await shot("04_checkin")
	press("7 a 8"); press("Listo"); await shot("05_gimnasio")
	press("Enfermo o dolor"); await shot("09_alarma")
	press("Volver"); if int(m.d.ill_from) >= 0: print("FALLA: congela sin confirmar")
	press("Enfermo o dolor"); press("No: otra"); press("Ya me recuper"); await shot("09_volver"); press("No, ya estoy")
	press("Ya entren"); press("Calistenia"); await shot("06_registro"); press("Continuar")
	await shot("10_kcal"); press("Guardar"); await shot("10_kcal_vacio")
	for c in g.ui.get_children():
		if c is LineEdit: c.text = "95"
	press("Guardar"); await shot("11_resultado")
	press("Deshacer"); if m.trained(m.peek(m.today())): print("FALLA: deshacer no borra")
	press("Continuar"); await shot("11_atras"); press("Atrás"); press("Continuar")
	for c in g.ui.get_children():
		if c is LineEdit: c.text = "900"
	press("Guardar"); await shot("11_aviso_kcal"); press("No lo s")
	press("Volver"); await shot("11_calor"); press("Calentar"); press("La calle"); await shot("11_calle"); press("Volver"); press("Ya entren"); await shot("12_registro")
	press("Continuar"); press("No lo s"); press("Volver")
	m.fake_now += 86400.0 * 3
	g.hub(); press("Seguir sin anotar sueño"); await shot("12_pregunta"); g.later = true; m.d.planb = {"cue": "", "snag": "", "then": "", "day": m.today()}
	press("Sí, entren"); await shot("12_pregunta_log")
	press("Continuar"); press("No lo s"); await shot("12_corregido")
	press("Volver"); await create_timer(0.4).timeout; press("No, fue"); await shot("12_tras_responder")
	m.fake_now += 3 * 3600.0
	g.hub(); await shot("12_noche")
	m.fake_now -= 3 * 3600.0
	g.snooze = true; g.asked_day = m.today(); g.later = true; m.d.planb = {"cue": "", "snag": "", "then": "", "day": m.today()}
	for day in range(1, 27):
		m.fake_now += 86400.0
		m.check_in(7.5, 1)
		var k: String = m.sim().today
		if k != "R": m.add_session(Samples.ROUTINES[1 if k == "F" else 3], 22, 6)
	while not m.sim().can_fight:
		m.fake_now += 86400.0
		m.check_in(7.5, 1)
		if m.sim().today != "R": m.add_session(Samples.ROUTINES[1], 22, 6)
	g.hub(); await shot("13_informe"); press("Continuar"); await shot("13_pagina")
	while g.scene != "gym": press("Siguiente")
	await shot("13_gimnasio_mes")
	press("Plan del"); await shot("14_plan")
	press("Volver"); press("Cuaderno"); await shot("14_cuaderno")
	press("Volver"); press("Mejoras"); press(str(int(m.price(D.SHOP[0])))); press("¿Comprar?"); await shot("14_mejoras")
	press("Volver"); press("Estado"); await shot("15_estado")
	press("Volver"); press("Ciencia"); await shot("16_ciencia")
	press("Volver"); press("Ring"); await shot("17_ring")
	press("Pelear contra"); await shot("18_dialogo")
	press("Siguiente"); press("Siguiente"); await create_timer(3.6).timeout
	await shot("19_pelea")
	press("Defensa")
	Engine.time_scale = 12.0
	var guard := 0
	while g.track == "fight" and guard < 3000:
		guard += 1
		await process_frame
	Engine.time_scale = 1.0
	await shot("20_final_pelea")
	print("rivales vencidos: ", m.d.won, "  resultados: ", m.d.results, "  proximo en ", m.weeks_to_fight(m.sim()), " semanas; musica: ", g.track, " sonando ", g.band.playing)

func art(m) -> void:
	await process_frame
	m.d.profile = {"name": "Nico", "kg": 70.0, "cm": 170.0, "age": 30.0, "sex": "h", "level": 0, "flag": false, "cleared": false}
	m.set_plan(0, 70.0)
	m.check_in(7.5, 1)
	m.add_session(Samples.ROUTINES[1], 25, 6)
	g.snooze = true
	g.asked_day = m.today(); g.later = true; m.d.planb = {"cue": "", "snag": "", "then": "", "day": m.today()}
	# Todas las paginas y dialogos de la historia caben en su cuadro.
	for c in g.S.CHAPTERS:
		for t in c.pages + c.pre + c.post + ([c.lose] if c.has("lose") else []) + g.S.INTRO:
			g.story([t], 1, g.hub)
			await process_frame
			check("historia")
	m.d.pages = 48; m.d.won = 12; m.d.results = [true, false, true, true, true, false, true, true, true, true, true, true]
	for i in 12:
		g.show_diary(i); await process_frame; check("cuaderno %d" % i)
	m.d.pages = 48; m.d.won = 12; m.d.results = [true, false, true, true, true, false, true, true, true, true, true, true]
	g.show_diary(6); await shot("22_cuaderno_lleno")
	g.show_ring(); await shot("23_ring_final")
	g.show_plan(); await shot("24_plan_final")
	m.set_limited(true)
	g.show_state(); await shot("25_estado_medico")
	g.show_log(); await shot("26_registro_limitado")
	g.show_health_ask(); await shot("26_salud")
	g.show_screening({}, {}, true); await shot("26_cuestionario")
	m.d.hide_body = true; g.show_body(); await shot("26_cuerpo_oculto"); m.d.hide_body = false
	g.hub(); await shot("26_limitado")
	g.show_rest(); await shot("27_descanso")
	g.clear("ring", [])
	for i in 12:
		g.actors.append({"sprite": 0, "x": 60 + i % 6 * 104, "y": 165 + i / 6 * 170, "pose": "idle", "row": i})
	await shot("30_contexturas")
	for i in 12:
		g.actors[i].pose = "push" if i % 2 else "kick"; g.actors[i].hold = true
	await shot("31_contexturas_mov")
	g.show_body(); await shot("32_mi_cuerpo")
	for lv in 5:
		g.gym = lv
		g.fire = [0.0, 30.0, 60.0, 80.0, 100.0][lv]
		g.clear("gym", [{"sprite": 0, "x": 330, "y": 262, "pose": "idle"}]); await shot("40_gimnasio_%d" % lv)
	for lv in [0, 4]:
		g.gym = lv
		g.story([g.E.ENDINGS[lv]], 1, g.hub); await shot("41_barrio_%d" % lv)
	for t in g.E.GOOD + g.E.MIXED + g.E.BAD:
		g.story([g.E.COMEBACK + "\n\n" + t], 1, g.hub); await process_frame; check("suceso")
	var keep = m.d.start
	m.d.health = []
	m.d.start = m.today() - 60
	m.d.plans[0].day = m.d.start
	g.show_report(); await shot("42_informe_malo")
	for i in 60:
		if D.LEVELS[0].week[i % 7] != "R" and i > 27:
			m.add_session(Samples.ROUTINES[1 if D.LEVELS[0].week[i % 7] == "F" else 3], 25, 6, 0.0, 60 - i)
	g.show_report(); await shot("43_informe_remonta")
	m.d.months_seen = 0; g.hub(); check("hub informe")
	m.d.start = keep
	g.show_report(); await shot("44_informe_vacio")
	g.save(); m.d.rev = -5; g.save(); await shot("45_aviso_guardado")
	print("aviso visible: ", g.banner.visible, " ", g.banner.text)
	var names := []
	for t in g.MUSIC:
		g.music(t); await create_timer(1.0).timeout
		names.append("%s %.0fs loop=%d vol=%.2f" % [t, g.band.stream.get_length(), g.band.stream.loop_mode, g.band.volume_linear])
	print("temas: ", names)
	m.d.pages = 4; m.d.won = 1; m.set_limited(true)
	g.show_state(); press("Mi médico"); await shot("46_visto_bueno"); press("Sí, me lo"); if m.limited(): print("FALLA: sigue limitado")
	m.fake_now += 86400.0 * 9
	m.check_in(7, 0)
	g.hub(); await shot("21_apagada")

## Cuatro capítulos por tanda: escenario en la historia, combate completo y diálogos posteriores.
func chapters(m, part: int) -> void:
	await process_frame
	m.d.profile = {"name": "Nico", "kg": 70.0, "cm": 170.0, "age": 30.0, "sex": "h", "level": 0, "flag": false, "cleared": false}
	m.set_plan(0, 70.0)
	m.check_in(7.5, 1)
	m.add_session(Samples.ROUTINES[1], 25, 6)
	g.snooze = true
	g.asked_day = m.today(); g.later = true; m.d.planb = {"cue": "", "snag": "", "then": "", "day": m.today()}
	m.d.pages = 48
	for c in range(part * 4, part * 4 + 4):
		m.d.won = c
		m.d.best = 48
		m.d.next_fight = 0
		g.story([g.S.CHAPTERS[c].pages[3]], g.S.CHAPTERS[c].sprite, g.hub, 0, g.place(c)); await shot("50_cap%02d" % (c + 1))
		g.show_ring(); check("ring %d" % (c + 1))
		g.start_fight(c)
		if g.track != "fight":
			print("FALLA: no empieza el combate ", c + 1)
			continue
		await create_timer(2.2).timeout
		await shot("51_pelea%02d" % (c + 1))
		Engine.time_scale = 30.0
		var guard := 0
		while g.track == "fight" and guard < 4000:
			guard += 1
			await process_frame
		Engine.time_scale = 1.0
		if m.d.won != c + 1 and c < 11:
			print("FALLA: el combate ", c + 1, " no avanza")
		var steps := 0
		while g.scene != "gym" and steps < 12:
			steps += 1
			await process_frame
			check("tras combate %d" % (c + 1))
			press("Siguiente")
		print("rivales: combate ", c + 1, " completo, ganado ", m.d.results[-1] if not m.d.results.is_empty() else "-", ", ", steps, " textos")
		# También el camino de victoria, con el final en el capítulo 12
		m.d.won = c
		m.d.results = m.d.results.slice(0, c)
		g.end_fight(c, true)
		steps = 0
		var seen := {}
		while g.scene != "gym" and steps < 12:
			steps += 1
			seen[g.scene] = true
			await process_frame
			check("victoria %d" % (c + 1))
			if c == 11 and steps == 2:
				await shot("52_final")
			press("Siguiente")
		print("rivales: victoria ", c + 1, ", escenas ", seen.keys(), ", ", steps, " textos")

## Tercera ronda: mural, La calle, plan B, ausencias y reloj.
func fresh_screens(m) -> void:
	await process_frame
	var C = preload("res://scripts/calle.gd")
	m.d.profile = {"name": "Nico", "kg": 70.0, "cm": 170.0, "age": 30.0, "sex": "h", "level": 0, "flag": false, "cleared": false}
	m.set_plan(0, 70.0)
	g.pictures = dir
	var t0: float = m.fake_now
	m.check_in(7.5, 1); g.hub(); await shot("60_primer_dia")
	for day in 240:
		m.fake_now = t0 + day * 86400.0
		if day >= 100 and day < 106:
			m.entry(m.today()).ill = true
			continue
		m.check_in(7.5 if day % 5 else 4.5, 1)
		var k: String = D.LEVELS[0].week[day % 7]
		if k != "R" and day % 23 != 4 and (day < 60 or day > 66): m.add_session(D.ACTIVITIES[5 if k == "F" else 1], 25, 6)
		var w: int = m.heat_day()
		if w >= 0: m.entry(w).calor = m.cold_ones()[day / 3 % m.cold_ones().size()].id
	g.day_seen = m.today(); g.show_mural(); await shot("61_mural"); press("Día anterior"); press("Corregir"); await shot("62_corregir")
	var had: int = m.sim().trained
	press("Quitar"); await shot("62_corregido"); press("Volver"); await shot("61_mural2")
	press("Guardar imagen"); await shot("63_imagen")
	g.clear("gym", []); g.title("x")
	for x in C.PEOPLE:
		for t in x.scenes + x.ends:
			g.story([t], -1, g.hub); await process_frame; check("calle " + x.id)
		m.d.calle.read[x.id] = 0
	g.answer(C.PEOPLE[4]); await shot("64_respuesta")
	m.fake_now = t0 + 240 * 86400.0; g.day_seen = m.today(); m.check_in(7.5, 0); m.mark_rest()
	g.snooze = true; m.d.months_seen = 99; m.d.pages = 48; m.d.look = 99
	g.show_street(); await shot("65_calle"); press("Visitar"); await shot("66_visita"); press("Siguiente")
	press("Releer"); press("Siguiente"); press("Visitar"); press("Siguiente"); await shot("65_calle2")
	for x in C.PEOPLE: m.d.calle.read[x.id] = 8
	g.gym = 3; g.clear("gym", []); await shot("67_regalos")
	g.show_warm(m.today()); await shot("68_calor")
	m.d.planb = {}; g.show_plan_b(true); await shot("69_plan_b")
	for c in g.ui.get_children():
		if c is LineEdit: c.text = "llego sin ganas y afuera llueve"; c.text_changed.emit(c.text)
	press("Guardar"); if m.d.planb.then == "": print("FALLA: plan B no se guarda")
	g.show_plan_b(true); await shot("69_plan_b2")
	m.fake_now += 6 * 86400.0; m.check_in(7.5, 0); g.snooze = true; g.later = true; m.d.planb.day = m.today(); m.d.last_day = m.today(); m.d.health_day = m.today(); m.d.look = m.sim().look; m.d.months_seen = m.sim().months.size()
	g.hub(); await shot("70_tras_falta")
	m.fake_now += 20 * 86400.0; m.check_in(7.5, 0); g.snooze = false; g.hub(); await shot("71_ausencia")
	press("Sí, estuve mal"); press("No, ya estoy"); if m.sim().miss > 0: print("FALLA: enfermedad larga con faltas")
	m.fake_now += 100 * 86400.0; g.hub(); await shot("72_reloj"); press("Siempre estuvo mal")
	if int(m.d.last_day) != m.today() or m.sim().trained < 90: print("FALLA: reloj")
	m.fake_now -= 300 * 86400.0; g.hub(); await shot("73_reloj_atras"); press("Siempre estuvo mal")
	m.d.ending = {"gym": 3, "road": g.E.road(m.sim().months)}; m.d.won = 12; m.d.scene = {"i": 11, "win": true, "again": false}
	g.hub(); await shot("74_final_pendiente"); press("Siguiente"); press("Saltar")
	if not m.d.scene.is_empty(): print("FALLA: el final no se cierra")
	g.show_diary(); press("Releer el final"); await shot("75_releer"); press("Saltar")
	g.show_state(); await shot("76_estado")
	print("CAPTURAS nuevas; entrenados antes ", had)

## Pantallas corregidas en la cuarta revisión.
func fourth(m) -> void:
	await process_frame
	var t0: float = m.fake_now
	m.d.profile = {"name": "Nico", "kg": 95.0, "cm": 172.0, "age": 40.0, "sex": "h", "level": 0, "flag": false, "cleared": false}
	m.set_plan(0, 95.0); m.d.health_day = m.today(); m.d.planb = {"cue": "", "snag": "", "then": "", "day": m.today()}
	g.hub(); await shot("80_checkin"); press("7 a 8"); press("Listo")
	press("Descansar"); press("Descansar hoy"); await shot("81_descanso")
	m.entry(m.today()).erase("rest"); m.entry(m.today()).erase("hand")
	for i in 40:
		m.fake_now = t0 + i * 86400.0; m.check_in(7.5, 0)
		if i % 7 in [0, 1, 3, 4]: m.add_session(D.ACTIVITIES[5 if i % 7 in [0, 3] else 1], 30, 5)
	m.d.pages = 9; m.d.page_day = m.today(); m.d.months_seen = 1; m.d.won = 1; m.d.results = [true]; m.d.look = m.sim().look; m.d.last_day = m.today(); g.later = true; g.snooze = true; g.day_seen = m.today()
	g.hub(); press("Mejoras"); press(str(int(m.price(D.SHOP[0])))); await shot("82_comprar"); press("Volver")
	press("Estado"); await shot("83_estado"); press("Corregir mis datos"); await shot("84_datos"); press("Guardar")
	g.show_level(2, 95.0, g.hub); await shot("85_nivel"); press("Volver")
	g.change_plan(0, 88.0); await shot("86_baja_rapida"); press("Siguiente"); g.show_body(); await shot("87_cuerpo"); press("Volver")
	g.show_fix(m.today() - 1); await shot("88_corregir"); press("Sueño y molestias"); await shot("89_corregir_sueno"); press("Listo")
	m.d.log[str(m.today() - 1)] = {}; m.check_in(7.5, 8.0, 1)
	g.show_log(g.new_log(1)); await shot("90_registro_dolor"); press("Continuar"); press("No lo sé"); await shot("91_resultado_dolor"); press("Volver al gimnasio")
	m.fake_now += 5 * 86400.0; m.d.last_day = m.today(); m.entry(m.today()).sleep = 7.0; m.add_session(D.ACTIVITIES[1], 30, 5); m.fake_now -= 5 * 86400.0; g.day_seen = m.today()
	g.hub(); await shot("92_reloj_adelantado"); press("Solo se adelantó"); await shot("93_tras_reloj")
	m.fake_now += 15 * 86400.0; g.day_seen = m.today(); m.check_in(7.5, 0); g.snooze = false; g.hub(); await shot("94_ausencia"); press("Sí, estuve mal"); await shot("95_sintomas"); press("No, ya estoy bien"); await shot("96_regreso")
	print("rivales: faltas tras ausencia ", m.sim().days.count("X"))
	g.snooze = true; g.later = true; m.d.months_seen = 99; m.d.look = m.sim().look
	g.banner.text = "Hay otra ventana del juego más nueva. Esto NO se guardó: cierra esta y usa la otra."; g.hub(); await shot("97_aviso"); g.banner.text = ""
	m.d.calle.read = {"osvaldo": 4, "vecina": 4}; g.hub(); await shot("98_lampara")

## Pantallazos para la portada del repositorio: partida ficticia y nada de la historia.
func cover(m) -> void:
	await process_frame
	var t0: float = m.fake_now
	m.d.profile = {"name": "Nico", "kg": 82.0, "cm": 172.0, "age": 32.0, "sex": "h", "level": 0, "flag": false, "cleared": false}
	m.set_plan(0, 82.0)
	for i in 180:
		m.fake_now = t0 + i * 86400.0; m.check_in(7.5 if i % 6 else 6.5, 1)
		var k: String = D.LEVELS[0].week[i % 7]
		if k != "R" and i % 29 != 8 and i < 179:
			m.add_session(D.ACTIVITIES[5 if k == "F" else 11], 30, 6)
			for it in D.SHOP: if i % 28 == 27: m.buy(it)
	var s: Dictionary = m.sim()
	m.d.pages = 48; m.d.page_day = m.today(); m.d.months_seen = 99; m.d.look = s.look; m.d.last_day = m.today(); m.d.health_day = m.today()
	m.d.won = 0; m.d.next_fight = 28; m.d.planb = {"cue": "", "snag": "", "then": "", "day": m.today()}
	g.later = true; g.snooze = true; g.day_seen = m.today()
	m.d.log.erase(str(m.today())); m.check_in(7.5, 1)
	g.hub(); await shot("gimnasio")
	g.show_check_in({"sleep": 7.5, "sore": 1.0}); await shot("chequeo")
	g.show_log(); await shot("registro"); press("Sombra"); press("Continuar"); await shot("calorias")
	press("No lo sé"); await shot("resultado")
	g.show_mural(); await shot("mural")
	g.show_body(); await shot("cuerpo")
	var a := {"sprite": 0, "x": 250, "y": 300, "pose": "jab", "k": 3.0, "dx": 0.0}
	m.d.next_fight = 4; g.start_fight(0); g.scene = "ring"
	for i in 90: await process_frame
	for c in g.ui.get_children():
		if c is Label and c.text.contains(g.S.CHAPTERS[0].rival): c.text = c.text.replace(g.S.CHAPTERS[0].rival, "Rival")
	await shot("combate", 1)
	g.clear("ring", [])
	for i in 12:
		g.actors.append({"sprite": 0, "x": 60 + i % 6 * 104, "y": 165 + i / 6 * 170, "pose": ["idle", "jab", "kick", "guard"][i % 4], "row": i, "hold": true})
	await shot("contexturas")
	# Al doble y sin suavizar, para que el pixel art se vea nítido en la web.
	for f in DirAccess.get_files_at(dir):
		var im := Image.load_from_file(dir + "/" + f)
		im.resize(1280, 720, Image.INTERPOLATE_NEAREST); im.save_png(dir + "/" + f)
