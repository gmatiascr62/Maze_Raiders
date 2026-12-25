#!/usr/bin/env bash
# Arma android/build: la plantilla oficial de Godot más el plugin de publicidad y
# compras (tools/android/src). Se regenera siempre completa; no se guarda en git.
# Uso: tools/prepare_android.sh <android_source.zip>
set -euo pipefail
cd "$(dirname "$0")/.."

ADS=24.7.0      # com.google.android.gms:play-services-ads
CONSENT=3.2.0   # com.google.android.ump:user-messaging-platform
BILLING=8.3.0   # com.android.billingclient:billing
SDK=36          # Nivel de API que exige Google Play a las apps nuevas

app_id=$(sed -n 's/^admob_app_id = "\(.*\)"$/\1/p' data/configuration/monetization.tres)
[[ "$app_id" =~ ^ca-app-pub-[0-9]{16}~[0-9]{10}$ ]] || { echo "admob_app_id inválido: '$app_id'" >&2; exit 1; }

rm -rf android/build
mkdir -p android/build
unzip -q "$1" -d android/build
touch android/build/.gdignore
# Debe coincidir con la versión del editor que exporta.
"${GODOT_BIN:-godot}" --version | sed -E 's/^([0-9.]+\.[a-z]+[0-9]*).*/\1/' | tr -d '\n' > android/.build_version

package=android/build/src/com/gmatiascr62/mazeraiders/monetization
mkdir -p "$package"
cp tools/android/src/*.java "$package/"
chmod +x android/build/gradlew

APP_ID="$app_id" DEPS="com.google.android.gms:play-services-ads:$ADS com.google.android.ump:user-messaging-platform:$CONSENT com.android.billingclient:billing:$BILLING" SDK="$SDK" python3 - <<'PY'
import os


def patch(path, *pairs):
    text = open(path).read()
    for old, new in pairs:
        # Si cambia la plantilla de Godot conviene enterarse acá.
        assert text.count(old) == 1, f"{path}: no se encontró {old!r}"
        text = text.replace(old, new)
    open(path, "w").write(text)


dependencies = "".join(f'    implementation "{d}"\n' for d in os.environ["DEPS"].split())
patch("android/build/build.gradle", (
    '    implementation "androidx.fragment:fragment', dependencies + '    implementation "androidx.fragment:fragment'))
patch("android/build/config.gradle", ("compileSdk         : 35", f"compileSdk         : {os.environ['SDK']}"))
with open("android/build/gradle.properties", "a") as file:
    file.write(f"\nandroid.suppressUnsupportedCompileSdk={os.environ['SDK']}\n")
patch(
    "android/build/AndroidManifest.xml",
    # Godot todavía recibe el gesto "atrás" por el mecanismo anterior a Android 16.
    ('        android:allowBackup="false"\n',
     '        android:allowBackup="false"\n        android:enableOnBackInvokedCallback="false"\n'),
    ("    </application>", f"""        <meta-data
            android:name="org.godotengine.plugin.v2.MazeMonetization"
            android:value="com.gmatiascr62.mazeraiders.monetization.MazeMonetization" />
        <meta-data
            android:name="com.google.android.gms.ads.APPLICATION_ID"
            android:value="{os.environ['APP_ID']}" />

    </application>"""),
)
PY
echo "android/build listo (API $SDK, AdMob $ADS, Billing $BILLING)"
