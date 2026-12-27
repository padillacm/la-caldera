extends Control

const D := preload("res://scripts/data.gd")
const P := preload("res://scripts/physio.gd")
const S := preload("res://scripts/story.gd")
const E := preload("res://scripts/events.gd")
const Model := preload("res://scripts/model.gd")
const Fight := preload("res://scripts/fight.gd")
const C := preload("res://scripts/calle.gd")
const FONT := preload("res://assets/pixel.fnt")
const FIGHTERS := preload("res://assets/fighters.png")
const BG := {"gym": preload("res://assets/gym.png"), "ring": preload("res://assets/ring.png"), "street": preload("res://assets/street.png"),
	"cap1": preload("res://assets/cap01.png"), "cap2": preload("res://assets/cap02.png"), "cap3": preload("res://assets/cap03.png"),
	"cap4": preload("res://assets/cap04.png"), "cap5": preload("res://assets/cap05.png"), "cap6": preload("res://assets/cap06.png"),
	"cap7": preload("res://assets/cap07.png"), "cap8": preload("res://assets/cap08.png"), "cap9": preload("res://assets/cap09.png"),
	"cap10": preload("res://assets/cap10.png"), "cap11": preload("res://assets/cap11.png"), "cap12": preload("res://assets/cap12.png")}
const SND := {"bell": preload("res://assets/bell.wav"), "beep": preload("res://assets/beep.wav"), "hit": preload("res://assets/hit.wav"), "miss": preload("res://assets/miss.wav"), "ok": preload("res://assets/ok.wav")}
const MUSIC := {"gym": preload("res://assets/music_gym.wav"), "story": preload("res://assets/music_story.wav"), "fuerza": preload("res://assets/music_fuerza.wav"), "cardio": preload("res://assets/music_cardio.wav"), "fight": preload("res://assets/music_fight.wav"), "cold": preload("res://assets/music_cold.wav")}
const ANIM := {"idle": [0, 1], "jab": [7, 2], "cross": [0, 3], "kick": [0, 4], "hurt": [5], "ko": [6], "guard": [7], "squat": [0, 8], "push": [9, 10], "plank": [15], "bridge": [6, 16], "lunge": [0, 17], "jack": [0, 11], "run": [12, 13], "stretch": [0, 14]}
const INK := Color("15121c")
const PAPER := Color("f3ead7")
const EMBER := Color("f08a2c")
const COLD := Color("7fc4e8")
const DIM := Color("a89fb0")
const RPE_TEXT := ["", "Muy, muy suave", "Suave", "Moderado", "Algo duro", "Duro", "Duro, cuesta hablar", "Muy duro", "Muy duro, casi al límite", "Casi máximo", "Máximo"]

var m
var stage: Control
var ui: Control
var player: AudioStreamPlayer
var band: AudioStreamPlayer
var track := ""
var fade: Tween
var scene := "gym"
var actors := []
var clock := 0.0
var fire := 60.0
var tick: Callable = Callable()
var gym := 1 # estado del gimnasio y del barrio, 0-4
var body := 0 # contextura actual del protagonista
var snooze := false # "pregúntame luego", hasta reabrir el juego
var asked_day := -1 # la pregunta de la noche sale una vez por día
var later := false # "decidir luego" qué ventana calentar
var pictures := "" # carpeta donde se guarda la imagen del mural
var banner: Label
var back: Callable = Callable() # lo que hace Escape en esta pantalla
var busy := false # combate o historia: no refrescar al cambiar el día
var day_seen := 0
var opened := 0
var song := "gym" # música del gimnasio según lo que entrenaste hoy
const POSES := {"Saco de boxeo": "jab", "Kickboxing": "kick", "Artes marciales, ritmo medio": "kick", "Sparring de boxeo": "cross", "Sombra y técnica": "jab", "Calistenia moderada": "push", "C": "run", "F": "squat", "M": "jack", "R": "stretch"}

func _ready() -> void:
	if m == null:
		m = Model.new()
		m.load_game()
	var th := Theme.new()
	th.default_font = FONT
	th.default_font_size = 12
	for st in [["normal", "3a2d45", "7a5a4a"], ["hover", "5a3d45", "f08a2c"], ["pressed", "c8472c", "ffc65a"], ["disabled", "221d2a", "3a3344"], ["focus", "00000000", "ffc65a"]]:
		th.set_stylebox(st[0], "Button", box(Color(st[1]), Color(st[2])))
	th.set_color("font_color", "Button", PAPER)
	th.set_color("font_hover_color", "Button", Color.WHITE)
	th.set_color("font_disabled_color", "Button", Color("8f869b"))
	th.set_color("font_color", "Label", PAPER)
	th.set_stylebox("normal", "LineEdit", box(Color("221d2a"), Color("7a5a4a")))
	th.set_stylebox("focus", "LineEdit", box(Color("00000000"), Color("ffc65a")))
	theme = th
	stage = Control.new()
	stage.set_anchors_preset(PRESET_FULL_RECT)
	stage.mouse_filter = MOUSE_FILTER_IGNORE
	stage.draw.connect(_draw_stage)
	add_child(stage)
	ui = Control.new()
	ui.set_anchors_preset(PRESET_FULL_RECT)
	ui.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(ui)
	player = AudioStreamPlayer.new()
	player.max_polyphony = 4
	add_child(player)
	band = AudioStreamPlayer.new()
	add_child(band)
	banner = Label.new()
	banner.add_theme_color_override("font_color", Color("ffdf7a"))
	banner.add_theme_stylebox_override("normal", box(Color("7a1f1f"), Color("ffc65a")))
	banner.position = Vector2(0, 0)
	banner.custom_minimum_size = Vector2(640, 20)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(banner)
	banner.text = m.note
	banner.visible = m.note != ""
	if m.d.full:
		set_full(true)
	set_volume(int(m.d.vol))
	if m.has_profile():
		var s0: Dictionary = m.sim()
		body = s0.look
		gym = s0.gym
		fire = s0.fire
		hub()
	else:
		show_profile()

func _process(delta: float) -> void:
	clock += delta
	# A las 4:00 cambia el día: ninguna pregunta abierta se anota en la fecha equivocada.
	if not busy and m.has_profile() and day_seen != 0 and m.today() != day_seen:
		later = false
		hub()
	if tick.is_valid():
		tick.call(delta)
	stage.queue_redraw()

# ---------------------------------------------------------------- escenario
func _draw_stage() -> void:
	stage.draw_texture_rect(BG[scene], Rect2(0, 0, 640, 360), false)
	if scene == "gym":
		_draw_gym()
		_draw_fire()
	elif scene == "street":
		_draw_street()
	elif scene.begins_with("cap"):
		_draw_cap(int(scene.trim_prefix("cap")))
	for a in actors:
		var frames: Array = ANIM[a.pose]
		var f: int = frames[-1] if a.get("hold", false) else frames[int(clock * a.get("fps", 1.6)) % frames.size()]
		var k: float = a.get("k", 2.0)
		var w := 64.0 * k
		var x: float = a.x + a.get("dx", 0.0)
		stage.draw_rect(Rect2(x - 15 * k, a.y - k, 30 * k, 2 * k), Color(0, 0, 0, 0.3))
		stage.draw_set_transform(Vector2(x, a.y - 60 * k), 0.0, Vector2(-1 if a.get("flip", false) else 1, 1))
		stage.draw_texture_rect_region(FIGHTERS, Rect2(-w / 2, 0, w, w), Rect2(f * 64, (13 + int(a.get("row", body)) if a.sprite == 0 else a.sprite) * 64, 64, 64))
		stage.draw_set_transform(Vector2.ZERO)
	if scene == "gym":
		var heat := fire / 100.0
		stage.draw_rect(Rect2(0, 0, 640, 360), Color(0.05, 0.16, 0.42, 0.5 * (1.0 - heat)))
		stage.draw_rect(Rect2(0, 0, 640, 360), Color(1.0, 0.5, 0.1, 0.09 * heat * (0.8 + 0.2 * sin(clock * 5.0))))
	if scene == "street":
		for i in 50:
			var p := Vector2(fmod(i * 97.0 + sin(clock + i) * 8.0, 640.0), fmod(i * 53.0 + clock * (14.0 + i % 5 * 5), 360.0))
			stage.draw_rect(Rect2(p.floor(), Vector2(2, 2)), Color("cfe4f5"))

func px(x: float, y: float, w: float, h: float, c: Color) -> void:
	stage.draw_rect(Rect2(x * 2, y * 2, w * 2, h * 2), c)

## El gimnasio cambia con tus meses: de las ruinas a la leyenda.
func _draw_gym() -> void:
	var dark := Color("2c1a1c")
	if gym <= 1:
		for q in [[92, 40], [250, 70], [180, 74]] if gym == 0 else [[250, 70]]:
			for i in 9:
				px(q[0] + [0, 1, 3, 2, 4, 5, 4, 6, 7][i], q[1] + i * 3, 1, 4, dark)
	if gym == 0:
		for wx in [130, 196]:
			for i in 3:
				px(wx - 3, 26 + i * 12, 52, 6, Color("6e4a30"))
				px(wx - 3, 26 + i * 12, 52, 1, Color("94683f"))
				px(wx, 28 + i * 12, 1, 1, dark)
				px(wx + 45, 28 + i * 12, 1, 1, dark)
		px(96, 126, 44, 3, Color(0.3, 0.5, 0.6, 0.45))
		px(104, 129, 28, 1, Color(0.6, 0.8, 0.9, 0.4))
		for i in 6:
			px(300 + i * 3, 2 + i * i * 0.7, 20 - i * 3, 1, Color(0.8, 0.8, 0.85, 0.25))
	if gym >= 2:
		px(84, 44, 16, 22, Color("e8e0cf")) # carteles
		px(86, 46, 12, 9, Color("c8472c"))
		px(86, 58, 9, 1, dark)
		px(86, 61, 11, 1, dark)
		px(104, 50, 14, 18, Color("3f7fb5"))
		px(106, 52, 10, 8, Color("ffc65a"))
		px(180, 108, 9, 11, Color("8a5a3a")) # planta
		for i in 5:
			px(177 + i * 3, 97 + absi(i - 2) * 2, 3, 12 - absi(i - 2) * 2, Color("3f8f4a") if i % 2 else Color("57ad5c"))
	if gym >= 3:
		for i in 12: # guirnalda
			var y := 66 + sin(i / 11.0 * PI) * 5.0
			px(126 + i * 11, y, 11, 1, dark)
			px(130 + i * 11, y + 1, 3, 3, Color("ffdf7a") if (i + int(clock * 2.0)) % 3 else EMBER)
		px(244, 40, 16, 2, Color("6e4a30")) # trofeos
		for i in 2:
			px(246 + i * 7, 33, 5, 4, Color("ffc65a"))
			px(248 + i * 7, 37, 1, 3, Color("d89a2c"))
		px(120, 140, 130, 14, Color(0.55, 0.16, 0.14, 0.55))
	_draw_gifts()
	if gym >= 4:
		var on := Color("ff9a4a") if int(clock * 7.0) % 23 else Color("8a4a2a")
		px(128, 74, 114, 15, Color(INK, 0.85))
		stage.draw_rect(Rect2(256, 148, 228, 30), on, false, 2.0)
		stage.draw_string(FONT, Vector2(366, 171), "LA CALDERA", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, on)

## Un detalle vivo en el escenario de cada capítulo.
func _draw_cap(c: int) -> void:
	var beat := 0.5 + 0.5 * sin(clock * 2.0)
	match c:
		1: # la brasa respira
			px(38, 105, 10, 2, Color(1.0, 0.45, 0.15, 0.3 + 0.6 * beat))
			for i in 4:
				var t := fmod(clock * 0.35 + i * 0.25, 1.0)
				px(floorf(42 + i * 3 + sin(clock * 2.0 + i) * 3.0), floorf(102 - t * 30.0), 1, 1, Color(1.0, 0.7, 0.3, 1.0 - t))
		2: # farola que falla
			if int(clock * 9.0) % 31 in [0, 2, 3]:
				for i in 11:
					px(196 - i * 1.6, 34 + i * 9, 8 + i * 3.2, 9, Color(0.12, 0.1, 0.16, 0.35))
			_snow(40, 9.0)
		3: # hojas
			for i in 12:
				px(floorf(fmod(i * 53.0 + clock * (9.0 + i % 4 * 3), 330.0)), floorf(70 + fmod(i * 31.0 + clock * 7.0, 100.0) + sin(clock * 2.0 + i) * 3.0), 2, 1, Color("d8783c") if i % 2 else Color("e8b04a"))
		4: # gotero y tubo que parpadea
			px(294, floorf(84 + fmod(clock, 1.0) * 20.0), 1, 2, Color("8ae8ff"))
			if int(clock * 8.0) % 29 in [0, 2]:
				px(230, 4, 46, 5, Color("8aa0ae"))
		5: # polvo en la luz de la lámpara
			for i in 10:
				px(floorf(250 + i * 7 + sin(clock * 0.7 + i) * 4.0), floorf(94 + fmod(i * 11.0 + clock * 2.0, 18.0)), 1, 1, Color(1.0, 0.9, 0.6, 0.6))
		6: # aquí la nieve sube
			_snow(70, -20.0)
			stage.draw_circle(Vector2(320, 196), 24.0, Color(0.4, 0.8, 1.0, 0.25 * beat))
		7: # el calor guardado late
			for i in 13:
				if i != 5 and i != 6:
					px(7 + i * 25, 112, 12, 6, Color(1.0, 0.85, 0.4, 0.25 + 0.35 * sin(clock * 3.0 + i)))
					px(9 + i * 25, floorf(116 - fmod(clock * 9.0 + i * 5, 18.0)), 2, 1, Color("ffe8a0"))
		8: # reflejos, gaviotas y faro
			for i in 16:
				px(floorf(150 + fmod(i * 17.0 + clock * 5.0, 42.0)), 98 + i * 2, 4 + i % 3, 1, Color(1.0, 0.9, 0.75, 0.35 + 0.35 * sin(clock * 3.0 + i)))
			for i in 3:
				var g := Vector2(floorf(fmod(clock * 8.0 + i * 120.0, 340.0) - 10.0), 74.0 + i * 5)
				var w := 1.0 if int(clock * 4.0 + i) % 2 else -1.0
				px(g.x, g.y, 2, 1, PAPER)
				px(g.x - 2, g.y - w, 2, 1, PAPER)
				px(g.x + 2, g.y - w, 2, 1, PAPER)
			px(37, 51, 6, 4, Color(1.0, 1.0, 0.8, beat))
		9: # flashes del público
			var q := int(clock * 5.0)
			for i in 3:
				px((q * 71 + i * 113) % 316, 40 + (q * 37 + i * 29) % 70, 3, 3, Color(1, 1, 1, 0.9))
		10: # nieva tras el cristal
			for i in 40:
				var x := floorf(fmod(i * 41.0 + sin(clock + i) * 4.0 + 320.0, 320.0))
				var y := floorf(70 + fmod(i * 23.0 + clock * (6.0 + i % 4 * 2), 30.0))
				if fmod(x + 2.0, 64.0) > 5.0 and absf(x - 162.0) > 15.0:
					px(x, y, 1, 1, Color("e8f6ff"))
		11: # algo empuja la puerta
			px(157 - beat, 56, 6 + beat * 2.0, 74, Color(0.8, 0.97, 1.0, 0.25 + 0.4 * beat))
			for i in 2:
				px(58 + i * 200, 68 - int(clock * 8.0 + i) % 2, 4, 6, Color("ffc65a"))
		12: # aliento frío
			for i in 26:
				var t := fmod(clock * 0.12 + i * 0.39, 1.0)
				px(floorf(fmod(i * 47.0 + sin(clock + i) * 5.0 + 320.0, 320.0)), floorf(176 - t * 120.0), 2, 1, Color(0.75, 0.92, 1.0, 0.5 * (1.0 - t)))

