extends RefCounted
const D := preload("res://scripts/data.gd")
## Las tres valen lo mismo: lo que ganas pegando lo pagas recibiendo. Solo cambia el ritmo.
## Deciden las estadísticas y los golpes equipados.
const STRAT := {
	"presion": {"name": "Presión", "dmg": 1.15, "take": 1.15},
	"tecnica": {"name": "Técnica", "dmg": 1.0, "take": 1.0},
	"defensa": {"name": "Defensa", "dmg": 1.0 / 1.15, "take": 1.0 / 1.15},
}
const COST := 9.0 # cansancio por golpe, igual para todos
const AIM := 0.7
const GRIT := 0.006 # temple: aguantar mejor los golpes que un rival con menos temple
const STALE := 0.16 # repetir el golpe anterior se ve venir: por eso conviene equipar tres

## Daño de un golpe con estas estadísticas. Los imprecisos pegan más fuerte en proporción.
static func power(move: String, stats: Dictionary) -> float:
	var m: Dictionary = D.MOVES[move]
	var v := 0.0
	for k in m.by:
		v += stats[k] / m.by.size()
	return (m.base + m.up * v) * AIM / (AIM + m.acc)

var f := []
var turn := 0
var winner := -1
var rng := RandomNumberGenerator.new()

func setup(a: Dictionary, b: Dictionary, seed_value := -1) -> void:
	if seed_value >= 0:
		rng.seed = seed_value
	for x in [a, b]:
		var c: Dictionary = x.duplicate(true)
		c.maxhp = (60.0 + c.stats.resistencia * 3.0 + c.stats.poder * 2.0) * c.hp
		c.maxsta = (45.0 + c.stats.resistencia * 3.0) * (1.0 + c.cheer)
		c.hp = c.maxhp
		c.sta = c.maxsta
		f.append(c)

func step() -> Dictionary:
	turn += 1
	for c in f:
		c.sta = minf(c.maxsta, c.sta + (1.5 + c.stats.temple * 0.12))
	# La velocidad ayuda, pero no decide sola: también se gana con poder, fondo o temple.
	var va: float = f[0].stats.velocidad + 40.0
	var vb: float = f[1].stats.velocidad + 40.0
	var i := 0 if rng.randf() < va / (va + vb) else 1
	var a: Dictionary = f[i]
	var b: Dictionary = f[1 - i]
	var sa: Dictionary = STRAT[a.strat]
	var can := []
	for m in a.moves:
		if COST <= a.sta:
			can.append(m)
	var ev := {"who": i, "move": "", "hit": false, "dmg": 0.0}
	if can.is_empty():
		a.sta = minf(a.maxsta, a.sta + a.maxsta * 0.2)
	else:
		ev.move = can[rng.randi() % can.size()]
		var m: Dictionary = D.MOVES[ev.move]
		a.sta -= COST
		ev.hit = rng.randf() < clampf(AIM + a.aim + m.acc + clampf((a.stats.velocidad - b.stats.velocidad) * 0.004, -0.06, 0.06) - (STALE if a.get("prev", "") == ev.move else 0.0), 0.25, 0.95)
		a.prev = ev.move
		if ev.hit:
			ev.dmg = power(ev.move, a.stats) * a.mult * sa.dmg * STRAT[b.strat].take * (1.0 - clampf((b.stats.temple - a.stats.temple) * GRIT, -0.12, 0.12)) * rng.randf_range(0.8, 1.2)
			b.hp = maxf(0.0, b.hp - ev.dmg)
	if b.hp <= 0.0:
		winner = i
	elif turn >= 120:
		winner = 0 if f[0].hp / f[0].maxhp >= f[1].hp / f[1].maxhp else 1
	return ev
