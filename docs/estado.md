# Estado del proyecto

## Fase 1: prototipo jugable

Implementado y cubierto por `tests/run_tests.gd`:

- Generación por semilla, validación, equidad de entradas y recuperación segura.
- Movimiento, colisiones, resistencia y velocidad del portador (-15%).
- Recogida, entrega, robo, inmunidad y aturdimiento (3 s), separación previa.
- Robo simultáneo determinista, con una sola transferencia por tick.
- Radar bloqueado durante el aturdimiento.
- Bots básicos sin acceso al laberinto, en tres dificultades.
- Traducciones completas en los cuatro idiomas.

Revisado ejecutando las escenas reales en PC con toques simulados: menú, joystick y
correr a la vez, cámara, radar, pantalla negra, pausa y resultado.

**Sin verificar en un teléfono:** rendimiento, comodidad de los controles, zona
segura, y suspensión y botón "atrás" de Android.

## Fase 2: inteligencia artificial

Implementado y con pruebas:

- Personalidades (`data/personalities`): equilibrada, agresiva, estratégica,
  prudente, exploradora e imprevisible.
- Emboscadas sobre la ruta probable del portador, según los pasillos recordados.
- Evasión de rivales al llevar el tesoro y administración de la resistencia.
- Olvido, errores de rumbo y reacción según la dificultad. Un bot difícil gana cerca
  del 59% contra dos fáciles (71 de 120 partidas; lo parejo sería 33%).

En las simulaciones de equilibrio terminaron todas las partidas y ningún personaje
domina. La muestra en laberintos gigantes es chica (6 por nivel).

## Fase 3: campeonato

Implementado y con pruebas:

- Los 21 personajes, con presupuesto igual de atributos (250). "Sonic" pasó a "Púas".
- Calendario de Kirkman validado: 10 jornadas y cada pareja se cruza una sola vez.
- Puntuación, desempates, semifinales, final, historial permanente y guardado
  versionado con suma de control, escritura segura y respaldo.
- Observar o simular una partida da exactamente el mismo resultado, y un resultado
  registrado no se puede repetir.
- Una partida oficial interrumpida se retoma en el punto exacto: se guardan los
  movimientos y se vuelve a jugar. Si cambió la versión del juego, empieza de nuevo.

Revisado en PC recorriendo las pantallas reales: selección, jornada, espectador,
simulación, semifinales, premiación e historial, cerrando la app a mitad de partida.

En 3 ligas completas entre bots (30 partidas por personaje) hubo entre 5 y 14
victorias, compatible con el azar. Hace falta una muestra mayor para un ajuste fino.

## Fase 4: presentación (en curso)

- Arte final de los 21 personajes integrado, con retrato y animación por piezas
  (pasos, carrera, aturdimiento, festejo).
- Para reemplazar un personaje: `python3 tools/import_character.py <id> <lámina>`, con una
  lámina de tres vistas (frente, perfil derecho, espalda) y fondo transparente.

## Decisiones

- El segundo y tercer puesto del podio se ordenan por la clasificación de la liga.
- Tiempos de inmunidad y aturdimiento según `Prompt_maestro` (3 s), no según la
  imagen de referencia (2 s y 1,5 s). Se ajustan en `balance.tres`.
- Si el portador llega a su base en el mismo tick en que lo tocan, gana.
- **Antibloqueo:** las simulaciones mostraron partidas sin fin entre dos bots que se
  robaban en ciclo. Desde el séptimo robo, el portador recupera un 3% de velocidad
  por robo, con tope en +10%.

## Pendiente

- Duraciones: entre bots, la mediana ronda 30 s (pequeño), 45 s (mediano), 60 s
  (grande) y 2-5 min (gigante), por debajo del objetivo de la imagen de referencia.
- Castillo provisional; faltan descripciones de personajes y 5 ambientaciones, con
  su sorteo por jornada (fase 4).
- Audio, tutorial y configuración (fase 4).
- Publicidad, compras, firma de producción y AAB (fase 5).
- Revisar el nombre "Joker" antes de publicar.
- Confirmar el identificador `com.gmatiascr62.mazeraiders`: no puede cambiarse una
  vez publicado.