func _snow(count: int, speed: float) -> void:
	for i in count:
		var y := fposmod(i * 53.0 + clock * speed * (1.0 + i % 4 * 0.3), 180.0)
		px(floorf(fposmod(i * 97.0 + sin(clock + i) * 4.0, 320.0)), floorf(y), 1, 1, Color("cfe4f5"))

## Cuanto mejor te va, más ventanas naranjas en la ciudad.
func _draw_street() -> void:
	if gym == 0:
		for r in [[28, 108, 20, 14], [86, 108, 20, 14]]:
			px(r[0], r[1], r[2], r[3], Color("1a1418"))
			px(r[0] - 1, r[1] + 4, r[2] + 2, 3, Color("6e4a30"))
			px(r[0] - 1, r[1] + 10, r[2] + 2, 3, Color("6e4a30"))
	for i in gym * 16:
		var x := 124 + i * 37 % 88 if i % 3 else 254 + i * 29 % 62
		px(x, 96 + i * 23 % 32, 2, 3, EMBER if i % 2 else Color("ffc65a"))
	if gym >= 2:
		px(34, 94, 68, 3, Color("ffc65a"))

func _draw_fire() -> void:
	if fire <= 0.0:
		stage.draw_rect(Rect2(56, 212, 60, 6), Color("3a3344"))
		return
	var step := int(clock * 9.0)
	for i in 18:
		var n := absf(sin(i * 12.9 + step * 1.7))
		var h := snappedf((8.0 + fire * 0.4) * (0.4 + 0.6 * n) * (1.0 - absf(i - 8.5) / 14.0), 2.0)
		var x := 52.0 + i * 4.0
		stage.draw_rect(Rect2(x, 218 - h, 4, h), Color("c8472c"))
		stage.draw_rect(Rect2(x, 218 - h * 0.65, 4, h * 0.65), EMBER)
		stage.draw_rect(Rect2(x, 218 - h * 0.3, 4, h * 0.3), Color("ffdf7a"))

# ---------------------------------------------------------------- piezas de UI
func box(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.content_margin_left = 4
	s.content_margin_right = 4
	s.content_margin_top = 1
	s.content_margin_bottom = 1
	s.anti_aliasing = false
	return s

func clear(new_scene: String, new_actors: Array) -> void:
	for c in ui.get_children():
		ui.remove_child(c)
		c.queue_free()
	tick = Callable()
	back = Callable()
	opened = Time.get_ticks_msec()
	banner.position.y = 0
	busy = new_scene != "gym"
	scene = new_scene
	actors = new_actors
	music("story" if scene == "street" or scene.begins_with("cap") else ("cold" if fire <= 0.0 else song))

func panel(x: float, y: float, w: float, h: float, alpha := 0.93) -> void:
	var p := Panel.new()
	var s := box(Color(INK, alpha), Color("7a5a4a"))
	p.add_theme_stylebox_override("panel", s)
	p.position = Vector2(x, y)
	p.size = Vector2(w, h)
	ui.add_child(p)

func text(t: String, x: float, y: float, w := 0.0, color := PAPER, big := 1, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", 12 * big)
	l.add_theme_constant_override("line_spacing", 1)
	l.horizontal_alignment = align
	if w > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = w
	l.text = t
	ui.add_child(l)
	l.position = Vector2(x, y)
	l.size = Vector2(w, 0)
	return l

func button(t: String, x: float, y: float, w: float, f: Callable, disabled := false, h := 24.0) -> Button:
	var b := Button.new()
	b.text = t
	b.disabled = disabled
	b.pressed.connect(f)
	ui.add_child(b)
	b.position = Vector2(x, y)
	b.size = Vector2(w, h)
	if t in ["Volver", "Volver al gimnasio", "Atrás"]:
		back = f
	if not disabled and t in ["Ya entrené", "Listo", "Continuar", "Siguiente", "Volver al gimnasio"]:
		b.grab_focus()
	return b

## Campo de texto: cambia los signos que la fuente no tiene y deja salir con un solo Escape.
func field(le: LineEdit) -> void:
	le.text_changed.connect(func(t: String) -> void:
		var c := t
		for q in [["\u201c", "\""], ["\u201d", "\""], ["\u2019", "'"], ["\u2018", "'"], ["\u2026", "."], ["\u00e7", "c"], ["\u00c7", "C"], ["\u00dc", "ü"]]:
			c = c.replace(q[0], q[1])
		if c != t:
			var at := le.caret_column
			le.text = c
			le.caret_column = at)
	le.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE and back.is_valid():
			le.accept_event()
			back.call())

func bar(x: float, y: float, w: float, h: float, v: float, c: Color) -> void:
	var back := ColorRect.new()
	back.color = Color("2a2432")
	back.position = Vector2(x, y)
	back.size = Vector2(w, h)
	ui.add_child(back)
	var fr := ColorRect.new()
	fr.color = c
	fr.position = Vector2(x + 1, y + 1)
	fr.size = Vector2(maxf(0.0, (w - 2) * clampf(v, 0, 1)), h - 2)
	ui.add_child(fr)

## Selector numérico: - valor +, con pasos grandes opcionales.
func stepper(t: String, x: float, y: float, st: Dictionary, key: String, lo: float, hi: float, step: float, fmt: Callable, big := 0.0) -> void:
	text(t, x, y + 5)
	var l := text(fmt.call(st[key]), x + 200, y + 5, 110, EMBER, 1, HORIZONTAL_ALIGNMENT_CENTER)
	var ch := func(d: float) -> void:
		st[key] = clampf(st[key] + d, lo, hi)
		l.text = fmt.call(st[key])
	button("-", x + 176, y, 22, ch.bind(-step), false, 20)
	button("+", x + 312, y, 22, ch.bind(step), false, 20)
	if big > 0.0:
		button("- -", x + 148, y, 26, ch.bind(-big), false, 20)
		button("+ +", x + 336, y, 26, ch.bind(big), false, 20)

func title(t: String) -> void:
	panel(16, 12, 608, 336)
	text(t, 30, 20, 0, EMBER, 2)

func play(s: String) -> void:
	player.stream = SND[s]
	player.play()

## Cambia de tema con un fundido corto. La música va por debajo de las señales.
func music(t: String) -> void:
	if t == track:
		return
	track = t
	if fade != null:
		fade.kill()
	fade = create_tween()
	if band.playing:
		fade.tween_property(band, "volume_linear", 0.0, 0.35)
	fade.tween_callback(func() -> void:
		var w: AudioStreamWAV = MUSIC[t]
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)
		band.stream = w
		band.play())
	fade.tween_property(band, "volume_linear", loud(), 0.5)

func loud() -> float:
	return pow(m.d.vol / 10.0, 2.0) * 0.9

func set_volume(v: int) -> void:
	m.d.vol = clampi(v, 0, 10)
	if fade != null and fade.is_running():
		fade.kill()
		if band.stream == null or band.stream != MUSIC.get(track):
			var t := track
			track = ""
			music(t)
			return
	band.volume_linear = loud()

var before_mute := 5
func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo:
		return
	if e.keycode == KEY_ESCAPE and back.is_valid():
		back.call()
	elif e.keycode == KEY_F11:
		m.d.full = not m.d.full
		set_full(m.d.full)
		if m.has_profile():
			save()
	elif e.keycode == KEY_M:
		if int(m.d.vol) > 0:
			before_mute = int(m.d.vol)
			set_volume(0)
		else:
			set_volume(before_mute)
		if m.has_profile():
			save()

func set_full(on: bool) -> void:
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)

## El aviso vive fuera de "ui": cambiar de pantalla no lo borra; solo guardar bien.
func save() -> bool:
	var good: bool = m.save()
	banner.visible = not good or (m.note != "" and Time.get_ticks_msec() < 60000)
	if m.conflict:
		banner.text = "Hay otra ventana del juego más nueva. Esto NO se guardó: cierra esta y usa la otra."
	elif not good:
		banner.text = "No se pudo guardar la partida. Revisa el espacio en disco: se intentará de nuevo."
	return good

func n1(v: float) -> String:
	return str(int(round(v)))

# ---------------------------------------------------------------- creación
func show_profile(st := {}, fix := false) -> void:
	if fix and st.is_empty():
		var p: Dictionary = m.d.profile
		st = {"name": p.name, "kg": p.kg, "cm": p.cm, "age": p.age, "sex": 0.0 if p.sex == "h" else 1.0}
	if st.is_empty():
		st = {"name": "Nico", "kg": 70.0, "cm": 170.0, "age": 30.0, "sex": 0.0, "level": 0.0}
	clear("gym" if fix else "street", [])
	title("Corregir mis datos" if fix else "Tus datos reales")
	text("Con ellos se estima tu gasto. Se guardan solo en este PC.", 30, 48, 0, DIM)
	text("Nombre", 60, 73)
	var le := LineEdit.new()
	le.text = st.name
	le.max_length = 14
	field(le)
	le.text_changed.connect(func(_t: String) -> void: st.name = le.text)
	ui.add_child(le)
	le.position = Vector2(236, 70)
	le.size = Vector2(158, 22)
	if not fix:
		stepper("Peso", 60, 98, st, "kg", 35, 250, 1, func(v): return "%d kg" % v, 10)
	stepper("Estatura", 60, 124, st, "cm", 130, 220, 1, func(v): return "%d cm" % v, 10)
	stepper("Edad", 60, 150, st, "age", 18, 90, 1, func(v): return "%d años" % v, 10)
	stepper("Sexo (fórmula)", 60, 176, st, "sex", 0, 1, 1, func(v): return ["Hombre", "Mujer"][int(v)])
	if fix:
		text("El peso y el nivel se cambian en Estado. Al corregir esto se recalculan tus estimaciones, no tus calorías ya anotadas.", 60, 236, 510, DIM)
		button("Volver", 370, 314, 100, show_state)
		button("Guardar", 480, 314, 130, func() -> void:
			var was: float = P.bmi(m.d.profile.kg, m.d.profile.cm)
			var who: String = st.name.strip_edges()
			m.d.profile.merge({"name": who if who != "" else m.d.profile.name, "cm": st.cm, "age": st.age, "sex": "h" if st.sex == 0.0 else "m"}, true)
			if low_weight(was, m.d.profile.kg):
				return
			save()
			show_state())
		return
	stepper("Nivel", 60, 202, st, "level", 0, 2, 1, func(v): return D.LEVELS[int(v)].name)
	text("Principiante: 4 días de 20 min. Intermedio: 5 de 30. Avanzado: 6 de 40. Si dudas, elige el menor: la meta sube sola, poco a poco, durante el año.", 60, 236, 510, DIM)
	text("El juego es para mayores de 18. Las fórmulas no valen para menores.", 60, 274, 0, DIM)
	button("Continuar", 480, 314, 130, func() -> void: show_screening(st))

