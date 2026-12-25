# Maze Raiders

Juego Android 2D de laberintos: tres participantes, un tesoro y una sola entrada
propia a la que llevarlo. Hecho con **Godot 4.5.1** y GDScript tipado.

La especificación completa está en [`Prompt_maestro`](Prompt_maestro) y el avance
real en [`docs/estado.md`](docs/estado.md).

## Ejecutar

1. Abrir la carpeta con Godot 4.5.1 (la primera vez importa los recursos).
2. Ejecutar con F5. En PC: WASD o flechas, Shift para correr, Esc para pausar.

## Pruebas

```bash
godot --headless --import          # solo la primera vez
tests/run_all.sh                   # todas, en paralelo
godot --headless -s tests/run_tests.gd -- stats=0 matches=60   # equilibrio
```

## APK de prueba

Requiere las plantillas de exportación de Godot 4.5.1, un SDK de Android y un JDK 17
configurados en el editor.

```bash
mkdir -p build
tools/prepare_android.sh <plantillas>/android_source.zip   # plugin de anuncios y compras
godot --headless --export-debug "Android prueba" build/maze_raiders_debug.apk
```

GitHub Actions corre las pruebas y genera el mismo APK en cada push (artefacto
`maze-raiders-debug`). Las compilaciones comparten una firma de prueba guardada en
la caché; si pasa una semana sin compilar se renueva y hay que desinstalar la anterior.

## Arquitectura

| Carpeta | Contenido |
|---|---|
| `scripts/maze` | Laberinto lógico, generador por semilla y validador |
| `scripts/core` | Reglas (`MatchSim`), partida (`MatchSession`) y configuración |
| `scripts/ai` | Bots: percepción, memoria y decisiones |
| `scripts/tournament` | Calendario, temporada, clasificación e historial |
| `scripts/persistence` | Guardado seguro |
| `scripts/simulation` | Partidas sin gráficos y registro de movimientos |
| `scripts/gameplay`, `scripts/ui` | Presentación: solo leen el estado de la partida |
| `data/configuration/balance.tres` | Todos los valores de equilibrio |

Las reglas corren a paso fijo y no conocen ningún nodo, así que la partida en
pantalla y la simulada usan el mismo código. Los bots reciben un `BotPercept` con el
radar y las celdas a la vista, nunca el laberinto.

La fuente Lilita One se distribuye bajo licencia SIL OFL (`assets/fonts/OFL.txt`).

## Publicar

Identificadores de anuncios, firma, AAB y pasos en Play Console:
[docs/publicacion.md](docs/publicacion.md).
