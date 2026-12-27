# La Caldera

**Un juego de artes marciales en pixel art donde tu personaje solo mejora si tú entrenas de verdad.**

Heredas un gimnasio de barrio que se calienta con una vieja caldera. Lo único que la mantiene encendida son las calorías que quemas entrenando en la vida real. Si dejas de entrenar, el fuego baja.

![El gimnasio](docs/gimnasio.png)

> Esta página no cuenta nada de la historia. El código sí: si quieres descubrirla jugando, no abras `story.gd`, `events.gd`, `calle.gd` ni las imágenes `cap*.png`.

## Cómo funciona

1. **Entrena fuera del juego**, como tú quieras. El juego no crea ni guía rutinas: solo te dice si hoy toca fuerza, cardio o descanso.
2. **Cuéntale qué hiciste** y cuántas calorías quemaste. Si no lo sabes, las estima.
3. **Mira qué cambia:** tus estadísticas, tu cuerpo, el gimnasio y el barrio.

| Registra tu entrenamiento | Anota tus calorías |
|---|---|
| ![Registro de la actividad](docs/registro.png) | ![Pregunta por las calorías](docs/calorias.png) |
| **Ve lo que ganaste** | **Construye el mural de tu año** |
| ![Resultado de la sesión](docs/resultado.png) | ![Mural con un ladrillo por día](docs/mural.png) |

### Un combate al mes

Ninguna estrategia es mejor que otra. Deciden tus estadísticas, que suben con las calorías que entrenas, y los golpes que equipas.

![Combate en el ring](docs/combate.png)

### Tu personaje cambia contigo

Hay 12 contexturas según tu progreso de grasa y músculo. El dibujo sigue tu entrenamiento, no la báscula.

![Las 12 contexturas del protagonista](docs/contexturas.png)

### Y además

- **Un año de historia:** 12 capítulos que avanzan con tus semanas cumplidas.
- **Un mundo que reacciona:** cada mes el gimnasio y el barrio mejoran o empeoran según lo que hiciste.
- **Descansar cuenta:** los descansos del plan no penalizan, y entrenar de más no da premio.
- **Tres niveles:** 4, 5 o 6 días por semana.
- **Música y arte propios**, generados con los scripts de `la-caldera/tools`.

## Base médica

El gasto, la recuperación y los cambios del cuerpo parten de fuentes publicadas, entre ellas la ecuación de Mifflin-St Jeor, el Compendium of Physical Activities 2024, las recomendaciones de la OMS y el consenso AASM/SRS sobre el sueño. Los enlaces, y qué es ciencia y qué es regla del juego, están en las [notas técnicas](la-caldera/LEEME.md).

![Estimación de grasa y músculo](docs/cuerpo.png)

**Es un juego, no un producto sanitario.** Las cifras son estimaciones para personas adultas y no sustituyen a un médico. Si tienes dolor en el pecho, desmayo o falta de aire, para y busca atención médica urgente.

## Cómo jugar (Windows)

1. Descarga este repositorio: **Code > Download ZIP**, y descomprímelo.
2. Descarga [Godot 4.8 para Windows](https://godotengine.org/download/archive/), la versión estándar.
3. Crea una carpeta `motor` junto a `Jugar La Caldera.bat` y copia ahí `Godot_v4.8-stable_win64.exe`.
4. Abre `Jugar La Caldera.bat`. La primera vez tarda unos segundos más, mientras prepara los recursos.

Tu partida se guarda solo en tu PC. El juego no envía datos a ninguna parte.

**Teclas:** Escape vuelve, F11 pantalla completa, M silencia la música.

## Estado

Las reglas y el equilibrio se comprueban con pruebas automáticas y años simulados. Todavía falta un año real de uso. Está hecho con Godot 4.8 y GDScript, con ayuda de Claude Code.