## Cuestionario de salud: al empezar y cada vez que algo cambie (again).
func show_screening(st: Dictionary, picks := {}, again := false, focus := -1) -> void:
	clear("gym" if again else "street", [])
	title("Tu salud ahora" if again else "Antes de sudar")
	text("Marca lo que se aplique a ti:", 30, 48)
	for i in D.SCREEN.size():
		var b := button(("[X]  " if picks.get(i, false) else "[  ]  ") + D.SCREEN[i], 30, 64 + i * 19, 580, func() -> void:
			picks[i] = not picks.get(i, false)
			show_screening(st, picks, again, i), false, 18)
		if i == focus:
			b.grab_focus()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	text("Si marcas algo, habla con tu médico antes de entrenar: el juego no te contará faltas hasta que confirmes su visto bueno. Esto no sustituye una valoración médica.", 30, 236, 580, DIM)
	if again:
		button("Volver", 30, 314, 90, hub)
		button("Guardar", 480, 314, 130, func() -> void:
			m.d.health_day = m.today()
			if picks.values().has(true):
				m.set_limited(true)
				m.d.hide_body = m.d.hide_body or picks.get(7, false)
			save()
			hub())
		return
	button("Atrás", 30, 314, 90, func() -> void: show_profile(st))
	button("Encender la caldera", 460, 314, 150, func() -> void:
		var who: String = st.name.strip_edges()
		var low: bool = P.bmi(st.kg, st.cm) < 18.5
		m.d.profile = {"name": who if who != "" else "Nico", "kg": st.kg, "cm": st.cm, "age": st.age, "sex": "h" if st.sex == 0.0 else "m", "level": int(st.level)}
		m.d.start = m.today()
		m.set_plan(int(st.level), st.kg)
		m.d.health_day = m.today()
		m.d.hide_body = low or picks.get(7, false)
		if low or picks.values().has(true):
			m.set_limited(true)
		save()
		var lines: Array = S.INTRO.duplicate()
		if low:
			lines.append("Tu peso es bajo para tu estatura. Habla con un médico antes de entrenar. Cuando te dé su visto bueno, márcalo en Estado.")
		story(lines, -1, hub))

## Quién habla: el cuaderno, hasta que Inés aparece en persona en el capítulo 11.
func voz() -> String:
	return "INÉS: " if int(m.d.won) >= 11 else "CUADERNO: "

func guide() -> Array:
	return [{"sprite": 1, "x": 560, "y": 340, "pose": "idle", "flip": true}] if int(m.d.won) >= 11 else []

## El Otro no tiene nombre hasta la llave del Sargento (capítulo 7).
func sombra() -> String:
	return "El Otro" if int(m.d.won) >= 7 else "El frío"

## where: escenario. Los de capítulo son "cap1" a "cap12".
func story(lines: Array, sprite: int, done: Callable, i := 0, where := "street") -> void:
	clear(where, [{"sprite": 0, "x": 240, "y": 322, "pose": "idle"}])
	if sprite >= 0:
		actors.append({"sprite": sprite, "x": 400, "y": 322, "pose": "idle", "flip": true})
	var h := maxf(66.0, FONT.get_multiline_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, 528, 12).y + 60.0)
	panel(40, 20, 560, h)
	text(lines[i], 56, 32, 528)
	button("Siguiente", 490, h - 10, 100, func() -> void:
		if i + 1 < lines.size():
			story(lines, sprite, done, i + 1, where)
		else:
			done.call())
	if lines.size() > 2:
		button("Saltar", 50, h - 10, 70, done)

# ---------------------------------------------------------------- gimnasio
func hub() -> void:
	busy = false
	day_seen = m.today()
	if int(m.d.last_day) >= 0 and (m.today() < int(m.d.last_day) or m.today() - int(m.d.last_day) > 60):
		show_clock()
		return
	if int(m.d.last_day) != m.today():
		m.d.last_day = m.today()
		save()
	if not m.d.scene.is_empty():
		after_fight()
		return
	if not m.peek(m.today()).has("sleep"):
		show_check_in()
		return
	var gap: Array = m.gap_days()
	if not snooze and gap.size() > 7:
		show_gap(gap)
		return
	var blank: Array = m.pending_days()
	if not snooze and not blank.is_empty():
		show_ask(m.today() - int(blank[0]), blank.size())
		return
	var te: Dictionary = m.peek(m.today())
	var hour := int(fposmod(m.now(), 86400.0) / 3600.0)
	var calm: bool = m.limited() or m.sim().today == "R"
	if asked_day != m.today() and not calm and m.today() != int(m.d.start) and (hour >= 19 or hour < 4) and not (te.has("sessions") or te.get("rest", false) or te.get("ill", false)):
		asked_day = m.today()
		show_ask(0, 1)
		return
	var was := [m.d.best, m.d.spent, m.d.months_seen]
	var s: Dictionary = m.settle()
	if was != [m.d.best, m.d.spent, m.d.months_seen]:
		save()
	fire = s.fire
	gym = s.gym
	var done: bool = m.trained(te)
	var last: Dictionary = te.sessions[-1] if te.has("sessions") else {}
	song = {"F": "fuerza", "C": "cardio"}.get(last.get("kind", ""), "gym") if done else "gym"
	if m.today() - int(m.d.health_day) >= 84:
		show_health_ask()
		return
	if s.months.size() > int(m.d.months_seen):
		m.d.months_seen = s.months.size()
		save()
		show_report()
		return
	body = s.look
	if body != int(m.d.look):
		var old := int(m.d.look)
		m.d.look = body
		save()
		var say := ""
		if s.look_fat > old / 3:
			say = D.FAT[s.look_fat].say
		elif s.look_muscle > old % 3:
			say = D.MUSCLE[s.look_muscle].say
		if say != "" and not private_body():
			play("ok")
			story(["TU CUERPO CAMBIA: %s\n\n%s" % [look_name(s), say]], -1, hub)
			return
	var pg: int = m.next_page(s)
	if pg >= 0:
		m.read_page(pg)
		save()
		play("ok")
		var c: Dictionary = S.CHAPTERS[pg / 4]
		story(["CAPÍTULO %d: %s  ·  semana %d de 48\n\n%s" % [pg / 4 + 1, c.title, pg + 1, c.pages[pg % 4]]], c.sprite if pg % 4 == 3 else (1 if pg >= 40 and pg < 44 else -1), hub, 0, "gym" if pg == 38 else "cap%d" % (pg / 4 + 1))
		return
	var ill: bool = int(m.d.ill_from) >= 0
	var warm: int = m.heat_day()
	if warm >= 0 and not later:
		show_warm(warm)
		return
	if not ill and not m.limited() and not done and not s.tired and plan_b_due(s):
		show_plan_b(true)
		return
	clear("gym", [{"sprite": 0, "x": 330, "y": 262, "pose": POSES.get(last.get("name", ""), POSES.get(last.get("kind", ""), "idle")), "fps": 1.2}])
	var pals := []
	for r in 3: # solo entrenan contigo los rivales que ya conociste
		if int(m.d.won) > [0, 1, 5][r]:
			pals.append([2, 3, 5][r])
	for i in mini(pals.size(), int(s.students / 3)):
		actors.append({"sprite": pals[i], "x": 430 + i * 62, "y": 252 - i % 2 * 4, "pose": ["squat", "jab", "stretch"][i], "fps": 1.0 + i * 0.3})
	if s.last == 0 and int(m.d.won) < 12:
		actors.append({"sprite": 7, "x": 606, "y": 258, "pose": "guard", "flip": true})
	panel(0, 0, 640, 40)
	tip(text("FUEGO", 8, 5, 0, EMBER), "Sube al entrenar y baja si faltas. A la cuarta falta seguida se apaga.")
	bar(44, 6, 96, 9, s.fire / 100.0, EMBER if s.fire > 30 else COLD)
	tip(text("HOY", 8, 22, 0, EMBER), "Las calorías de entrenamiento de hoy frente a tu meta.")
	var lim: bool = m.limited()
	bar(44, 23, 96, 9, 0.0 if lim else s.today_kcal / s.goal, Color("ffc65a"))
	text("Sin meta por ahora" if lim else "%s / %s kcal activas" % [n1(s.today_kcal), n1(s.goal)], 148, 21)
	tip(text("Brasas %s" % n1(s.embers), 148, 4), "La moneda del juego: 1 por cada caloría entrenada. Se gastan en Mejoras.")
	tip(text("Racha %d" % s.streak, 300, 4), "Días entrenados sin ninguna falta. Descansar no la corta.")
	text("Días %d/%d" % [s.w.t, m.level().days], 300, 21)
	tip(text("Ritmo %d%%" % int(s.rhythm * 100), 410, 4, 0, PAPER if s.rhythm > 0.95 else COLD), "Tu daño en el combate. Baja con cada falta y vuelve al entrenar.")
	tip(text("Alumnos %d" % s.students, 410, 21), "Te animan en el combate: cuantos más, más aire tienes.")
	var rd: float = m.readiness()
	tip(text("Preparación %d" % rd, 510, 4, 0, Color("9be08a") if rd >= 70 else (Color("ffc65a") if rd >= 40 else Color("ff7a6a"))), "Cuánto se recuperó tu cuerpo, según sueño, molestias y entrenamientos. Con menos de 40, toca descansar.")
	tip(text("Año: %d/48 sem" % mini(48, s.weeks), 510, 21), "Semanas cumplidas. Cada una abre una página de la historia.")
	panel(0, 268, 640, 92)
	text(advice(s, rd, ill), 10, 273, 620)
	var plan: String = "R" if te.get("rest", false) else s.today
	var hoy: String = "HOY: " + ("MÉDICO PRIMERO" if lim else ("HECHO" if done else D.KINDS[plan]))
	panel(230, 46, 180, 56)
	text("Fuerza %d/%d  ·  Cardio %d/%d" % [s.w.F, m.level().F, s.w.C, m.level().C], 230, 68, 180, PAPER, 1, HORIZONTAL_ALIGNMENT_CENTER)
	var wf: int = m.weeks_to_fight(s)
	text("Combate: ¡listo!" if wf == 0 else "Combate en %d %s" % [wf, "semana" if wf == 1 else "semanas"], 230, 83, 180, PAPER, 1, HORIZONTAL_ALIGNMENT_CENTER)
	text(hoy + ("  (suave)" if s.easy and not done and not lim else ""), 230, 53, 180, Color("9be08a") if done else (Color("ffc65a") if plan != "R" and not lim else COLD), 1, HORIZONTAL_ALIGNMENT_CENTER)
	var go := [["Ya entrené", show_log, ill], ["Descansar", show_rest, ill or m.peek(m.today()).get("rest", false)], ["La calle (!)" if m.someone_waits() != "" else "La calle", show_street, false],
		["Mural", show_mural, false], ["Ring", show_ring, false], ["Plan del año", show_plan, false],
		["Mejoras", show_shop, false], ["Cuaderno", show_diary, false], ["Mi plan B", show_plan_b, false],
		["Estado", show_state, false], ["Ciencia", show_science, false], ["Ya me recuperé" if ill else "Enfermo o dolor", toggle_ill, false]]
	banner.position.y = 248 # sin tapar Fuego, Brasas y Racha
	for i in go.size():
		button(go[i][0], 8 + i % 6 * 105, 302 + i / 6 * 28, 99, go[i][1], go[i][2])

func tip(l: Label, t: String) -> void:
	l.mouse_filter = MOUSE_FILTER_STOP
	l.tooltip_text = t

func pick(list: Array) -> String:
	return list[m.today() % list.size()]

## El juego informa y reacciona; qué ejercicio hacer lo decide el jugador.
func advice(s: Dictionary, rd: float, ill: bool) -> String:
	var e: Dictionary = m.peek(m.today())
	var done: bool = m.trained(e)
	if ill:
		return "Primero la salud: todo está congelado y no pierdes nada. Con dolor en el pecho o falta de aire, llama a emergencias. Cuando estés bien, pulsa \"Ya me recuperé\"."
	if m.limited():
		return "Habla primero con tu médico. Mientras tanto no hay faltas, meta ni brasas. Cuando te dé su visto bueno, márcalo en Estado."
	if m.rival_ready(s) and s.can_fight:
		return "%s te espera: es el combate del mes. Hoy entrenaste, así que puedes pelear." % S.CHAPTERS[m.current_rival()].rival
	if done and s.today_kcal >= s.limit:
		return voz() + "Suficiente por hoy. Llegaste a tu máximo: seguir no suma nada. Come, toma agua y duerme."
	if done and s.extra:
		return voz() + "Ya cumpliste tus días. Hoy el fuego se alegra, pero no da brasas ni mejoras: ahora crece descansar."
	if done and s.today_kcal >= s.goal:
		return voz() + "Meta cumplida. Con esto basta por hoy. " + pick(D.SAY_DONE)
	if done:
		return voz() + pick(D.SAY_DONE)
	if s.trained == 0 and m.today() - int(m.d.start) < 7 and rd >= 40 and not e.get("rest", false):
		return voz() + "Entrena fuera del juego, a tu manera. Al terminar, pulsa \"Ya entrené\" y cuéntame qué hiciste. Pasa el mouse sobre los números de arriba para saber qué son."
	if s.seq >= 7:
		return voz() + "Siete días seguidos. Hoy el fuego se cuida descansando: no es falta, y entrenar no daría brasas ni mejoras."
	if e.get("sore", 0.0) >= 7.0:
		return voz() + "Con ese dolor hoy no se entrena, y no es falta. Si es agudo, está en una articulación o dura más de 3 días, consulta a un médico."
	if rd < 40:
		return voz() + "Tu cuerpo pide descanso. Hoy descansar no es falta ni gasta tus descansos de la semana."
	if s.back > 0:
		return voz() + "Vuelves de una pausa. Durante %d %s la meta es menor y no hay faltas. Si aparece dolor, para." % [s.back, "día" if s.back == 1 else "días"]
	if s.out:
		return "La caldera se apagó, pero sigue en su sitio. Registra 10 minutos o más de lo que quieras y vuelve a arder."
	if s.w.t >= int(m.level().days) - 1 and (s.w.F == 0 or s.w.C == 0):
		return voz() + "Esta semana todo fue de %s. Para abrir la página falta algo de %s." % (["cardio", "fuerza"] if s.w.F == 0 else ["fuerza", "cardio"])
	if (s.today == "R" or e.get("rest", false)) and m.someone_waits() != "":
		return "Día de descanso. %s te abrió la puerta: pasa por La calle." % m.someone_waits()
	if s.today == "R" or e.get("rest", false):
		return pick([D.REST_LOW, D.REST_LOW, D.REST_MID, D.REST_HIGH, D.REST_HIGH][s.gym])
	var turn := "Toca fuerza." if s.today == "F" else "Toca cardio."
	if s.miss > 0 and m.d.planb.get("then", "") != "":
		return voz() + turn + " Tu plan B, con tu letra: \"%s\"" % m.d.planb.then
	if s.miss > 0:
		return voz() + turn + " " + pick(D.SAY_MISS)
	if rd < 70:
		return voz() + turn + " Vas a media energía: tú sabes qué te sienta bien hoy."
	return voz() + turn + " " + pick(D.SAY_GO)

