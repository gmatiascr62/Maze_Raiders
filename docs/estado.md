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

## Decisiones

- Tiempos de inmunidad y aturdimiento según `Prompt_maestro` (3 s), no según la
  imagen de referencia (2 s y 1,5 s). Se ajustan en `balance.tres`.
- Si el portador llega a su base en el mismo tick en que lo tocan, gana.
- **Antibloqueo:** las simulaciones mostraron partidas sin fin entre dos bots que se
  robaban en ciclo. Desde el séptimo robo, el portador recupera un 3% de velocidad
  por robo, con tope en +10%.

## Pendiente

- Duraciones: entre bots, la mediana va de unos 30 s (pequeño) a 90 s (gigante), por
  debajo del objetivo de la imagen de referencia. Ajustar tras probar con personas.
- Personajes y castillo provisionales; faltan 18 personajes, sus animaciones y 5
  ambientaciones (fase 4).
- Estados EVADE y RECOVER_STAMINA, personalidades y olvido por dificultad (fase 2).
- Campeonato, guardado y espectador (fase 3). Audio y tutorial (fase 4).
- Publicidad, compras, firma de producción y AAB (fase 5).
- Cambiar "Sonic" y revisar "Joker" antes de publicar.
- Confirmar el identificador `com.gmatiascr62.mazeraiders`: no puede cambiarse una
  vez publicado.
