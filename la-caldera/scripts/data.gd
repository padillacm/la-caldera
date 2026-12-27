extends RefCounted

const STATS := ["poder", "resistencia", "velocidad", "temple"]
const STAT_NAMES := {"poder": "Poder", "resistencia": "Resistencia", "velocidad": "Velocidad", "temple": "Temple"}
const ZONES := ["brazos", "tronco", "piernas", "cardio"]

## REGLA DE JUEGO: punto de partida por nivel. Se progresa hacia los 150-300 min/semana de la OMS.
## "week": F fuerza, C cardio, R descanso; deja al menos 48 h entre días de fuerza.
## "cap": hasta dónde crece la meta en el año, para quedar cerca del rango de la OMS.
const LEVELS := [
	{"name": "Principiante", "days": 4, "min": 20, "met": 4.5, "week": "FCRFCRR", "F": 2, "C": 2, "cap": 2.2},
	{"name": "Intermedio", "days": 5, "min": 30, "met": 5.0, "week": "FCFRCFR", "F": 3, "C": 2, "cap": 1.7},
	{"name": "Avanzado", "days": 6, "min": 40, "met": 5.5, "week": "FCFCFCR", "F": 3, "C": 3, "cap": 1.2},
]
const KINDS := {"F": "FUERZA", "C": "CARDIO", "R": "DESCANSO"}

const SCREEN := [
	"Un médico te dijo que tienes un problema del corazón o presión alta",
	"Sientes dolor en el pecho en reposo o al hacer actividad",
	"Te falta el aire en reposo, tienes palpitaciones o se te hinchan los tobillos",
	"Te mareas y pierdes el equilibrio, o te desmayaste en el último año",
	"Tienes otra enfermedad crónica, tomas medicación para ella o estás en embarazo",
	"Tienes una lesión de hueso, músculo o articulación que puede empeorar",
	"Te operaron o diste a luz en los últimos 3 meses",
	"Tienes o tuviste un trastorno de la alimentación, o te cuesta dejar de entrenar",
	"Un médico te dijo que solo hagas ejercicio con supervisión",
]

## MET y código: 2024 Adult Compendium of Physical Activities.
## El juego no propone rutinas: aquí solo se registra lo que el jugador decidió hacer.
const ACTIVITIES := [
	{"kind": "C", "name": "Caminata", "met": 3.8, "code": "17190", "gain": {"resistencia": 0.8, "temple": 0.5}, "zones": ["cardio"]},
	{"kind": "C", "name": "Caminata rápida", "met": 4.8, "code": "17200", "gain": {"resistencia": 0.9, "temple": 0.4}, "zones": ["cardio", "piernas"]},
	{"kind": "C", "name": "Trote", "met": 7.5, "code": "12020", "gain": {"resistencia": 1.0, "temple": 0.3}, "zones": ["cardio", "piernas"]},
	{"kind": "C", "name": "Correr a 10 km/h", "met": 9.3, "code": "12050", "gain": {"resistencia": 1.1}, "zones": ["cardio", "piernas"]},
	{"kind": "C", "name": "Cuerda, ritmo lento", "met": 8.3, "code": "15552", "gain": {"velocidad": 0.7, "resistencia": 0.6}, "zones": ["cardio", "piernas"]},
	{"kind": "F", "name": "Pesas, varios ejercicios", "met": 3.5, "code": "02054", "gain": {"poder": 1.1, "temple": 0.2}, "zones": ["brazos", "tronco", "piernas"]},
	{"kind": "F", "name": "Pesas, vigoroso", "met": 6.0, "code": "02050", "gain": {"poder": 1.2}, "zones": ["brazos", "tronco", "piernas"]},
	{"kind": "C", "name": "Saco de boxeo", "met": 5.8, "code": "15110", "gain": {"velocidad": 0.6, "poder": 0.6}, "zones": ["brazos", "cardio"]},
	{"kind": "C", "name": "Kickboxing", "met": 7.3, "code": "15457", "gain": {"velocidad": 0.8, "resistencia": 0.5}, "zones": ["brazos", "piernas", "cardio"]},
	{"kind": "C", "name": "Artes marciales, ritmo medio", "met": 10.3, "code": "15430", "gain": {"velocidad": 0.8, "poder": 0.5}, "zones": ["brazos", "tronco", "piernas", "cardio"]},
	{"kind": "C", "name": "Sparring de boxeo", "met": 7.8, "code": "15120", "gain": {"velocidad": 0.8, "resistencia": 0.5}, "zones": ["brazos", "tronco", "cardio"]},
	{"kind": "C", "name": "Sombra y técnica", "met": 5.3, "code": "15425", "gain": {"velocidad": 1.0, "resistencia": 0.4}, "zones": ["brazos", "cardio"]},
	{"kind": "F", "name": "Calistenia moderada", "met": 3.8, "code": "02022", "gain": {"poder": 1.0, "temple": 0.3}, "zones": ["brazos", "tronco", "piernas"]},
	{"kind": "M", "name": "Circuito intenso", "met": 7.5, "code": "02020", "gain": {"poder": 0.5, "resistencia": 0.45, "velocidad": 0.35}, "zones": ["brazos", "tronco", "piernas", "cardio"]},
	{"kind": "R", "name": "Movilidad", "met": 2.3, "code": "02101", "gain": {"temple": 0.6}, "zones": [], "rest": true},
	{"kind": "R", "name": "Yoga", "met": 2.3, "code": "02175", "gain": {"temple": 0.7}, "zones": [], "rest": true},
]

