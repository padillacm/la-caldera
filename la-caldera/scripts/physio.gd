extends RefCounted
## Fisiología. Cada función indica si viene de una FUENTE o es una REGLA DE JUEGO.
## Son estimaciones para adultos sanos; no son un diagnóstico.

## FUENTE: Mifflin-St Jeor. Gasto en reposo, kcal/día.
static func bmr(kg: float, cm: float, age: float, sex: String) -> float:
	return 10.0 * kg + 6.25 * cm - 5.0 * age + (5.0 if sex == "h" else -161.0)

## FUENTE: Compendium 2024 (1 MET ~ 1 kcal/kg/h). Se resta el reposo para
## contar solo las calorías activas, como hacen los relojes.
static func active_kcal(met: float, kg: float, minutes: float, rest_day: float) -> float:
	return maxf(0.0, met * kg * minutes / 60.0 - rest_day * minutes / 1440.0)

## FUENTE: sRPE de Foster. Carga = esfuerzo (0-10) x minutos.
static func load_of(rpe: float, minutes: float) -> float:
	return rpe * minutes

## FUENTE: la recuperación tras fuerza ronda 48 h y llega a 72 h si es muy intensa.
## REGLA DE JUEGO: 24 h para esfuerzo suave y +25% si dormiste menos de 7 h.
static func recovery_hours(rpe: float, sleep: float) -> float:
	var h := 24.0 if rpe <= 4.0 else (48.0 if rpe < 8.0 else 72.0)
	return h * (1.25 if sleep > 0.0 and sleep < 7.0 else 1.0)

## REGLA DE JUEGO: fatiga 0-1 que queda de una sesión.
static func residual(rpe: float, minutes: float, hours: float, sleep: float) -> float:
	if hours < 0.0:
		return 0.0
	var severity := clampf(rpe / 10.0 * (0.5 + minutes / 60.0), 0.0, 1.0)
	return severity * clampf(1.0 - hours / recovery_hours(rpe, sleep), 0.0, 1.0)

## REGLA DE JUEGO: preparación 0-100 con fatiga, sueño y molestias.
static func readiness(worst: float, sleep: float, sore: float) -> float:
	var deficit := clampf(7.0 - sleep, 0.0, 4.0) if sleep > 0.0 else 0.0
	# Dormir muy poco o un dolor intenso cierran lo exigente, aunque no haya fatiga.
	var top := 39.0 if (sleep > 0.0 and sleep < 5.0) or sore >= 7.0 else (69.0 if (sleep > 0.0 and sleep < 6.0) or sore >= 4.0 else 100.0)
	return clampf(100.0 - worst * 65.0 - deficit * 7.0 - sore * 4.0, 0.0, top)

## FUENTE: adultos, 7 h o más. REGLA DE JUEGO: cuánto reduce la mejora.
static func sleep_factor(sleep: float) -> float:
	if sleep <= 0.0 or sleep >= 7.0:
		return 1.0
	return 0.85 if sleep >= 6.0 else 0.7

## FUENTE (aprox.): lo aeróbico empieza a caer a las 2-4 semanas; la fuerza
## aguanta unas 4 semanas y cae ~7.5% hacia la semana 8.
static func detrain(stat: String, idle_days: int) -> float:
	if stat == "resistencia" and idle_days > 14:
		return 0.996
	if stat in ["poder", "velocidad"] and idle_days > 28:
		return 0.9973
	return 1.0

# ---------------- Composición corporal, suponiendo que comes como siempre
## FUENTE: Careau 2021. El cuerpo compensa de media el 28% del gasto extra.
const KEPT := 0.72
## FUENTE: Hall 2011. ~100 kJ (23.9 kcal) al día sostenidos equivalen a ~1 kg final,
## con la mitad del cambio en ~1 año (constante de tiempo 365 / ln 2).
const KCAL_PER_KG := 23.9
const FAT_TAU := 526.6

## Un día más: la grasa se acerca despacio al nivel que sostiene tu gasto.
## Si dejas de entrenar, vuelve igual de despacio. SUPUESTO: el cambio es todo grasa.
static func fat_step(change: float, kcal: float) -> float:
	return change + (-kcal * KEPT / KCAL_PER_KG - change) / FAT_TAU

## FUENTE: Benito 2020, +1.53 kg de media en hombres sanos.
## SUPUESTO: se escala con la masa magra, también en mujeres.
static func muscle_cap(kg: float, fat_pct: float) -> float:
	return 1.53 * kg * (1.0 - fat_pct / 100.0) / 62.0

## SUPUESTO: cada día de fuerza cubre 1/24 de lo que falta (2 por semana = ~63% en 12 semanas).
static func muscle_step(gain: float, cap: float, quality: float) -> float:
	return gain + (cap - gain) / 24.0 * quality

## Los estudios varían (de 7-20 semanas a casi nada perdido). SUPUESTO: aguanta
## 3 semanas y luego se pierde la mitad cada 16.
static func muscle_idle(gain: float, days: int) -> float:
	return gain * (0.9938 if days > 21 else 1.0)

## FUENTE: Deurenberg 1991. % de grasa según IMC, edad y sexo (error típico 4 puntos).
static func fat_pct(kg: float, cm: float, age: float, sex: String) -> float:
	return clampf(1.2 * bmi(kg, cm) + 0.23 * age - (10.8 if sex == "h" else 0.0) - 5.4, 4.0, 60.0)

static func bmi(kg: float, cm: float) -> float:
	return kg / pow(cm / 100.0, 2.0)