func toggle_ill() -> void:
	if int(m.d.ill_from) < 0:
		show_alarm()
	else:
		show_recover()

func show_health_ask() -> void:
	clear("gym", [])
	panel(70, 80, 500, 150)
	text("¿Cambió algo en tu salud?", 86, 90, 0, EMBER, 2)
	text("Pasaron tres meses desde la última vez: un diagnóstico, una medicina nueva, un embarazo, una lesión o una operación.", 86, 122, 468)
	button("Nada cambió", 86, 190, 180, func() -> void:
		m.d.health_day = m.today()
		save()
		hub())
	button("Revisar la lista", 290, 190, 180, func() -> void: show_screening({}, {}, true))

## days: días en blanco que se marcan como enfermo solo al contestar.
func show_recover(days := []) -> void:
	clear("gym", [])
	title("Antes de volver")
	var well := func() -> void:
		for x in days:
			m.entry(int(x)).ill = true
		if days.size() >= 28: # tras una pausa larga se repasa también el cuestionario de salud
			m.d.health_day = m.today() - 84
		m.set_ill(false)
	text("Durante esta pausa, ¿tuviste dolor en el pecho, desmayo, palpitaciones o falta de aire?", 30, 60, 570)
	text("Si fue otra cosa, vuelve solo si llevas al menos 24 horas sin fiebre y sin medicinas para bajarla. Al volver, la meta baja unos días y no hay faltas.", 30, 96, 570, DIM)
	button("Sí, tuve alguna", 30, 150, 180, func() -> void:
		well.call()
		m.set_limited(true)
		save()
		story(["No entrenes todavía, aunque se te haya pasado. Habla con tu médico y marca su visto bueno en Estado. Mientras tanto no hay faltas."], -1, hub))
	button("No, ya estoy bien", 220, 150, 180, func() -> void:
		well.call()
		save()
		hub())
	button("Volver", 520, 314, 90, hub)

const SLEEP := [["Menos de 5", 4.5], ["5 a 6", 5.5], ["6 a 7", 6.5], ["7 a 8", 7.5], ["Más de 8", 8.5]]
func show_check_in(st := {"sleep": 0.0, "sore": 0.0}, ago := -1) -> void:
	clear("gym", guide())
	panel(70, 70, 430, 200)
	var hour := int(fposmod(m.now(), 86400.0) / 3600.0)
	text("Buenos días" if hour >= 4 and hour < 12 else "Hola", 86, 78, 0, EMBER, 2)
	text(voz() + ("Antes del fuego, anota cómo está el cuerpo." if ago < 0 else "Corrige cómo estabas %s." % day_name(ago)), 86, 108)
	text("Horas dormidas%s" % ("  (sin anotar)" if st.sleep == 0.0 else ""), 86, 126)
	for i in SLEEP.size():
		var on: bool = st.sleep == SLEEP[i][1]
		var b := button(SLEEP[i][0], 86 + i * 80, 141, 76, func() -> void:
			st.sleep = 0.0 if on else SLEEP[i][1]
			show_check_in(st, ago), false, 20)
		if on:
			b.add_theme_stylebox_override("normal", box(Color("c8472c"), Color("ffc65a")))
	stepper("Molestia antes de entrenar", 86, 172, st, "sore", 0, 10, 1, func(v): return "%d de 10" % v)
	text("Un dolor agudo o en una articulación no es cansancio normal: descansa y consulta.", 86, 202, 400, DIM)
	button("Listo" if st.sleep > 0.0 else "Seguir sin anotar sueño", 390 if st.sleep > 0.0 else 306, 238, 96 if st.sleep > 0.0 else 180, func() -> void:
		m.check_in(st.sleep, st.sore, maxi(0, ago))
		save()
		if ago < 0:
			hub()
		else:
			show_fix(m.today() - ago))

func show_rest() -> void:
	clear("gym", [])
	title("Descansar")
	var sm: Dictionary = m.sim()
	var left: int = sm.rests
	var free: bool = sm.tired or sm.back > 0 or sm.seq >= 7 or m.limited()
	text("Los descansos del calendario se cuentan solos. Aquí puedes adelantar uno. Te quedan %d esta semana." % left, 30, 56, 570)
	if free:
		text("Hoy tu cuerpo necesita descanso: no gasta ninguno y no es falta.", 30, 84, 570, Color("9be08a"))
	elif left == 0:
		text("Ya usaste los de esta semana: hoy puede contar como falta. Si tu cuerpo lo pide, descansa igual: una falta se recupera.", 30, 84, 570, Color("ff7a6a"))
	text("Para recuperar mejor: 7 horas o más de sueño, comer suficiente y agua.", 30, 118, 570, DIM)
	button("Descansar hoy", 30, 156, 180, func() -> void:
		m.mark_rest(true)
		save()
		play("ok")
		hub())
	button("Volver", 520, 314, 90, hub)

# ---------------------------------------------------------------- registro
## Enfermo o con dolor: primero las señales de emergencia. Congela la partida solo al confirmarlo.
func show_alarm() -> void:
	clear("gym", [])
	title("Primero la salud")
	text("Llama ahora a emergencias si tienes:", 30, 56, 570, Color("ff7a6a"))
	text("- Dolor, presión u opresión en el pecho\n- Molestia que pasa a brazos, cuello, mandíbula, espalda o estómago\n- Falta de aire, sudor frío, náuseas o latidos irregulares\n- Desmayo o sensación de desmayo", 30, 76, 570)
	text("No esperes a ver si se pasa y no manejes tú. Después, no entrenes hasta que un médico te valore.", 30, 142, 570, Color("ff7a6a"))
	text("Si es un dolor muscular o articular, descansa y consulta si no mejora.", 30, 172, 570)
	text("Si sigues, el juego queda congelado, sin penalización, hasta que pulses \"Ya me recuperé\".", 30, 200, 570, DIM)
	button("Tengo o tuve alguna de estas señales", 30, 250, 280, func() -> void:
		m.set_ill(true)
		m.set_limited(true)
		save()
		story(["Pide ayuda médica ahora si los síntomas siguen. No entrenes hasta que un médico te valore, aunque se te pase. Después, marca su visto bueno en Estado."], -1, hub))
	button("No: otra enfermedad o dolor", 330, 250, 230, func() -> void:
		m.set_ill(true)
		save()
		hub())
	button("Volver", 520, 314, 90, hub)

## before: situación previa; snap: diario previo, para poder deshacer.
func show_result(st: Dictionary, s: Dictionary, before: Dictionary, snap: Dictionary) -> void:
	var good := save()
	play("ok")
	var ago := int(st.day)
	var sim: Dictionary = m.sim()
	fire = sim.fire
	clear("gym", [{"sprite": 0, "x": 540, "y": 330, "pose": POSES.get(s.name, POSES[s.kind]), "k": 3.0, "fps": 2.0}])
	panel(16, 12, 440, 336)
	text("Sesión guardada" if good else "NO se guardó", 30, 24, 0, EMBER if good else Color("ff7a6a"), 2)
	text("%s, %s min%s" % [s.name, n1(s.min), "" if ago == 0 else " (%s)" % day_name(ago)], 30, 54)
	var counts: bool = not s.rest and not s.lim and Model.trained(m.peek(m.today() - ago))
	text("%s kcal activas" % n1(s.kcal) if counts or s.lim else "0 kcal", 30, 72, 0, Color("ffc65a") if counts else COLD, 2)
	var why := ""
	var e: Dictionary = m.peek(m.today() - ago)
	if not s.lim and not s.rest and not Model.pays(e, s):
		why = "Quedó anotado, sin premio ni falta: ese día estabas enfermo o con mucho dolor. Si fue un error, corrígelo en el Mural."
	elif s.lim:
		why = "Quedó anotado. Sin el visto bueno de tu médico no da brasas ni mejoras."
	elif s.rest:
		why = "Le hace bien a tu salud. En este juego cuenta como descanso: no suma calorías ni mejoras y usa uno de los descansos de la semana."
	elif not counts:
		why = "Aún no suma: hacen falta 10 minutos o más en el día."
	elif ago == 0:
		why = "Hoy llevas %s de %s.%s" % [n1(sim.today_kcal), n1(sim.goal), "  Meta cumplida: con esto basta." if sim.today_kcal >= sim.goal else ""]
	else:
		why = "Día corregido. Faltas seguidas ahora: %d." % sim.miss
	text(why, 30, 102, 410, DIM)
	if counts:
		text("Lo que ganaste", 30, 130, 0, EMBER)
		text("Brasas: +%s%s" % [n1(maxf(0.0, sim.embers - before.embers)), "  (20% extra por alternar)" if ago == 0 and sim.get("alt", false) and not sim.extra else ""], 30, 146)
		text("Fuego: %s > %s" % [n1(before.fire), n1(sim.fire)], 30, 162)
		text("Semana: fuerza %d de %d, cardio %d de %d%s" % [sim.w.F, m.level().F, sim.w.C, m.level().C, "  ¡Cumplida!" if sim.w.done else ""], 30, 178)
		if sim.can_fight and m.rival_ready(sim):
			text("Ya puedes pelear contra %s." % S.CHAPTERS[m.current_rival()].rival, 30, 194, 0, Color("9be08a"))
		var g := []
		var got := 0.0
		for k in s.gain:
			var up: float = sim.stats[k] + sim.gains.get(k, 0.0) - before.stats[k] - before.gains.get(k, 0.0)
			got += maxf(0.0, up)
			g.append("%s +%.1f" % [D.STAT_NAMES[k], up] if up >= 0.05 else D.STAT_NAMES[k])
		text("Fue un día de más: cuida el fuego, pero no da brasas ni mejoras. Ahora crece descansar." if (ago == 0 and sim.extra) or (ago > 0 and got <= 0.0 and sim.embers - before.embers < 0.5) else "Tus calorías suben: %s. Con menos de 7 h de sueño, sube menos." % ", ".join(g), 30, 212, 410, Color("9be08a"))
		text("Regla del juego: deja descansar %s unas %d horas. Tu cuerpo puede pedir más." % [", ".join(s.zones), int(P.recovery_hours(st.rpe, m.peek(m.today()).get("sleep", 0.0)))], 30, 246, 410, DIM)
		if s.q < 1.0:
			text("Entrenaste una zona aún cansada: la mejora baja al 60%.", 30, 280, 410, Color("ff7a6a"))
	button("Deshacer y corregir", 30, 314, 150, func() -> void:
		m.d.log = snap
		save()
		show_log(st))
	button("Volver al gimnasio", 290, 314, 150, hub)

func day_name(ago: int) -> String:
	if ago < 2:
		return ["hoy", "ayer"][ago]
	var t: Dictionary = Time.get_date_dict_from_unix_time((m.today() - ago) * 86400)
	return "el %s %d" % [["domingo", "lunes", "martes", "miércoles", "jueves", "viernes", "sábado"][t.weekday], t.day]

## El juego pregunta por cada día que quedó sin registrar.
func show_ask(ago: int, left: int) -> void:
	clear("gym", guide())
	panel(50, 60, 460, 224)
	text("¿Entrenaste %s?" % day_name(ago), 66, 70, 0, EMBER, 2)
	if ago == 0:
		text(voz() + "¿Algo que anotar hoy? Si no, la hoja sigue abierta mañana.", 66, 102, 428)
	else:
		text("Si no entrenaste, cuenta como falta." if m.costs(m.today() - ago) else "Ese día no era falta: si no entrenaste, no pierdes nada.", 66, 102, 428)
		if left > 1:
			text("Días por revisar: %d" % left, 66, 120, 0, DIM)
	text("Moverte en tu día normal te hace bien, aunque aquí no suma: cuenta solo lo que entrenas a propósito.", 66, 146, 428, DIM)
	button("Sí, entrené", 66, 180, 200, func() -> void: show_log(new_log(ago, true)))
	if ago == 0:
		button("Todavía no", 276, 180, 218, hub)
		return
	var mark := func(k: String, days: Array) -> void:
		if Time.get_ticks_msec() - opened < 350:
			return # un doble clic no contesta también el día siguiente
		for x in days:
			m.entry(int(x))[k] = true
		save()
		hub()
	button("No, fue un día pasivo", 276, 180, 218, mark.bind("asked", [m.today() - ago]))
	button("Ese día estuve mal", 66, 212, 200, show_recover.bind([m.today() - ago]))
	button("Pregúntame luego", 276, 212, 218, func() -> void:
		snooze = true
		hub())
	if left > 1:
		button("No entrené en ninguno", 66, 244, 200, mark.bind("asked", m.pending_days()))
		button("Estuve mal todos esos días", 276, 244, 218, show_recover.bind(m.pending_days()))