## Contextura del dibujo: 4 niveles de grasa x 3 de músculo. "from" = fracción de lo que
## el plan puede lograr en un año (REGLA DE JUEGO: el dibujo exagera para que se note).
const FAT := [
	{"name": "Gordito", "from": -9.0, "say": ""},
	{"name": "Robusto", "from": 0.22, "say": "El cinturón pide un agujero nuevo. Guarda el viejo de recuerdo."},
	{"name": "En forma", "from": 0.5, "say": "Subes la escalera hablando. Antes la subías sin decir palabra."},
	{"name": "Delgado", "from": 0.82, "say": "La vecina no te reconoció de espaldas. Hasta que bajaste la izquierda."},
]
const MUSCLE := [
	{"name": "", "from": -9.0, "say": ""},
	{"name": " con fuerza", "from": 0.5, "say": "El saco se mueve más que tú cuando le pegas. Eso es músculo nuevo: lo entrenaste y lo dejaste descansar."},
	{"name": " y muy fuerte", "from": 0.9, "say": "Mírate en el cristal de la caldera. Eso no lo compró nadie. Lo hiciste tú, día a día."},
]
const BODY_SOURCES := [
	["Ritmo de la grasa", "https://pubmed.ncbi.nlm.nih.gov/21872751/"],
	["Compensación", "https://par.nsf.gov/servlets/purl/10292583"],
	["Músculo ganado", "https://doi.org/10.3390/ijerph17041285"],
	["% de grasa", "https://pubmed.ncbi.nlm.nih.gov/2043597"],
]

## Daño = base + sube x estadística (con dos, la media). Los golpes simples rinden desde el
## primer día; los de la tienda rinden más cuando esas estadísticas ya subieron.
const MOVES := {
	"jab": {"name": "Jab", "base": 5.5, "up": 0.45, "by": ["velocidad"], "acc": 0.1, "pose": "jab"},
	"directo": {"name": "Directo", "base": 5.5, "up": 0.45, "by": ["poder"], "acc": 0.0, "pose": "cross"},
	"baja": {"name": "Patada baja", "base": 4.5, "up": 0.62, "by": ["resistencia"], "acc": 0.05, "pose": "kick"},
	"gancho": {"name": "Gancho", "base": 3.5, "up": 0.72, "by": ["poder"], "acc": -0.06, "pose": "cross"},
	"rodilla": {"name": "Rodillazo", "base": 2.5, "up": 0.82, "by": ["poder", "temple"], "acc": -0.04, "pose": "kick"},
	"giro": {"name": "Patada giratoria", "base": 1.0, "up": 0.92, "by": ["velocidad", "resistencia"], "acc": -0.14, "pose": "kick"},
	"codo": {"name": "Codazo", "base": 0.0, "up": 1.0, "by": ["poder", "resistencia"], "acc": 0.04, "pose": "cross"},
}
const STAT_SHORT := {"poder": "Pod", "resistencia": "Res", "velocidad": "Vel", "temple": "Tem"}

## "days": precio en días de meta cumplida, para que cueste el mismo esfuerzo a cualquier peso.
const SHOP := [
	{"id": "baja", "name": "Técnica: patada baja", "days": 5.0, "desc": "Golpe firme y preciso.", "move": true},
	{"id": "saco", "name": "Saco nuevo", "days": 8.0, "desc": "+4% de daño."},
	{"id": "cartel", "name": "Cartel de neón", "days": 10.0, "desc": "+3 alumnos que te animan."},
	{"id": "gancho", "name": "Técnica: gancho", "days": 14.0, "desc": "Más daño, menos preciso.", "move": true},
	{"id": "ladrillo", "name": "Ladrillo refractario", "days": 16.0, "desc": "El fuego baja 19, no 25."},
	{"id": "cuerda", "name": "Cuerda de cuero", "days": 20.0, "desc": "+2% de puntería."},
	{"id": "rodilla", "name": "Técnica: rodillazo", "days": 24.0, "desc": "Muy fuerte, pero cansa.", "move": true},
	{"id": "lona", "name": "Colchoneta gruesa", "days": 26.0, "desc": "+4% de vida."},
	{"id": "giro", "name": "Técnica: patada giratoria", "days": 32.0, "desc": "Riesgo alto, daño enorme.", "move": true},
	{"id": "vendas", "name": "Vendas de Inés", "days": 36.0, "desc": "+4% de daño."},
	{"id": "codo", "name": "Técnica: codazo", "days": 42.0, "desc": "Corto, seguro y duro.", "move": true},
	{"id": "tiro", "name": "Chimenea nueva", "days": 46.0, "desc": "El fuego sube un 30% más."},
]

