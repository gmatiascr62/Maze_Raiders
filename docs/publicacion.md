# Publicar en Google Play

El código no incluye claves ni identificadores reales. Hasta completar estos pasos,
el juego usa los anuncios de prueba de Google, que no generan ingresos.

## 1. AdMob

1. Crear la app "Maze Raiders" (Android) y un bloque de anuncios **intersticial**.
2. En *Privacidad y mensajería*, crear el mensaje para las normas europeas (RGPD).
   Sin ese mensaje, en Europa no se muestran anuncios.
3. Escribir en `data/configuration/monetization.tres` (no son datos secretos):
   - `admob_app_id`: el identificador de la app, con `~`.
   - `interstitial_id`: el del bloque de anuncios, con `/`.

Los APK de prueba usan siempre anuncios de prueba, aunque estén los reales: tocar
anuncios propios puede hacer que Google suspenda la cuenta.

`matches_per_ad` define cada cuántas partidas jugadas aparece un anuncio (3 o 2).

## 2. Firma

Para generar el AAB hacen falta tres secretos en GitHub (*Settings → Secrets and
variables → Actions*). Nunca deben subirse al repositorio:

| Secreto | Contenido |
|---|---|
| `RELEASE_KEYSTORE_BASE64` | El archivo de firma, en base64 (`base64 -w0 archivo.jks`) |
| `RELEASE_KEYSTORE_ALIAS` | Alias de la clave |
| `RELEASE_KEYSTORE_PASSWORD` | Contraseña; debe ser la misma para el archivo y la clave |

Si no hay archivo de firma, se crea con:

    keytool -genkeypair -v -keystore maze.jks -alias maze -keyalg RSA -keysize 2048 -validity 10000

Hay que guardar una copia fuera de GitHub. Con los secretos cargados, cada ejecución
de "Pruebas y APK" genera también `maze-raiders-aab`.

## 3. Play Console

1. Crear la app con el paquete `com.gmatiascr62.mazeraiders` (no se puede cambiar) y
   subir el AAB a **prueba interna**.
2. Crear el producto único (no consumible) `remove_ads`, ponerle precio y activarlo.
   Recién aparece después de subir un AAB con el permiso de facturación.
3. Copiar la clave de licencia (*Monetizar → Configuración de la monetización*) en
   `license_key`. Es pública y sirve para comprobar la firma de cada compra.
4. Agregar cuentas en *Prueba de licencias* para comprar sin pagar.
5. Publicar la política de privacidad (borrador en `docs/privacidad.md`) y escribir su
   dirección en `privacy_policy_url`.
6. Declarar: contiene anuncios, compras dentro de la app, uso del ID de publicidad y,
   en *Seguridad de los datos*, lo que recopila el SDK de AdMob.

### Público objetivo

Los personajes pueden atraer a chicos. Si se declara un público que incluya menores
de 13 años, rige la política de Familias: hay que poner `child_directed = true` antes
de generar el AAB. Los anuncios ya se piden siempre aptos para todo público (G).

## 4. Qué comprobar en un teléfono, desde la prueba interna

- Anuncio después de la tercera partida, y que el juego siga al cerrarlo.
- Comprar, reinstalar y tocar "Restaurar compra".
- Modo avión: se puede jugar y la compra se conserva.

La compra real solo se puede probar con la app instalada desde Google Play.