func new_log(ago: int, asked := false) -> Dictionary:
	var st := {"a": float(m.d.last_act), "min": float(m.d.last_min), "rpe": float(m.d.last_rpe), "day": float(ago)}
	recall(st)
	if asked:
		st.asked = true
	return st

## Cada actividad recuerda sus propios minutos y esfuerzo.
func recall(st: Dictionary) -> void:
	st.merge(m.d.acts.get(str(int(st.a)), {}), true)

## El jugador decide qué entrenar; aquí solo dice qué hizo.
func show_log(st := {}) -> void:
	if st.is_empty():
		st = new_log(0)
	clear("gym", [])
	title("¿Qué entrenaste %s?" % day_name(int(st.day)) if st.has("asked") else "¿Qué entrenaste?")
	for c in D.LOG_GROUPS.size():
		var x := 30 + c * 195
		text(D.LOG_GROUPS[c][0], x, 46, 0, EMBER)
		for q in D.LOG_GROUPS[c][1].size():
			var i: int = D.LOG_GROUPS[c][1][q]
			var on: bool = i == int(st.a)
			var b := button(("> " if on else "") + D.ACTIVITIES[i].name, x, 60 + q * 21, 190, func() -> void:
				st.a = float(i)
				recall(st)
				show_log(st), false, 19)
			if on:
				b.add_theme_stylebox_override("normal", box(Color("c8472c"), Color("ffc65a")))
	stepper("Minutos", 40, 190, st, "min", 5, 180, 5, func(v): return "%d min" % v, 30)
	stepper("Esfuerzo", 40, 213, st, "rpe", 1, 10, 1, func(v): return "%d de 10" % v)
	if not st.has("asked"):
		stepper("Cuándo", 40, 236, st, "day", 0, clampi(m.today() - int(m.d.start), 0, 7), 1, func(v): return day_name(int(v)))
	var hard := text("", 420, 218, 196, DIM)
	var est := text("", 40, 262, 560, DIM)
	if m.limited():
		text("Falta el visto bueno de tu médico: puedes anotarlo, pero no dará brasas ni mejoras. Si sentiste dolor en el pecho, mareo o falta de aire, pide ayuda médica hoy.", 40, 278, 560, Color("ffc65a"))
	else:
		text("Registra solo ejercicio hecho a propósito. Si al entrenar sientes dolor en el pecho, mareo o falta de aire, para y pide ayuda médica.", 40, 280, 560, DIM)
	tick = func(_d: float) -> void:
		var a: Dictionary = D.ACTIVITIES[int(st.a)]
		hard.text = RPE_TEXT[int(st.rpe)]
		est.text = "Ese día estabas enfermo o con mucho dolor: se anota, pero no da premio ni falta." if a.kind != "R" and Model.unwell(m.peek(m.today() - int(st.day))) else "Le hace bien a tu salud. Aquí cuenta como descanso: usa uno de los de la semana y no da brasas." if a.kind == "R" else ("Con menos de 10 minutos no cuenta como día entrenado." if st.min < 10 else "Cuenta como %s. Ahora te preguntaré las calorías." % {"F": "fuerza", "C": "cardio", "M": "lo que te falte, fuerza o cardio"}[a.kind])
	button("Volver", 30, 314, 90, hub)
	button("Continuar", 480, 314, 130, func() -> void:
		m.d.last_act = int(st.a)
		m.d.last_min = int(st.min)
		m.d.last_rpe = int(st.rpe)
		m.d.acts[str(int(st.a))] = {"min": st.min, "rpe": st.rpe}
		ask_kcal(st))

## Pregunta las calorías de la sesión. Lo pasivo se guarda sin preguntar.
func ask_kcal(st: Dictionary) -> void:
	var src: Dictionary = D.ACTIVITIES[int(st.a)]
	var ago := int(st.day)
	var commit := func(k: float) -> void:
		var snap: Dictionary = m.d.log.duplicate(true)
		var before: Dictionary = m.sim()
		show_result(st, m.add_session(src, st.min, st.rpe, k, ago), before, snap)
	if src.kind == "R":
		commit.call(0.0)
		return
	var guess := P.active_kcal(src.met, m.d.profile.kg, st.min, m.bmr())
	var top: float = m.kcal_top(src, st.min)
	clear("gym", guide())
	panel(50, 60, 460, 250)
	text("¿Cuántas calorías quemaste?", 66, 70, 0, EMBER, 2)
	text("%s, %s min (%s)" % [src.name, n1(st.min), day_name(ago)], 66, 102)
	var le := LineEdit.new()
	le.placeholder_text = "0"
	le.max_length = 7
	field(le)
	le.alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.add_child(le)
	le.position = Vector2(66, 124)
	le.size = Vector2(100, 24)
	text("kcal activas", 176, 130)
	var warn := text("Pon solo las de este entrenamiento, no el total del día: el total incluye lo pasivo y no vale.", 66, 156, 428, DIM)
	var sure := {"v": -1}
	var send := func() -> void:
		var raw := le.text.strip_edges().replace(",", ".")
		var v := roundi(raw.to_float()) if raw.is_valid_float() else 0
		if v <= 0:
			warn.text = "Escribe un número mayor que 0."
		elif v > guess * 1.5 and sure.v != v:
			sure.v = v
			warn.text = "Es bastante más de lo esperado (~%s). ¿Es solo de este entrenamiento y no el total del día? Si es correcto, pulsa Guardar otra vez%s." % [n1(guess), "; contará hasta %s" % n1(top) if v > top else ""]
		else:
			commit.call(float(v))
			return
		warn.add_theme_color_override("font_color", Color("ffc65a"))
	le.text_submitted.connect(func(_t: String) -> void: send.call())
	button("Guardar", 66, 204, 200, send)
	button("No lo sé: usar ~%s" % n1(guess), 276, 204, 218, commit.bind(0.0))
	text("Relojes y fórmulas pueden fallar un 30% o más, sobre todo en fuerza. No uses este número para decidir cuánto comer.", 66, 236, 428, DIM)
	button("Atrás", 66, 278, 90, func() -> void: show_log(st))
	le.grab_focus()

# ---------------------------------------------------------------- ring
func move_stats(k: String) -> String:
	return "+".join(D.MOVES[k].by.map(func(x): return D.STAT_SHORT[x]))

## Después del final, los combates mensuales vuelven al ring.
func place(i: int) -> String:
	return "ring" if int(m.d.won) >= 12 else "cap%d" % (i + 1)

func show_ring(focus := "") -> void:
	var s: Dictionary = m.sim()
	clear(place(m.current_rival()), [])
	title("El combate del mes")
	var i: int = m.current_rival()
	var r: Dictionary = S.CHAPTERS[i]
	var left: int = m.weeks_to_fight(s)
	text("Capítulo %d: %s" % [i + 1, r.title], 30, 54, 0, Color("ffc65a"))
	if left > 0:
		text("Próximo combate: cuando cumplas %d %s más." % [left, "semana" if left == 1 else "semanas"], 30, 74, 350)
	else:
		text("%s: todas sus estadísticas en %.1f" % [r.rival, m.rival(i, s).stats.poder], 30, 74)
		button("Pelear contra " + r.rival, 30, 94, 260, func() -> void: story(S.REMATCH_PRE if int(m.d.won) >= 12 else r.pre, r.sprite, func() -> void: start_fight(i), 0, place(i)), not s.can_fight)
	text("Si pierdes, podrás volver el próximo mes. Cada intento te enseña cómo pelea." if i == 11 else "Hay un solo combate al mes. Si pierdes, la historia sigue, pero %s se hace más fuerte." % sombra().to_lower(), 30, 126, 350, DIM)
	text("Tu historial", 30, 164, 0, EMBER)
	for c in 12:
		var done: bool = c < int(m.d.won)
		var win: bool = done and (c >= m.d.results.size() or m.d.results[c])
		text("%d. %s" % [c + 1, ("ganado" if win else "perdido") if done else "- - -"], 30 + c % 3 * 118, 182 + c / 3 * 18, 0, Color("9be08a") if win else (COLD if done else DIM))
	text("Tus estadísticas (media %.1f)" % m.average(s), 392, 50, 0, EMBER)
	for q in 4:
		text("%s %.1f" % [D.STAT_NAMES[D.STATS[q]], s.stats[D.STATS[q]]], 392 + q % 2 * 115, 65 + q / 2 * 14)
	text("Golpes: hasta 3, con tu daño", 392, 98, 0, EMBER)
	var known := ["jab", "directo"]
	for x in m.d.owned:
		if D.MOVES.has(x):
			known.append(x)
	known.sort_custom(func(x, y): return Fight.power(x, s.stats) > Fight.power(y, s.stats))
	for q in known.size():
		var k: String = known[q]
		var on: bool = k in m.d.equip
		var eq := button("%s %s: %d (%s)" % ["[X]" if on else "[  ]", D.MOVES[k].name, roundi(Fight.power(k, s.stats) * s.rhythm), move_stats(k)], 392, 114 + q * 25, 220, func() -> void:
			if on and m.d.equip.size() > 1:
				m.d.equip.erase(k)
			elif not on and m.d.equip.size() < 3:
				m.d.equip.append(k)
			save()
			show_ring(k), not on and m.d.equip.size() >= 3)
		if k == focus:
			eq.grab_focus()
	text("Las tres estrategias valen lo mismo. Deciden tus estadísticas y tus golpes. Repetir el mismo golpe falla más: conviene equipar tres.", 30, 264, 340, DIM)
	if s.out:
		text("Cerrado: la caldera está apagada.", 30, 318, 0, COLD)
	elif left == 0 and not s.can_fight:
		text("El rival espera. Ven un día que hayas entrenado (10 min o más).", 30, 318, 0, Color("ffc65a"))
	button("Volver", 520, 314, 90, hub)

func start_fight(i: int) -> void:
	var s: Dictionary = m.sim()
	if not s.can_fight or not m.rival_ready(s):
		show_ring()
		return
	var g = Fight.new()
	# Misma suerte si cierras el juego a mitad: no se repite el combate para sacar otra.
	g.setup(m.fighter(s), m.rival(i, s), int(m.d.start) * 100 + int(m.d.next_fight))
	var a := {"sprite": 0, "x": 250, "y": 300, "pose": "idle", "k": 3.0, "dx": 0.0}
	var b := {"sprite": S.CHAPTERS[i].sprite, "x": 390, "y": 300, "pose": "idle", "k": 3.0, "flip": true, "dx": 0.0}
	clear(place(i), [a, b])
	music("fight")
	var st := {"t": 0.8, "end": false}
	panel(170, 44, 300, 26, 0.8)
	panel(50, 312, 540, 46, 0.85)
	var msg := text("¡Pelea!", 120, 46, 400, Color("ffdf7a"), 2, HORIZONTAL_ALIGNMENT_CENTER)
	var bars := Control.new()
	bars.mouse_filter = MOUSE_FILTER_IGNORE
	bars.draw.connect(func() -> void:
		for j in 2:
			var c: Dictionary = g.f[j]
			var x := 10 + j * 330
			bars.draw_rect(Rect2(x, 8, 290, 34), Color(INK, 0.9))
			bars.draw_rect(Rect2(x + 4, 22, 282 * c.hp / c.maxhp, 9), Color("c8472c"))
			bars.draw_rect(Rect2(x + 4, 33, 282 * c.sta / c.maxsta, 5), Color("ffc65a")))
	ui.add_child(bars)
	text(g.f[0].name, 16, 8)
	text(g.f[1].name, 346, 8)
	var btn := {}
	var pick := func(k: String) -> void:
		g.f[0].strat = k
		for q in btn:
			btn[q].text = ("> %s <" if q == k else "%s") % Fight.STRAT[q].name
	var tips := {"presion": "Das más y recibes más", "tecnica": "Ritmo parejo", "defensa": "Das menos, recibes menos"}
	var n := 0
	for k in Fight.STRAT:
		btn[k] = button("", 60 + n * 180, 318, 160, pick.bind(k))
		text(tips[k], 60 + n * 180, 343, 160, PAPER, 1, HORIZONTAL_ALIGNMENT_CENTER)
		n += 1
	pick.call("tecnica")
	play("bell")
	tick = func(delta: float) -> void:
		a.dx = move_toward(a.dx, 0, delta * 90)
		b.dx = move_toward(b.dx, 0, delta * 90)
		st.t -= delta
		if st.t > 0.0:
			return
		if st.end:
			end_fight(i, g.winner == 0)
			return
		st.t = 0.55
		var ev: Dictionary = g.step()
		bars.queue_redraw()
		var who: Dictionary = [a, b][ev.who]
		var other: Dictionary = [b, a][ev.who]
		a.hold = ev.move != "" and ev.who == 0
		b.hold = ev.move != "" and ev.who == 1
		other.pose = "idle"
		who.pose = "guard"
		if ev.move == "":
			msg.text = g.f[ev.who].name + " toma aire"
		else:
			who.pose = D.MOVES[ev.move].pose
			who.dx = 24.0 if ev.who == 0 else -24.0
			other.pose = "hurt" if ev.hit else "guard"
			msg.text = D.MOVES[ev.move].name + ("  -%d" % int(ceil(ev.dmg)) if ev.hit else "  falla")
			play("hit" if ev.hit else "miss")
		if g.winner >= 0:
			[b, a][g.winner].pose = "ko"
			[a, b][g.winner].pose = "jack"
			msg.text = "¡Gana %s!" % g.f[g.winner].name
			play("bell")
			st.end = true
			st.t = 2.2

func end_fight(i: int, win: bool) -> void:
	var again: bool = int(m.d.won) >= 12
	m.finish_fight(win)
	if i == 11 and win and not again:
		m.d.ending = {"gym": gym, "road": E.road(m.sim().months)}
	# Se guarda pendiente: si cierras el juego en pleno diálogo, vuelve a salir.
	m.d.scene = {"i": i, "win": win, "again": again}
	save()
	after_fight()