const SCIENCE := [
	["Gasto en reposo", "Ecuación de Mifflin-St Jeor. Es de las más fiables en adultos, pero en muchas personas falla más de un 10%.", "https://pubmed.ncbi.nlm.nih.gov/23631843/"],
	["Calorías activas", "MET del Compendium 2024 x peso x horas, menos el reposo. Es un promedio: tu gasto real varía.", "https://pacompendium.com/"],
	["Meta semanal", "OMS: 150-300 min moderados o 75-150 vigorosos, y fuerza 2 días o más. Tu meta sube 3% por semana cumplida, hasta un tope.", "https://www.who.int/europe/news-room/fact-sheets/item/physical-activity"],
	["Carga de la sesión", "Método sRPE de Foster: esfuerzo percibido (0-10) x minutos.", "https://www.ncbi.nlm.nih.gov/pmc/articles/PMC5673663/"],
	["Recuperación", "Llegar al fallo la retrasa unas 24-48 h. El juego usa 48 h, o 72 h con esfuerzo 8 o más: es una regla, tu cuerpo varía.", "https://pubmed.ncbi.nlm.nih.gov/28965198/"],
	["Sueño", "Consenso AASM/SRS: 7 h o más en adultos. Dormir menos reduce aquí tu mejora.", "https://pubmed.ncbi.nlm.nih.gov/26194576/"],
	["Perder la forma", "El fondo cae a las 2-4 semanas; la fuerza, más tarde. Por eso una falta baja tu ritmo y el fuego, no tus estadísticas.", "https://pubmed.ncbi.nlm.nih.gov/10966148/"],
]

## Registro: actividades agrupadas (índices de ACTIVITIES).
const LOG_GROUPS := [["CARDIO", [0, 1, 2, 3, 4]], ["COMBATE", [7, 8, 9, 10, 11]], ["FUERZA Y OTROS", [5, 6, 12, 13, 14, 15]]]

## Frases del día. Una por día, sin sugerir ejercicios.
const SAY_GO := ["Elige tú cómo. Si alternas, ganas 20% más de brasas.", "Diez minutos ya cuentan como volver.", "La puerta está abierta. Lo demás lo decides tú.", "Sin apuro: esto dura un año.", "El fuego no pregunta cuánto. Pregunta si viniste."]
const SAY_MISS := ["Ayer no se pudo. Hoy la puerta sigue abierta.", "Una falta no borra nada de lo que ya hiciste.", "Nadie pregunta dónde estabas. Pasa.", "El fuego bajó, pero ahí está."]
const SAY_DONE := ["La tubería del tercero hace clic. Es el sonido de una casa que se calienta.", "Alguien deja los guantes a secar junto a la caldera. Ya no cabe otro par.", "Una vecina abre la ventana. Dice que hoy sobra calor, y se ríe.", "Afuera, la nieve se derrite en forma de puerta.", "Hecho. Ahora agua, comida y dormir bien."]
const REST_LOW := ["Descanso. La ventana cierra mal. Por una rendija entra sol.", "Descanso. Queda una brasa bajo la ceniza. Con eso basta por hoy.", "Descanso. Un gato duerme sobre la caldera. Sabe algo que nosotros no.", "Descanso. Alguien arregló la bisagra de la puerta. No dejó nombre.", "Descanso. Llueve adentro, pero solo en un rincón. Ya tiene su balde.", "Descanso. El silencio de hoy no es malo. Se oye el agua en las tuberías.", "Descanso. Un niño dibuja una caldera en el vaho del vidrio. Le pone patas."]
const REST_MID := ["Descanso. Huele a sopa en la escalera. Nadie sabe de qué piso viene.", "Descanso. Hoy el saco cuelga quieto. También se lo ganó.", "Descanso. Dos vecinos juegan a las cartas junto al fuego. Los dos hacen trampa.", "Descanso. La radio solo agarra una emisora. Hoy pone boleros.", "Descanso. Las vendas se secan en la cuerda. Parecen banderas de un país pequeño.", "Descanso. Alguien dejó un libro abierto en el banco. Va por la mitad, sin prisa.", "Descanso. El fuego baja despacio, como quien se sienta."]
const REST_HIGH := ["Descanso. Hoy abrieron otros. Tu sitio junto al fuego está guardado.", "Descanso. Los niños duermen la siesta en las colchonetas. Se entra de puntillas.", "Descanso. En los balcones hay ropa tendida en pleno frío. Se seca igual.", "Descanso. Alguien toca la guitarra muy mal. Nadie le pide que pare.", "Descanso. La calle está tibia. La gente camina más lento, porque puede."]
