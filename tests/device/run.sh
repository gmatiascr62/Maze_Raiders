#!/usr/bin/env bash
# Instala el APK del recorrido, cierra el anuncio con "atrás" y revisa el registro.
set -u
app=com.gmatiascr62.mazeraiders
out=build/device
mkdir -p "$out"
adb install -r "$1" || exit 1
adb logcat -c
adb shell monkey -p "$app" -c android.intent.category.LAUNCHER 1 > /dev/null
log() { adb logcat -d; }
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
	sleep 5
	adb shell input keyevent KEYCODE_BACK
done
sleep 6
shot menu
log > "$out/logcat.txt"
grep -hE "CHECK|MazeMonetization|FATAL EXCEPTION|SCRIPT ERROR|USER ERROR" "$out/logcat.txt" | cut -c1-300
grep -q "AdActivity" "$out/actividad.txt" || { echo "No se vio el anuncio en pantalla"; exit 1; }
grep -q "CHECK fin" "$out/logcat.txt" && ! grep -qE "CHECK FALLA|FATAL EXCEPTION" "$out/logcat.txt"