func after_fight() -> void:
	var rec: Dictionary = m.d.scene
	var i := int(rec.i)
	var r: Dictionary = S.CHAPTERS[i]
	var where: String = "ring" if rec.again else "cap%d" % (i + 1)
	var done := func() -> void:
		m.d.scene = {}
		save()
		hub()
	if rec.again:
		story(S.REMATCH_WIN if rec.win else S.REMATCH_LOSE, r.sprite, done, 0, where)
	elif rec.win:
		if i == 11:
			# El Otro se queda atrás: el final se cuenta en tu calle.
			story(r.post.slice(0, 1), r.sprite, func() -> void: story(final_lines(), r.sprite, done), 0, where)
			return
		story(r.post, r.sprite, done, 0, where)
	elif i < 11:
		# La segunda línea trae la pista de la historia; la primera es de derrota.
		story([r.lose] + r.post.slice(1), r.sprite, done, 0, where)
	else:
		story(["EL OTRO: Todavía no.", "INÉS: Entonces, el próximo mes. Él gana cuando dejas de volver, no cuando pierdes."], 7, done, 0, where)

func final_lines() -> Array:
	var post: Array = S.CHAPTERS[11].post.slice(1)
	gym = int(m.d.ending.get("gym", gym))
	post.insert(post.size() - 1, m.d.ending.get("road", ""))
	post.insert(post.size() - 1, E.ENDINGS[gym])
	return post

func show_plan() -> void:
	clear("gym", [])
	title("Plan del año")
	var s: Dictionary = m.sim()
	var lv: Dictionary = m.level()
	text("Semana actual%s" % ("  ·  semana suave: meta al 70% para asimilar" if s.easy else ""), 30, 52, 0, EMBER)
	var col := {"F": Color("c8472c"), "C": Color("3f7fb5"), "R": Color("4a4458"), "X": Color("15121c")}
	for i in 7:
		var past: bool = i < s.marks.size()
		var k: String = s.marks[i] if past else (s.today if i == s.pos else lv.week[i])
		var x := 30 + i * 82
		var c := ColorRect.new()
		c.color = col[k] if past or i == s.pos else col[k].darkened(0.45)
		c.position = Vector2(x, 70)
		c.size = Vector2(78, 38)
		ui.add_child(c)
		text({"F": "Fuerza", "C": "Cardio", "R": "Descanso", "X": "Falta"}[k], x, 76, 78, PAPER, 1, HORIZONTAL_ALIGNMENT_CENTER)
		text("hecho" if past and k != "X" else ("HOY" if i == s.pos else ""), x, 91, 78, Color("ffdf7a"), 1, HORIZONTAL_ALIGNMENT_CENTER)
	text("Para cumplir la semana: fuerza %d/%d y cardio %d/%d. Puedes mover los días si hace falta." % [s.w.F, lv.F, s.w.C, lv.C], 30, 114, 580)
	text("El año: 12 capítulos de 4 semanas", 30, 140, 0, EMBER)
	for c in 12:
		var x := 30 + c % 3 * 196
		var y := 158 + c / 3 * 34
		var open: bool = c <= int(m.d.won)
		text("%d. %s" % [c + 1, S.CHAPTERS[c].title if open else "???"], x, y, 0, PAPER if open else DIM)
		for q in 4:
			var r := ColorRect.new()
			r.color = EMBER if c * 4 + q < s.weeks else Color("2a2432")
			r.position = Vector2(x + q * 24, y + 14)
			r.size = Vector2(21, 7)
			ui.add_child(r)
		if c < int(m.d.won):
			text("ganado" if c >= m.d.results.size() or m.d.results[c] else "perdido", x + 102, y + 11, 0, DIM)
	text("Cada semana necesita algo de fuerza y algo de cardio para abrir su página. Si te falta un día, avanza igual.", 30, 296, 580, DIM)
	button("Informe del mes", 370, 314, 140, show_report)
	button("Volver", 520, 314, 90, hub)

## Cierre del mes: qué hiciste, qué nota saca y cómo cambia el mundo.
func show_report() -> void:
	var s: Dictionary = m.sim()
	gym = s.gym
	clear("gym", [])
	panel(16, 12, 608, 336, 0.86)
	var cur: Dictionary = s.month
	if s.months.is_empty():
		text("Informe del mes", 30, 20, 0, EMBER, 2)
		text("Tu primer mes aún no se cierra. Cada 28 días el juego repasa cómo te fue, y el gimnasio, el barrio y tus rivales cambian con eso.", 30, 54, 570)
	else:
		var mo: Dictionary = s.months[-1]
		var g: Dictionary = E.GRADES[maxi(0, mo.grade)]
		text("Mes %d: %s" % [s.months.size(), g.name if mo.grade >= 0 else "PAUSA"], 30, 20, 0, Color(g.color) if mo.grade >= 0 else COLD, 2)
		text("Semanas cumplidas: %d de 4%s\nDías entrenados: %d\nFaltas: %d" % [mo.weeks, " (y %d casi)" % mo.near if mo.near > 0 else "", mo.trained, mo.miss], 30, 52)
		text("Noches de 7 h o más: %s\nCalorías: %s (%d%% de la meta)\nNota: %s" % ["%d de %d" % [mo.slept_ok, mo.slept] if mo.slept > 0 else "sin datos", n1(mo.kcal), int(100.0 * minf(1.0, mo.credit / maxf(1.0, mo.goal))), "%d de 100" % mo.score if mo.grade >= 0 else "sin evaluar"], 230, 52)
		text(Model.event_of(s.months, int(m.d.won)), 30, 100, 580, Color("ffdf7a"))
		text("Este mes: " + (("Para que la historia avance, cada semana necesita algo de fuerza y algo de cardio." if mo.weeks + mo.near == 0 and mo.trained >= 12 else (E.AFTER.next if mo.grade == 0 and int(m.d.won) >= 12 else g.next)) if mo.grade >= 0 else ("Te enfermaste %d veces este mes. Si se repite, coméntalo con un médico. El gimnasio sigue igual." % mo.spells if mo.spells >= 4 else "Todo sigue donde lo dejaste.")), 30, 168, 580)
	text("Tu camino", 30, 204, 0, EMBER)
	var from := maxi(0, s.months.size() - 12) # los doce últimos, también en el año 2
	for i in 12:
		var c := ColorRect.new()
		var known: bool = from + i < s.months.size()
		var gr: int = s.months[from + i].grade if known else -2
		c.color = Color(E.GRADES[gr].color) if gr >= 0 else (Color("6b6276") if known else Color("2a2432"))
		c.position = Vector2(110 + i * 26, 204)
		c.size = Vector2(22, 14)
		ui.add_child(c)
		if known:
			text(E.GRADES[gr].name[0] if gr >= 0 else "P", 110 + i * 26, 204, 22, INK if gr >= 0 else PAPER, 1, HORIZONTAL_ALIGNMENT_CENTER)
	text("F fuego, B brasa, H humo, C ceniza, P pausa", 430, 204, 190, DIM)
	text("Gimnasio", 30, 224, 0, EMBER)
	bar(110, 226, 150, 9, (s.level + 0.02) / 4.0, EMBER)
	text(E.GYM[s.gym], 270, 224)
	text(sombra(), 30, 242, 0, COLD)
	bar(110, 244, 150, 9, (s.threat + 0.04) / 0.24, COLD)
	text("terreno ganado", 270, 242, 0, DIM)
	text("Mes en curso: día %d de 28, %d %s, %d %s." % [cur.days, cur.weeks, "semana cumplida" if cur.weeks == 1 else "semanas cumplidas", cur.miss, "falta" if cur.miss == 1 else "faltas"], 30, 268, 580)
	text("La nota: 60 puntos por calorías frente a tu meta, 25 por no faltar y 15 por dormir. Es una regla de juego.", 30, 290, 580, DIM)
	button("Continuar", 500, 318, 110, hub)

func show_diary(c := -1) -> void:
	clear("gym", [])
	title("Cuaderno")
	var last := maxi(0, (int(m.d.pages) - 1) / 4)
	if c < 0:
		c = last
	if int(m.d.pages) == 0:
		text("Aún no hay páginas. La primera se escribe cuando cumplas tu primera semana.", 30, 60, 570)
	else:
		text("Capítulo %d: %s" % [c + 1, S.CHAPTERS[c].title], 30, 54, 0, Color("ffc65a"))
		var art := TextureRect.new()
		art.texture = BG["cap%d" % (c + 1)]
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		art.position = Vector2(464, 54)
		art.size = Vector2(146, 82)
		ui.add_child(art)
		for q in 4:
			if c * 4 + q < int(m.d.pages):
				text(S.CHAPTERS[c].pages[q], 30, 78 + q * 58, 420)
	button("Anterior", 30, 314, 90, show_diary.bind(c - 1), c <= 0)
	button("Siguiente", 128, 314, 90, show_diary.bind(c + 1), c >= last)
	if not m.d.ending.is_empty():
		button("Releer el final", 370, 314, 140, func() -> void: story(final_lines(), 7, show_diary))
	button("Volver", 520, 314, 90, hub)

# ---------------------------------------------------------------- resto
func show_shop(sure := "") -> void:
	clear("gym", [])
	title("Mejoras")
	var s: Dictionary = m.sim()
	text("Brasas: %s" % n1(s.embers), 480, 26, 0, Color("ffc65a"))
	for i in D.SHOP.size():
		var it: Dictionary = D.SHOP[i]
		var y := 54 + i % 6 * 43
		var x := 30 + i / 6 * 300
		var own: bool = it.id in m.d.owned
		text(it.name, x, y)
		text("Tu daño: %d. Usa %s." % [roundi(Fight.power(it.id, s.stats)), move_stats(it.id)] if it.get("move", false) else it.desc, x, y + 14, 0, DIM)
		var buy := button("Comprado" if own else ("¿Comprar?" if sure == it.id else n1(m.price(it))), x + 202, y, 76, func() -> void:
			if sure != it.id: # comprar no se deshace: pide un segundo clic
				show_shop(it.id)
				return
			if m.buy(it):
				play("ok")
				save()
			show_shop(), own or s.embers < m.price(it))
		if sure == it.id:
			buy.grab_focus()
	text("1 brasa = 1 kcal de entrenamiento, hasta el 150% de la meta. Alternar da 20% más.", 30, 320, 0, DIM)
	button("Volver", 520, 314, 90, hub)

func show_state() -> void:
	clear("gym", [])
	title("Estado")
	var s: Dictionary = m.sim()
	var f: Dictionary = m.fatigue()
	var w: Dictionary = m.who_week()
	var top := 15.0
	for k in s.stats:
		top = maxf(top, s.stats[k])
	for i in 4:
		var k: String = D.STATS[i]
		text(D.STAT_NAMES[k], 30, 54 + i * 18)
		bar(110, 56 + i * 18, 130, 9, s.stats[k] / top, EMBER)
		text("%.1f" % s.stats[k], 248, 54 + i * 18)
		var z: String = D.ZONES[i]
		text("Fatiga " + z, 320, 54 + i * 18)
		bar(430, 56 + i * 18, 130, 9, f[z], COLD)
		text("%d%%" % int(f[z] * 100), 568, 54 + i * 18)
	text("Gasto en reposo: ~%s kcal al día" % n1(m.bmr()), 30, 136)
	text("Meta de hoy: %s kcal activas, %d días por semana" % [n1(s.goal), m.level().days], 30, 152)
	text("Últimos 7 días: %d de 150 min de cardio moderado, fuerza %d de 2 días (guía OMS)" % [int(w.min), w.strength], 30, 168, 0, Color("9be08a") if w.min >= 150 and w.strength >= 2 else PAPER)
	text("Entrenaste %d días. Faltaste %d (%d en las últimas 4 semanas)." % [s.trained, s.misses, s.recent], 30, 184)
	var st := {"kg": m.d.profile.kg, "level": float(m.d.profile.level), "vol": float(m.d.vol)}
	stepper("Peso", 30, 212, st, "kg", 35, 250, 1, func(v): return "%d kg" % v, 10)
	stepper("Nivel", 30, 238, st, "level", 0, 2, 1, func(v): return D.LEVELS[int(v)].name)
	stepper("Música (M: silencio)", 30, 264, st, "vol", 0, 10, 1, func(v): return "%d de 10" % v if v > 0 else "Apagada")
	tick = func(_d: float) -> void:
		if st.vol != st.get("seen", float(m.d.vol)):
			set_volume(int(st.vol))
			save()
		st.seen = st.vol
	var leave := func(to: Callable) -> void: # ningún botón pierde lo que cambiaste
		if int(st.level) != int(m.d.profile.level):
			show_level(int(st.level), st.kg, to)
			return
		if st.kg != m.d.profile.kg:
			if change_plan(int(st.level), st.kg):
				return
		to.call()
	button("Mi cuerpo", 420, 254, 150, leave.bind(show_body))
	button("Guardar cambios", 420, 224, 150, leave.bind(show_state))
	if int(m.d.profile.level) != int(m.plan_at(m.today()).level):
		text("El nivel nuevo rige desde mañana.", 420, 206, 0, Color("ffc65a"))
	if m.limited():
		button("Mi médico me dio el visto bueno para entrenar", 30, 294, 330, func() -> void:
			clear("gym", [])
			title("Visto bueno médico")
			text("¿Un médico te valoró después de lo que marcaste y te dijo que puedes entrenar? Sentirte bien no es lo mismo.", 30, 60, 570)
			text("Al volver, la meta baja unos días y no hay faltas.", 30, 96, 570, DIM)
			button("Sí, me lo confirmó", 30, 130, 180, func() -> void:
				m.set_limited(false)
				save()
				hub())
			button("Todavía no", 220, 130, 180, show_state))
	else:
		button("Mi salud cambió", 30, 294, 180, leave.bind(func() -> void: show_screening({}, {}, true)))
	text("F11: pantalla completa", 420, 290, 0, DIM)
	button("Corregir mis datos", 370, 314, 140, leave.bind(func() -> void: show_profile({}, true)))
	button("Volver", 520, 314, 90, leave.bind(hub))

