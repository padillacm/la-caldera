extends RefCounted
## Sesiones de ejemplo: el juego ya no tiene rutinas.
const ROUTINES := [
	{"id": "sombra", "kind": "C", "name": "Sombra y guardia", "met": 5.3, "code": "15425",
		"gain": {"velocidad": 1.0, "resistencia": 0.4}, "zones": ["brazos", "cardio"]},
	{"id": "fuerza", "kind": "F", "name": "Fuerza A: empuje", "met": 3.8, "code": "02022",
		"gain": {"poder": 1.0, "temple": 0.3}, "zones": ["brazos", "tronco", "piernas"]},
	{"id": "fuerza_b", "kind": "F", "name": "Fuerza B: espalda", "met": 3.8, "code": "02022",
		"gain": {"poder": 1.0, "temple": 0.3}, "zones": ["brazos", "tronco", "piernas"]},
	{"id": "cardio", "kind": "C", "name": "Fondo en el sitio", "met": 4.8, "code": "12025",
		"gain": {"resistencia": 1.0, "temple": 0.4}, "zones": ["cardio", "piernas"]},
	{"id": "circuito", "kind": "M", "name": "Circuito de fuego", "met": 7.5, "code": "02020",
		"gain": {"poder": 0.6, "resistencia": 0.6, "velocidad": 0.4}, "zones": ["brazos", "tronco", "piernas", "cardio"]},
	{"id": "movilidad", "kind": "R", "name": "Movilidad", "met": 2.3, "code": "02101",
		"gain": {"temple": 0.6}, "zones": []},
]
