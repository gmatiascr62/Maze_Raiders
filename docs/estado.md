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

## Fase 4: presentación

Implementado y con pruebas:

- Arte final de los 21 personajes, con retrato, descripción y animación por piezas.
  Para reemplazar uno: `python3 tools/import_character.py <id> <lámina>`, con una
  lámina de tres vistas (frente, perfil derecho, espalda) y fondo transparente.
- Seis ambientaciones (`data/environments`): baldosas, adornos, partículas, tesoro,
  bases, música y sonido ambiente propios. Se dibujan con
  `tools/generate_environments.py`. No cambian el resultado de una partida.
- Sorteo por jornada a partir de la semilla de temporada: cada una sale dos veces
  entre las 10 jornadas, las semifinales y la final, nunca dos seguidas.
- Música original en tres capas sincronizadas (exploración, persecución, regreso),
  temas de menú y ceremonia, victoria, derrota y efectos. Todo se sintetiza con
  `tools/generate_audio.py`, salvo el tema del menú (`assets/source/menu_theme.ogg`),
  que aportó el autor; en el juego va 2,9 dB más bajo para igualar al resto.
- Tutorial con las reglas reales y un rival guionado. La prueba lo completa con los
  21 personajes, caminando y corriendo.
- Configuración: idioma, música, efectos y vibración por separado.

**Sin verificar:** cómo suena (se controlaron volumen, saturación y largo de las
capas, no hubo escucha), la vibración y el rendimiento en un teléfono.

## Fase 5: monetización y publicación

- Plugin de Android propio (`tools/android/src`) con AdMob, consentimiento (UMP) y Play
  Billing. `tools/prepare_android.sh` lo suma a la plantilla oficial de Godot.
- `AdsManager`: anuncio cada 3 partidas jugadas, solo al salir de los resultados. No
  cuentan las observadas, las simuladas ni el tutorial. Sin anuncio, el juego sigue.
- `BillingManager`: compra única `remove_ads`, restauración, pagos pendientes,
  devoluciones y uso sin conexión del último estado verificado.
- Reglas probadas con un plugin simulado (`tests/run_tests.gd`), y el plugin real en un
  Android emulado con anuncios de prueba (`.github/workflows/device.yml`).

**Sin verificar:** una compra real (requiere la app en Google Play), el formulario de
consentimiento europeo y la firma de producción (requiere las credenciales).

## Decisiones

- Ocho personajes son mujeres (`feminine` en sus datos): Sombra, Fantasma, Rayo, Pixel,
  Púas, Scout, Turbo y Ninja. Los mensajes dirigidos al jugador no asumen género.
- El mono se llama "Truco". Su identificador interno sigue siendo `joker` para no
  romper los campeonatos guardados.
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
- Completar `docs/publicacion.md`: identificadores, firma, política de privacidad.
- Confirmar el identificador `com.gmatiascr62.mazeraiders`: no puede cambiarse una
  vez publicado.