## Guarda nivel y peso. Un peso que pasa a ser bajo pide lo mismo que al empezar: visto bueno médico.
func change_plan(lv: int, kg: float) -> bool:
	var was: float = P.bmi(m.d.profile.kg, m.d.profile.cm)
	# Bajar más de 1% por semana, sostenido, merece una consulta.
	var fast: bool = kg < m.plan_at(m.today() - 28).kg * 0.96
	var less: bool = kg < m.d.profile.kg
	m.set_plan(lv, kg)
	if low_weight(was, kg, less):
		return true
	save()
	if fast and less:
		story(["Tu peso bajó rápido este mes. Puede ser solo agua, pero si no lo buscabas, comes muy poco o te sientes débil, coméntalo con un médico. Aquí bajar de peso no da ningún premio."], -1, hub)
		return true
	return false

## Avisa al pasar a peso bajo y, después, cada vez que siga bajando.
func low_weight(was: float, kg: float, less := false) -> bool:
	var low: bool = P.bmi(kg, m.d.profile.cm) < 18.5 and (was >= 18.5 or less)
	if low:
		m.set_limited(true)
		m.d.hide_body = true
		save()
		story(["Tu peso es bajo para tu estatura. Habla con un médico antes de seguir entrenando. Mientras tanto no hay meta ni faltas. Cuando te dé su visto bueno, márcalo en Estado."], -1, hub)
	return low

## Antes de cambiar de nivel, qué implica.
func show_level(lv: int, kg: float, to: Callable) -> void:
	var a: Dictionary = D.LEVELS[int(m.d.profile.level)]
	var b: Dictionary = D.LEVELS[lv]
	var up: bool = lv > int(m.d.profile.level)
	clear("gym", [])
	title("¿Cambiar de nivel?")
	text("De %s a %s: de %d días de %d min a %d días de %d min por semana, a buen ritmo. A ritmo suave hacen falta más minutos." % [a.name, b.name, a.days, a.min, b.days, b.min], 30, 60, 570)
	text("Es un salto grande para tu cuerpo. Conviene después de varias semanas cumplidas sin dolor ni agotamiento. Puedes volver cuando quieras y recuperas tu meta." if up else "Tu meta baja y tus mejoras se miden con el nivel nuevo. No pierdes historia, brasas ni estadísticas.", 30, 100, 570, Color("ffc65a") if up else PAPER)
	button("Sí, cambiar", 30, 150, 180, func() -> void:
		if not change_plan(lv, kg):
			to.call())
	button("Volver", 520, 314, 90, show_state)

func look_name(s: Dictionary) -> String:
	return D.FAT[s.look_fat].name + D.MUSCLE[s.look_muscle].name

func signed(v: float) -> String:
	var r := snappedf(v, 0.5)
	return "menos de medio kilo" if absf(v) < 0.5 else ("+" if r > 0.0 else "") + "%.1f kg" % r

## No mostrar figuras de grasa o peso cuando podrían hacer daño.
func private_body() -> bool:
	return m.d.hide_body or P.bmi(m.d.profile.kg, m.d.profile.cm) < 20.0

func show_body() -> void:
	var s: Dictionary = m.sim()
	if private_body():
		clear("gym", [])
		title("Mi cuerpo")
		text("Tu avance se mide aquí en fuerza, constancia y descanso, no en kilos.", 30, 60, 570, EMBER)
		text("Si tu peso es bajo o la comida te preocupa, coméntalo con un médico. No comas menos ni entrenes para compensar lo que comes.", 30, 90, 570)
		button("Volver", 520, 314, 90, show_state)
		return
	clear("gym", [{"sprite": 0, "x": 548, "y": 290, "pose": "idle", "k": 3.0}])
	panel(16, 12, 440, 336)
	text("Mi cuerpo", 30, 20, 0, EMBER, 2)
	text("Tu personaje: " + look_name(s), 30, 50, 0, Color("ffc65a"))
	text("Grasa", 30, 72)
	bar(100, 74, 170, 9, s.fat_part, EMBER)
	text("Músculo", 30, 90)
	bar(100, 92, 170, 9, s.muscle_part, Color("9be08a"))
	text("Avance del año", 282, 81, 0, DIM)
	text("Estimación para ti, si comes como siempre:", 30, 114, 0, EMBER)
	var fat0: float = s.kg0 * s.pct0 / 100.0
	var now_kg: float = s.kg0 + s.fat_seen + s.muscle
	var pct: float = clampf((fat0 + s.fat_seen) / now_kg * 100.0, 3.0, 60.0)
	if m.d.plans.any(func(x): return not is_equal_approx(x.kg, s.kg0)):
		# Lo que dice la báscula no es solo grasa: no se reparte.
		text("Peso: %s (grasa, agua y músculo juntos)" % signed(m.d.profile.kg - s.kg0), 30, 132)
		text("Una báscula no distingue qué parte es grasa.", 30, 148, 416)
	else:
		text("Grasa: %s     Masa magra: %s" % [signed(s.fat_seen), signed(s.muscle)], 30, 132)
		text("Grasa corporal: ~%d%% al empezar, ~%d%% ahora (puede fallar 4 puntos o más)" % [int(round(s.pct0)), int(round(pct))], 30, 148, 416)
	text("La masa magra sale de estudios en hombres jóvenes: en otras personas es menos seguro. Si actualizas tu peso en Estado, verás el cambio total.", 30, 172, 410)
	text("El dibujo exagera el cambio y sigue tu entrenamiento, no la báscula. El ejercicio solo cambia el cuerpo despacio: la comida pesa mucho y el juego no la conoce.", 30, 208, 410, DIM)
	text("Fuentes", 30, 256, 0, EMBER)
	for i in D.BODY_SOURCES.size():
		var x: Array = D.BODY_SOURCES[i]
		button(x[0], 30 + i % 2 * 150, 272 + i / 2 * 27, 144, func() -> void: OS.shell_open(x[1]))
	button("Volver", 356, 314, 90, show_state)

func show_science() -> void:
	clear("gym", [])
	title("La ciencia detrás")
	for i in D.SCIENCE.size():
		var x: Array = D.SCIENCE[i]
		var y := 50 + i * 36
		button(x[0], 30, y, 140, func() -> void: OS.shell_open(x[2]))
		text(x[1], 180, y - 1, 432)
	text("Pulsa un tema para abrir su fuente. Fuego, ritmo, bonos y semanas suaves son reglas de juego, no medicina.", 30, 312, 470, DIM)
	button("Volver", 520, 314, 90, hub)

# ---------------------------------------------------------------- fechas y ausencias
## La fecha retrocedió o saltó más de 60 días: se pregunta antes de escribir nada.
func show_clock() -> void:
	clear("gym", [])
	title("¿Es correcta la fecha?")
	var t: Dictionary = Time.get_date_dict_from_unix_time(m.today() * 86400)
	var by: int = m.today() - int(m.d.last_day)
	text("Tu PC dice que hoy es %d/%d/%d. La última vez que abriste el juego fue %d días %s." % [t.day, t.month, t.year, absi(by), "antes" if by > 0 else "después, según el reloj de entonces"], 30, 60, 570)
	text("Si algo no cuadra, tu partida no se toca hasta que elijas.", 30, 96, 570, DIM)
	if by > 0:
		button("Sí, pasó todo ese tiempo", 30, 130, 260, func() -> void:
			m.d.last_day = m.today()
			save()
			hub())
	else:
		var lost: int = m.future_sessions()
		button("Solo se adelantó un tiempo: dejar mi diario como está", 30, 130, 390, func() -> void:
			m.trim_future()
			save()
			hub())
		text("Elige la primera si el reloj falló hace poco: borra lo anotado con fecha futura%s." % (" (entrenamientos: %d)" % lost if lost > 0 else ""), 30, 222, 570, DIM)
	button("Siempre estuvo mal: mover todo mi diario hasta hoy", 30, 160, 390, func() -> void:
		m.shift_days(by)
		save()
		hub())
	button("La de hoy está mal: salir y corregir el reloj", 30, 190, 390, func() -> void: get_tree().quit())

func show_gap(gap: Array) -> void:
	clear("gym", guide())
	panel(50, 60, 460, 224)
	text("Qué gusto verte", 66, 70, 0, EMBER, 2)
	var t: Dictionary = Time.get_date_dict_from_unix_time(m.today() * 86400)
	text("Hay %d días en blanco. ¿Estuviste enfermo o lesionado todo ese tiempo?" % gap.size(), 66, 102, 428)
	text("La enfermedad nunca cuenta como falta, aunque la declares tarde.", 66, 132, 428, DIM)
	var mark := func(k: String, days: Array) -> void:
		for x in days:
			m.entry(int(x))[k] = true
		save()
	button("Sí, estuve mal", 66, 164, 200, show_recover.bind(gap))
	button("No, fue otra cosa", 276, 164, 218, func() -> void:
		mark.call("asked", gap)
		hub())
	button("Entrené en la última semana", 66, 196, 200, func() -> void:
		mark.call("asked", gap.slice(0, gap.size() - 7))
		hub())
	button("La fecha está mal: salir", 276, 196, 218, func() -> void: get_tree().quit())
	text("Tu PC dice que hoy es %d/%d/%d. Si no es así, sal y corrige el reloj antes de contestar." % [t.day, t.month, t.year], 66, 232, 428, DIM)

# ---------------------------------------------------------------- Mural del año
const BRICK := {"F": "c8472c", "C": "3f7fb5", "R": "ffc65a", "P": "a89fb0", "X": "3a3344", "H": "3a3344", "-": "221d2a"}
## Marca de cada ladrillo, para no depender solo del color.
const NOTCH := {"F": [[2, 2, 2, 6], [6, 2, 2, 6], [2, 4, 6, 2]], "C": [[2, 6, 2, 2], [4, 4, 2, 2], [6, 2, 2, 2]], "R": [[3, 3, 4, 4]], "P": [[4, 2, 2, 6], [2, 4, 6, 2]]}

func brick(c: Control, p: Vector2, k: String) -> void:
	c.draw_rect(Rect2(p, Vector2(10, 10)), Color(BRICK[k]))
	for q in NOTCH.get(k, []):
		c.draw_rect(Rect2(p + Vector2(q[0], q[1]), Vector2(q[2], q[3])), INK if k in ["R", "P"] else PAPER)

## Cada día registrado pone un ladrillo; descansar también construye.
func show_mural(sel := -1) -> void:
	var s: Dictionary = m.sim()
	var days: Array = s.days
	var now_i := days.size() - 1
	sel = now_i if sel < 0 else clampi(sel, 0, now_i)
	var year := sel / 364
	clear("gym", [])
	title("Mural del año" if year == 0 else "Mural, año %d" % (year + 1))
	text("Cada día cuidado es un ladrillo. Descansar también construye.", 30, 48, 0, DIM)
	for c in 13:
		text(str(year * 13 + c + 1), 34 + c * 44, 66, 43, Color("ffc65a") if c == sel % 364 / 28 else DIM, 1, HORIZONTAL_ALIGNMENT_CENTER)
	var wall := Control.new()
	wall.position = Vector2(34, 82)
	wall.size = Vector2(572, 78)
	wall.draw.connect(func() -> void:
		for i in 364:
			var at := year * 364 + i
			var p := Vector2(i / 7 * 11, i % 7 * 11)
			brick(wall, p, days[at] if at <= now_i else "-")
			if at == sel:
				wall.draw_rect(Rect2(p - Vector2(1, 1), Vector2(12, 12)), PAPER, false, 1.0)
		var n := 0
		for k in ["F", "C", "R", "P", "X"]:
			brick(wall, Vector2([0, 90, 174, 278, 390][n], 86), k)
			n += 1)
	wall.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			var at := year * 364 + int(e.position.x / 11) * 7 + int(e.position.y / 11)
			if e.position.y < 77 and at <= now_i:
				show_mural(at))
	ui.add_child(wall)
	for q in [["Fuerza", 48], ["Cardio", 138], ["Descanso", 222], ["Salud", 326], ["Sin ladrillo", 438]]:
		text(q[0], q[1], 167)
	panel(30, 190, 284, 116)
	var day: int = int(m.d.start) + sel
	var ago: int = m.today() - day
	var t: Dictionary = Time.get_date_dict_from_unix_time(day * 86400)
	text("%s %d/%d/%d" % [["Domingo", "Lunes", "Martes", "Miércoles", "Jueves", "Viernes", "Sábado"][t.weekday], t.day, t.month, t.year], 40, 196, 0, EMBER)
	text(day_text(day, days[sel]), 40, 213, 264)
	if ago <= 7:
		button("Corregir este día", 40, 276, 150, show_fix.bind(day), int(m.d.ill_from) >= 0)
	panel(322, 190, 288, 116)
	text("Tu muro hasta hoy", 332, 196, 0, EMBER)
	text("%d días entrenados\n%d descansos que también cuentan\n%d días cuidando tu salud\n%s" % [days.count("F") + days.count("C"), days.count("R"), days.count("P"), "Volviste %d %s después de una pausa" % [s.comebacks, "vez" if s.comebacks == 1 else "veces"] if s.comebacks > 0 else ""], 332, 213, 268)
	button("Día anterior", 30, 314, 104, show_mural.bind(maxi(0, sel - 1)), sel == 0)
	button("Día siguiente", 140, 314, 104, show_mural.bind(sel + 1), sel >= now_i)
	button("Guardar imagen", 370, 314, 140, save_mural.bind(days, sel))
	button("Volver", 520, 314, 90, hub)

