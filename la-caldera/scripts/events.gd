extends RefCounted
## Sucesos mensuales. El enésimo mes de cada tipo cuenta su enésimo suceso,
## así que cada jugador vive una secuencia distinta según su año.
const GRADES := [
	{"name": "CENIZA", "color": "7fc4e8", "next": "El frío gana terreno y el rival llega más fuerte. Tu meta baja un 20% este mes para que volver cueste menos."},
	{"name": "HUMO", "color": "a89fb0", "next": "El gimnasio se queda a medias y el frío avanza. Tu meta solo sube con las semanas cumplidas."},
	{"name": "BRASA", "color": "ffc65a", "next": "El gimnasio mejora poco a poco. Tu meta sigue su curso."},
	{"name": "FUEGO", "color": "f08a2c", "next": "El barrio se contagia: 10% más de brasas este mes, y el próximo rival llega nervioso."},
]
const GYM := ["En ruinas", "Humilde", "Con vida", "Querido", "Legendario"]

const GOOD := [
	"La vecina ya no trae la silla: ahora trae a sus dos nietos. Alguien barrió la entrada antes de que llegaras.",
	"El panadero deja una bolsa en la puerta cada viernes. No hay nota. Hay harina en el timbre.",
	"Tapan las grietas de la pared entre todos. Queda torcido y nadie quiere arreglarlo.",
	"En la parada del autobús alguien imita tu guardia para explicar un golpe. Lo hace bastante bien.",
	"Un anciano pide solo sentarse cerca del fuego. A la semana ya tiene su propia taza.",
	"Tres edificios de la calle apagan la calefacción de Grupo Cero el mismo día. Dicen que ya no la necesitan.",
	"El colegio pide venir los martes. Los niños golpean pésimo y se ríen mejor.",
	"Alguien pinta un mural: una caldera con puños. Te dibujaron con dos metros de altura.",
	"Se va la luz en toda la ciudad menos en tu calle. Esa noche nadie duerme: hay fiesta.",
	"Otro barrio enciende su propia caldera. Mandan una foto con la dedicatoria: \"Por culpa de ustedes\".",
	"Grupo Cero baja sus precios a la mitad. Nadie hace cola.",
	"Desde la azotea se ve la ciudad entera. Este invierno las ventanas son naranjas.",
]
const MIXED := [
	"El fuego está bajo, pero está. La gente aprendió a sentarse más cerca.",
	"Aparece un cartel escrito a mano: HOY SÍ. Alguien lo deja puesto toda la semana.",
	"El saco pierde arena. Dos alumnos lo cosen con hilo de pescar. Aguanta mejor de lo que parece.",
	"Alguien pone una tetera sobre la caldera. Para eso, este fuego alcanza de sobra.",
	"En el suelo hay huellas de tu número. Van hasta la pared del fondo y no vuelven.",
	"Dos alumnos guardan la llave por turnos. Nadie se lo pidió. Discuten por quién abre.",
	"La caldera tose. Funciona, pero hay que hablarle bonito.",
	"El de la máscara se sienta en la acera de enfrente. Alguien le lleva té. No lo bebe, pero tampoco se va.",
]
const BAD := [
	"Una ventana amanece rota. La tapan con tablas de un cartel de Grupo Cero.",
	"Falta un banco. En la pared queda su silueta limpia, sin polvo.",
	"Un alumno deja su toalla doblada con un \"gracias por todo\". Todavía huele a jabón.",
	"Alguien usó el gimnasio de noche. El saco está caliente. La caldera, no.",
	"Un hombre de traje mide la fachada. Al verte sonríe: \"No hay prisa\".",
	"El de la máscara ya no se esconde. Barre la entrada, saluda a los vecinos y firma con tu nombre.",
	"Preguntas por ti en la panadería. Te dicen que acabas de salir.",
	"Solo queda la silla de la vecina junto a la caldera. Sigue ahí cada mañana. Ella también.",
]
const PAUSED := "Mes de pausa por salud. El gimnasio espera con la puerta abierta. Nadie te cuenta los días."
const COMEBACK := "Vuelves a encender la caldera. El de la máscara te mira un rato y da un paso atrás."
## Después del final, El Otro ya es parte de la casa.
const AFTER := {
	"back": "Vuelves a encender la caldera. El Otro ya tenía la leña lista.",
	"low": ["El Otro cuida la brasa. Dejó dos tazas junto al fuego.", "Mes tranquilo. Inés barre la entrada y tararea algo sin letra.", "El fuego está bajo y nadie se asusta. Ya saben cómo se vuelve a encender."],
	"good": ["El Otro le enseña la guardia a un niño. Se la enseña al revés. Funciona.", "Inés apoya el cuaderno en el banco y no lo abre en todo el mes.", "Alguien nuevo pregunta cuánto se tarda. Todos miran la silla y le hacen sitio."],
	"next": "El fuego está bajo. Tu meta baja un 20% este mes para que volver cueste menos.",
}
const FALL := "Venías de un buen mes. Este fue más callado. La puerta sigue abierta."

## Una línea del final recuerda el camino, no solo cómo terminaste.
static func road(months: Array) -> String:
	var fell := false
	var paused := false
	var steady := not months.is_empty()
	for x in months:
		if fell and x.grade > 0:
			return "La caldera se apagó y la volviste a encender. En la pared queda la marca del humo. Nadie quiere pintar encima."
		fell = fell or x.grade == 0
		paused = paused or x.grade < 0
		steady = steady and x.grade >= 2
	if paused:
		return "Hubo un tiempo en que tocó cuidarse. La puerta siguió abierta y nadie ocupó tu sitio."
	if steady:
		return "Mes tras mes hubo fuego. No siempre alto. Siempre tuyo."
	if 2 * months.filter(func(x): return x.grade >= 2).size() > months.size():
		return "Casi siempre hubo fuego. Los meses flojos no alcanzaron a apagarlo."
	return "Nunca fue un gran incendio. Fue un fuego pequeño que no se dejó apagar."

## Final según el estado del gimnasio.
const ENDINGS := [
	"El gimnasio sigue en ruinas, pero la caldera respira. La torre sigue en pie y ya no da miedo. Alguien trae un vidrio nuevo para la ventana.",
	"El gimnasio es pequeño y tiene goteras. También tiene gente. Grupo Cero ya no manda cartas. Con esto empezó Inés.",
	"Hay calor en toda la calle. Las tres deudas están pagadas y alguien colgó plantas.",
	"El barrio entero se calienta con este fuego. Grupo Cero cierra la Torre y nadie la extraña.",
	"La Torre Cero está vacía. Catorce gimnasios vuelven a abrir en la ciudad. En cada uno hay una caldera, una silla vacía y un cuaderno en blanco.",
]
