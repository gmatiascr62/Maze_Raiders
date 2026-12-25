class_name MonetizationConfig
extends Resource
## Toda la configuración de publicidad y compras. Los identificadores que vienen por
## defecto son los de prueba de Google: nunca generan ingresos ni ponen en riesgo la
## cuenta. Los reales no son secretos y se escriben en data/configuration/monetization.tres.

const TEST_INTERSTITIAL := "ca-app-pub-3940256099942544/1033173712"

## Cada cuántas partidas jugadas se muestra un anuncio (3; puede bajarse a 2).
@export_range(2, 10) var matches_per_ad: int = 3
## Identificador de la app en AdMob (con "~"). Lo usa tools/prepare_android.sh.
@export var admob_app_id: String = "ca-app-pub-3940256099942544~3347511713"
## Identificador del bloque de anuncios intersticial (con "/").
@export var interstitial_id: String = TEST_INTERSTITIAL
## Trata a todos los usuarios como menores: obligatorio si el juego se declara para niños.
@export var child_directed: bool = false
## Producto único de Google Play que quita la publicidad.
@export var remove_ads_product: String = "remove_ads"
## Clave pública de licencia de Play Console, para comprobar la firma de las compras.
@export_multiline var license_key: String = ""
@export var privacy_policy_url: String = ""


## Las versiones de prueba usan siempre anuncios de prueba, como exige Google.
func ad_unit() -> String:
	return TEST_INTERSTITIAL if OS.is_debug_build() else interstitial_id