func day_text(day: int, k: String) -> String:
	var e: Dictionary = m.peek(day)
	var out := []
	for x in e.get("sessions", []).slice(0, 2):
		out.append("%s, %s min%s" % [x.name, n1(x.min), "" if x.get("rest", false) or x.get("lim", false) else ", %s kcal" % n1(x.kcal)])
	if e.get("sessions", []).size() > 2:
		out.append("y %d más" % (e.sessions.size() - 2))
	if out.is_empty():
		out.append({"R": "Descanso. También construye.", "P": "Cuidaste tu salud.", "X": "Sin registro ese día.", "H": "Hoy sigue en blanco."}.get(k, ""))
	if e.get("sleep", 0.0) > 0.0:
		out.append("Dormiste %s" % ("menos de 5 h" if e.sleep < 5.0 else ("más de 8 h" if e.sleep > 8.0 else "unas %s h" % n1(floorf(e.sleep)))))
	return "\n".join(out)

## Imagen solo con los ladrillos: sin nombre, peso ni calorías.
func save_mural(days: Array, sel: int) -> void:
	var k := 3
	var img := Image.create((52 * 11 + 21) * k, (7 * 11 + 21) * k, false, Image.FORMAT_RGB8)
	img.fill(INK)
	var year := sel / 364
	for i in 364:
		var at := year * 364 + i
		var c: String = days[at] if at < days.size() else "-"
		var p := Vector2i(10 + i / 7 * 11, 10 + i % 7 * 11)
		img.fill_rect(Rect2i(p * k, Vector2i(10, 10) * k), Color(BRICK[c]))
		for q in NOTCH.get(c, []):
			img.fill_rect(Rect2i((p + Vector2i(q[0], q[1])) * k, Vector2i(q[2], q[3]) * k), INK if c in ["R", "P"] else PAPER)
	var dir := pictures if pictures != "" else OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	var file := dir + "/La Caldera - mural %s.png" % Time.get_datetime_string_from_unix_time(int(m.now())).replace(":", "-").replace("T", " ")
	var good := img.save_png(file) == OK
	play("ok" if good else "miss")
	clear("gym", [])
	title("Mural guardado" if good else "No se pudo guardar")
	text(("Quedó en tu PC, sin tu nombre, peso ni calorías:\n" + file) if good else "Revisa el espacio y los permisos de tu carpeta Imágenes.", 30, 60, 570)
	button("Volver", 520, 314, 90, show_mural.bind(sel))

func show_fix(day: int, warn := "") -> void:
	var ago: int = m.today() - day
	var e: Dictionary = m.peek(day)
	clear("gym", [])
	title("Corregir %s" % day_name(ago))
	text("Quita lo que anotaste mal o agrega lo que faltó.", 30, 50, 0, DIM)
	var y := 74
	var cut := func(what: String, i := 0) -> void:
		var good: bool = m.undo_entry(day, what, i)
		save()
		show_fix(day, "" if good else "No se puede quitar: ya gastaste esas brasas en una mejora.")
	var ss: Array = e.get("sessions", [])
	for i in mini(6, ss.size()):
		text("%s, %s min, %s kcal" % [ss[i].name, n1(ss[i].min), n1(ss[i].kcal)], 40, y + 4)
		button("Quitar", 420, y, 90, cut.bind("session", i), false, 20)
		y += 24
	for q in [["rest", "Descanso"], ["ill", "Enfermo o con dolor"], ["asked", "No entrené"]]:
		if e.get(q[0], false) and not (q[0] == "rest" and ss.any(func(x): return x.get("rest", false))):
			text("Marcado: " + q[1], 40, y + 4)
			button("Quitar", 420, y, 90, cut.bind(q[0]), false, 20)
			y += 24
	if e.has("sleep"):
		text("Sueño: %s. Molestia: %d de 10." % ["sin anotar" if e.sleep <= 0.0 else "unas %s h" % str(e.sleep).replace(".0", ""), int(e.get("sore", 0.0))], 40, 244, 0, DIM)
	if y == 74:
		text("Ese día no tiene nada anotado.", 40, y + 4)
	text(warn, 30, 262, 570, Color("ff7a6a"))
	button("Agregar entrenamiento", 30, 314, 170, func() -> void: show_log(new_log(ago, true)))
	button("Sueño y molestias", 210, 314, 150, func() -> void: show_check_in({"sleep": e.get("sleep", 0.0), "sore": e.get("sore", 0.0)}, ago))
	button("Volver", 520, 314, 90, show_mural.bind(day - int(m.d.start)))

# ---------------------------------------------------------------- La calle
## Al entrenar: ¿a quién le llega hoy el calor?
func show_warm(day: int) -> void:
	clear("street", [])
	title("¿A quién le llega tu calor?")
	var h: Dictionary = m.heat().by
	var ago: int = m.today() - day
	text("Entrenaste %s. Elige una ventana de la calle. Cada 3 calores, esa puerta se abre un día de descanso." % day_name(ago), 30, 48, 580, DIM)
	var y := 82
	for x in m.cold_ones():
		text(x.name, 40, y + 4)
		dots(230, y + 5, h.get(x.id, 0) % 3)
		text("visitas: %d de 8" % m.scenes_read(x.id) if m.scenes_ready(x.id) == 0 else "te espera", 290, y + 4, 0, DIM if m.scenes_ready(x.id) == 0 else Color("9be08a"))
		button("Calentar", 480, y, 110, func() -> void:
			m.entry(day).calor = x.id
			save()
			play("ok")
			hub(), false, 20)
		y += 27
	button("Decidir luego", 30, 314, 120, func() -> void:
		later = true
		hub())

func dots(x: float, y: float, n: int) -> void:
	for i in 3:
		var c := ColorRect.new()
		c.color = EMBER if i < n else Color("2a2432")
		c.position = Vector2(x + i * 15, y)
		c.size = Vector2(12, 9)
		ui.add_child(c)

func show_street() -> void:
	clear("street", [])
	title("La calle")
	var h: Dictionary = m.heat().by
	var open: bool = m.can_visit()
	text("Entrenar calienta ventanas. Descansar abre puertas. Aquí nada se enfría si faltas." if open else ("Hoy entrenaste: las visitas son para los días de descanso. Nadie se va." if m.trained(m.peek(m.today())) else "Ya hiciste dos visitas hoy. Mañana siguen aquí."), 30, 48, 580, DIM)
	var y := 72
	for x in C.PEOPLE:
		if not m.arrived(x):
			continue
		var heat: int = h.get(x.id, 0)
		var seen: int = m.scenes_read(x.id)
		text(x.name, 40, y + 4)
		if heat < 24:
			dots(222, y + 5, heat % 3)
		text("%d de 8" % seen, 274, y + 4, 0, DIM)
		if seen > 0:
			button("Releer", 330, y, 80, reread.bind(x), false, 20)
		if seen >= 8 and not m.d.calle.final.has(x.id):
			button("Responder", 420, y, 170, answer.bind(x), false, 20)
		elif m.scenes_ready(x.id) > 0:
			button("Visitar", 420, y, 170, visit.bind(x), not open, 20)
		elif seen >= 8:
			text("Su historia ya es tuya", 424, y + 4, 0, Color("9be08a"))
		y += 28
	if m.cold_ones().size() < C.PEOPLE.size() and C.PEOPLE.any(func(x): return not m.arrived(x)):
		text("Con las semanas llegará más gente.", 30, 318, 0, DIM)
	button("Volver", 520, 314, 90, hub)

func visit(x: Dictionary) -> void:
	var n: int = m.scenes_read(x.id)
	m.visit(x.id)
	save()
	play("ok")
	var lines := [x.scenes[n]]
	if n == 3:
		lines.append("Ahora en el gimnasio hay %s." % x.thing)
	story(lines, -1, answer.bind(x) if n == 7 else show_street)

func answer(x: Dictionary) -> void:
	clear("street", [])
	panel(40, 20, 560, 120)
	text(x.scenes[7], 56, 32, 528)
	text("Lo que respondas queda para siempre.", 56, 76, 528, DIM)
	for i in 2:
		button(x.opts[i], 56 + i * 268, 102, 258, func() -> void:
			m.d.calle.final[x.id] = i
			save()
			story([x.ends[i]], -1, show_street))

func reread(x: Dictionary) -> void:
	var lines: Array = x.scenes.slice(0, m.scenes_read(x.id))
	if m.d.calle.final.has(x.id):
		lines.append(x.ends[int(m.d.calle.final[x.id])])
	story(lines, -1, show_street)

## Lo que los vecinos dejaron en el gimnasio (con su escena 4).
func _draw_gifts() -> void:
	var wood := Color("8a5a3a")
	if m.scenes_read("vecina") >= 4: # silla
		px(80, 102, 2, 21, wood)
		px(80, 104, 9, 2, wood)
		px(80, 112, 11, 2, wood)
		px(89, 112, 2, 10, wood)
	if m.scenes_read("panadero") >= 4: # canasta sobre el banco
		px(240, 107, 12, 5, Color("b8864a"))
		for i in 3:
			px(241 + i * 4, 104, 3, 3, Color("e0b36a"))
	if m.scenes_read("cartera") >= 4: # buzón
		px(296, 62, 14, 11, Color("c8472c"))
		px(299, 65, 8, 1, INK)
	if m.scenes_read("anselmo") >= 4: # tablero
		px(290, 108, 20, 2, wood)
		px(293, 110, 2, 13, wood)
		px(305, 110, 2, 13, wood)
		for i in 7:
			px(293 + i * 2, 106, 2, 2, PAPER if i % 2 else INK)
		px(296, 103, 2, 3, PAPER)
		px(302, 103, 2, 3, INK)
	if m.scenes_read("beto") >= 4: # guitarra
		px(222, 90, 2, 18, Color("5a3a28"))
		px(219, 106, 8, 7, Color("c98a4a"))
		px(218, 112, 10, 9, Color("c98a4a"))
		px(221, 110, 4, 4, INK)
	if m.scenes_read("abril") >= 4: # dibujo con marco
		px(120, 88, 18, 14, Color("ffc65a"))
		px(121, 89, 16, 12, PAPER)
		px(125, 91, 8, 8, Color("8f869b"))
		px(127, 95, 4, 3, EMBER)
	if m.scenes_read("osvaldo") >= 4: # lámpara
		px(102, 0, 1, 26, INK)
		px(98, 26, 9, 4, Color("6e4a30"))
		px(100, 30, 5, 3, Color("ffdf7a"))
		px(94, 33, 17, 8, Color(1.0, 0.85, 0.45, 0.12))
	if m.scenes_read("rosa") >= 4: # toallas
		px(290, 92, 20, 2, wood)
		for i in 3:
			px(291 + i * 6, 86 + i % 2, 5, 6 - i % 2, [PAPER, COLD, Color("e8a0a0")][i])

# ---------------------------------------------------------------- Mi plan B
## Se ofrece una vez al empezar; luego, tras una falta (una vez por semana) o cada 4 semanas.
func plan_b_due(s: Dictionary) -> bool:
	var b: Dictionary = m.d.planb
	if b.is_empty():
		return m.today() > int(m.d.start)
	if b.get("then", "") == "":
		return false # dijo que no: no se insiste
	return m.today() - int(b.day) >= 28 or (s.miss > 0 and m.today() - int(b.day) >= 7)

func show_plan_b(asked := false) -> void:
	var b: Dictionary = m.d.planb
	var had: bool = b.get("then", "") != ""
	var st := {"cue": b.get("cue", ""), "snag": b.get("snag", ""), "then": b.get("then", "")}
	clear("gym", guide())
	panel(30, 50, 500, 256)
	text("Mi plan B", 46, 58, 0, EMBER, 2)
	text(("¿Algo se cruzó? ¿Este plan te sigue sirviendo, o lo cambiamos?" if had else "Los días complicados llegan. Escribe ahora, con calma, qué harás. Son tus palabras: el juego solo te las recuerda si faltas."), 46, 86, 468)
	var y := 122
	for q in [["cue", "Suelo entrenar cuando...", "por ejemplo: salgo del trabajo"], ["snag", "Lo que más se cruza es...", "por ejemplo: llego sin ganas"], ["then", "Si pasa, entonces...", "lo que tú decidas"]]:
		text(q[1], 46, y + 4)
		var le := LineEdit.new()
		le.text = st[q[0]]
		le.max_length = 48
		le.placeholder_text = q[2]
		field(le)
		le.text_changed.connect(func(_t: String) -> void: st[q[0]] = le.text)
		ui.add_child(le)
		le.position = Vector2(216, y)
		le.size = Vector2(300, 22)
		y += 32
	text("Se guarda solo en este PC. No da premios ni quita nada.", 46, y + 4, 468, DIM)
	var keep := func(x: Dictionary) -> void:
		x.day = m.today()
		m.d.planb = x
		save()
		hub()
	button("Guardar", 46, 268, 140, func() -> void:
		for k in st:
			st[k] = st[k].strip_edges()
		keep.call(st))
	if asked:
		button("Me sigue sirviendo" if had else "No, gracias", 196, 268, 160, keep.bind({"cue": b.get("cue", ""), "snag": b.get("snag", ""), "then": b.get("then", "")}))
	else:
		button("Volver", 424, 268, 90, hub)
