#!/usr/bin/env bash
# Instala el APK del recorrido, cierra el anuncio con "atrás" y revisa el registro.
set -u
app=com.gmatiascr62.mazeraiders
out=build/device
mkdir -p "$out"
adb install -r "$1" || exit 1
# Sin el cartel "Viendo en pantalla completa", que tapa el anuncio.
adb shell settings put secure immersive_mode_confirmations confirmed
adb logcat -c
adb shell monkey -p "$app" -c android.intent.category.LAUNCHER 1 > /dev/null
log() { adb logcat -d; }
# Toca la X del anuncio; si no la encuentra, prueba con "atrás".
close_ad() {
	adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1
	adb exec-out cat /sdcard/ui.xml > "$out/ui.xml"
	read -r x y < <(python3 -I - "$out/ui.xml" <<-'PY'
		import re, sys
		for node in re.findall(r"<node [^>]*>", open(sys.argv[1], errors="ignore").read()):
		    label = " ".join(re.findall(r'(?:text|content-desc|resource-id)="([^"]*)"', node))
		    if re.search(r"close|dismiss|skip", label, re.I):
		        a, b, c, d = map(int, re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', node).groups())
		        print((a + c) // 2, (b + d) // 2)
		        break
	PY
	)
	echo "Cerrar anuncio en: ${x:-atrás} ${y:-}"
	if [ -n "${x:-}" ]; then adb shell input tap "$x" "$y"; else adb shell input keyevent KEYCODE_BACK; fi
}
shot() { adb exec-out screencap -p > "$out/$1.png"; }
for i in $(seq 90); do
	sleep 2
	log > "$out/logcat.txt"
	if grep -q "CHECK info mostrando anuncio" "$out/logcat.txt"; then break; fi
	if grep -qE "CHECK fin|FATAL EXCEPTION" "$out/logcat.txt"; then break; fi
done
sleep 6
shot anuncio
adb shell dumpsys activity activities | grep -m1 -E "topResumedActivity|ResumedActivity" | tee "$out/actividad.txt"
for i in $(seq 12); do
	log > "$out/logcat.txt"
	grep -q "CHECK fin" "$out/logcat.txt" && break
	sleep 4
	close_ad
done
sleep 6
shot menu
log > "$out/logcat.txt"
grep -hE "CHECK|MazeMonetization|FATAL EXCEPTION|SCRIPT ERROR|USER ERROR" "$out/logcat.txt" | cut -c1-300
# Las capturas van también al registro, en miniatura.
for name in anuncio menu; do
	echo "IMAGEN $name $(convert "$out/$name.png" -resize 640x -quality 60 jpg:- | base64 -w0)"
done
grep -q "AdActivity" "$out/actividad.txt" || { echo "No se vio el anuncio en pantalla"; exit 1; }
grep -q "CHECK fin" "$out/logcat.txt" && ! grep -qE "CHECK FALLA|FATAL EXCEPTION" "$out/logcat.txt"
