# La Caldera: notas técnicas

> `story.gd`, `events.gd` y `calle.gd` contienen toda la historia. No los abras si quieres descubrirla jugando.

Juego de artes marciales en pixel art cuyo progreso sale de tu entrenamiento real. Plan de un año: 12 capítulos de 4 semanas cumplidas.

**Jugar:** doble clic en `Jugar La Caldera.bat` (carpeta superior). Usa el Godot portable de `motor/`.

## Qué es ciencia y qué es juego

| Tema | Base médica | Regla de juego |
|---|---|---|
| Gasto en reposo | [Mifflin-St Jeor](https://pubmed.ncbi.nlm.nih.gov/23631843/) | - |
| Calorías activas | MET del [Compendium 2024](https://pacompendium.com/) x peso x horas, menos reposo | Tope de premio: 150% de la meta. El juego no propone rutinas: solo registra lo que decides entrenar |
| Volumen semanal | [OMS](https://www.who.int/europe/news-room/fact-sheets/item/physical-activity): 150-300 min moderados y fuerza 2 días o más | Sube 3% por semana cumplida; una de cada cuatro baja al 70% |
| Carga | [sRPE de Foster](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC5673663/) | Se usa para la fatiga; las estadísticas suben con calorías |
| Recuperación | [El fallo la retrasa unas 24-48 h](https://pubmed.ncbi.nlm.nih.gov/28965198/) | 24, 48 o 72 h según esfuerzo; barra de preparación |
| Sueño | [AASM/SRS](https://pubmed.ncbi.nlm.nih.gov/26194576/): 7 h o más | Mejora x0.85 o x0.7 si duermes menos |
| Grasa | [Hall 2011](https://pubmed.ncbi.nlm.nih.gov/21872751/) y [28% de compensación](https://par.nsf.gov/servlets/purl/10292583) | Supone dieta estable; el dibujo exagera y no mira la báscula |
| Músculo | [Benito 2020](https://doi.org/10.3390/ijerph17041285): +1.53 kg de media | Ritmo por sesión y de pérdida |
| % de grasa | [Deurenberg 1991](https://pubmed.ncbi.nlm.nih.gov/2043597) | - |
| Evolución mensual | Tras un mes malo la meta baja 20%, nunca sube | Nota del mes, estado del gimnasio, sucesos, rivales y final |
| Desentrenamiento | [Revisión](https://pubmed.ncbi.nlm.nih.gov/10966148/): semanas, no días | Fuego, ritmo y alumnos |

Son estimaciones para adultos sanos. No es un producto sanitario ni sustituye a un médico.

## Archivos
- `scripts/physio.gd` fórmulas · `model.gd` diario, plan y progreso · `data.gd` actividades y mejoras · `story.gd` historia · `fight.gd` combate · `main.gd` pantallas
- `tools/gen_assets.py` dibuja todo el arte y los sonidos
- `tools/gen_music.py` compone la música (seis temas originales)
- Pruebas: `godot --headless --path . --script tests/run_tests.gd -- reglas` y `-- equilibrio 0` (o 1, 2)
- La partida se guarda en `%APPDATA%/Godot/app_userdata/La Caldera/caldera.json`

## Cambios de la segunda revisión
- **Salud:** cuestionario repetible (Estado > "Mi salud cambió", y cada 84 días), pregunta por síntomas al volver y visto bueno médico con confirmación. Sin él, se anota pero no se premia.
- **Regreso suave** tras enfermar o tras una pausa médica; recaer no lo acorta. Tras 7 días seguidos no hay brasas hasta descansar.
- **Calorías:** pide confirmar si superan 1.5 veces lo esperado y cuenta como máximo el doble. El límite es una regla de juego.
- **Nota:** 60 por calorías frente a la meta, 25 menos 3 por falta, 15 por sueño (en proporción a las calorías). "Querido" es el techo con BRASA; "Legendario" exige FUEGO.
- **Teclas:** Escape vuelve, F11 pantalla completa, M silencia.

## Combate
- **Estadísticas:** suben con las calorías de entrenamiento (con el tope diario), según la actividad, el sueño y la recuperación. Lo pasivo no suma.
- **Golpes:** cada uno usa una o dos estadísticas (`MOVES` en `data.gd`). El Ring los ordena por tu daño.
- **Estrategias:** Presión, Técnica y Defensa valen lo mismo; lo que ganas pegando lo pagas recibiendo. Se comprueba con `tests/run_tests.gd -- combate`.

## Escenarios
`python tools/gen_scenes.py` dibuja `assets/cap01.png` a `cap12.png`, uno por capítulo. Lo que se mueve en cada uno está en `_draw_cap()` de `main.gd`. Se usan en la historia, el combate del mes y el Cuaderno.

## Cambios de la tercera revisión
- **Combate:** la velocidad pesa menos y repetir golpe resta puntería. `tests/run_tests.gd -- mezclas 0` (o 1, 2) comprueba que se puede ganar con diez mezclas de ejercicio.
- **Días de más:** tras 7 días seguidos, o al cumplir los días del nivel, entrenar cuida el fuego pero no da brasas ni mejoras. Con dolor de 7 o más no hay combate ni premio extra.
- **Nivel:** si hoy ya entrenaste, el cambio rige desde mañana. Las mejoras se miden siempre con el nivel inicial.
- **Nota:** FUEGO exige 85 puntos.
- **Ausencias y fechas:** una ausencia de más de 7 días se pregunta de una vez; si la fecha del PC retrocede o salta más de 60 días, se confirma antes de seguir.
- **Diálogos pendientes:** si cierras en pleno final o diálogo de combate, vuelve a salir. El final se relee en el Cuaderno.
- **Mural** (`show_mural`): un ladrillo por día, corregir los últimos 7 y guardar una imagen sin datos personales.
- **La calle** (`calle.gd`): 8 vecinos con 8 escenas y 2 finales. El calor se deriva del diario (`heat()`); máximo 4 por semana y doble al volver tras 4 días.
- **Mi plan B** (`show_plan_b`): palabras del jugador; el juego solo las recuerda tras una falta.
- Pruebas de esta ronda: `tests/run_tests.gd -- ronda3` y `tests/shots.gd -- carpeta nuevo`.

## Cambios de la cuarta revisión (sustituyen a lo anterior donde no coincida)
- **Entrenar enfermo o con dolor de 7 o más:** se anota, pero no da brasas, mejoras ni semana, y tampoco falta. Si se corrige la marca, vuelve a contar.
- **Agotamiento:** la fatiga pesa 65 (antes 50), así que por sí sola puede pedir descanso.
- **Síntomas:** toda respuesta "estuve mal" pasa por la pregunta de señales de alarma. El peso bajo vuelve a pedir visto bueno cada vez que sigue bajando; perder más de 4% en 28 días muestra un aviso.
- **Meta:** sube 3% por semana cumplida solo si se alcanza el 80% de la meta; si no, 1.5%. Al volver a un nivel anterior se recupera su meta.
- **Mejoras:** si bajas de nivel, se miden con el nivel nuevo.
- **Nota:** BRASA exige 65. Los días de más no suman a la nota. Con 4 enfermedades separadas en un mes, el mes queda en PAUSA.
- **Temple:** ahora también hace aguantar mejor los golpes. Caminar rinde algo más y el circuito algo menos.
- **Reloj:** si se adelantó un tiempo, el diario se conserva y solo se borra lo de fecha futura.
- **Corregir:** sueño y molestias de los últimos 7 días; nombre, estatura, edad y sexo en Estado. Comprar pide un segundo clic.
- Pruebas: dentro de `ronda3` (función `round4`) y `tests/shots.gd -- carpeta cuarta`.
