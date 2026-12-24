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
  prudente y exploradora. Las dos últimas aún no tienen personaje asignado.
- Emboscadas sobre la ruta probable del portador, según los pasillos recordados.
- Evasión de rivales al llevar el tesoro y administración de la resistencia.
- Olvido, errores de rumbo y reacción según la dificultad. Un bot difícil gana cerca
  del 59% contra dos fáciles (71 de 120 partidas; lo parejo sería 33%).

En las simulaciones de equilibrio terminaron todas las partidas y ningún personaje
domina. La muestra en laberintos gigantes es chica (6 por nivel).

## Decisiones

- Tiempos de inmunidad y aturdimiento según `Prompt_maestro` (3 s), no según la
  imagen de referencia (2 s y 1,5 s). Se ajustan en `balance.tres`.
- Si el portador llega a su base en el mismo tick en que lo tocan, gana.
- **Antibloqueo:** las simulaciones mostraron partidas sin fin entre dos bots que se
  robaban en ciclo. Desde el séptimo robo, el portador recupera un 3% de velocidad
  por robo, con tope en +10%.

## Pendiente

- Duraciones: entre bots, la mediana ronda 30 s (pequeño), 45 s (mediano), 60 s
  (grande) y 2-5 min (gigante), por debajo del objetivo de la imagen de referencia.
- Personajes y castillo provisionales; faltan 18 personajes, sus animaciones y 5
  ambientaciones (fase 4).
- Campeonato, guardado y espectador (fase 3). Audio y tutorial (fase 4).
- Publicidad, compras, firma de producción y AAB (fase 5).
- Cambiar "Sonic" y revisar "Joker" antes de publicar.
- Confirmar el identificador `com.gmatiascr62.mazeraiders`: no puede cambiarse una
  vez publicado.
