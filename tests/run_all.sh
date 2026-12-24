#!/usr/bin/env bash
# Corre todas las pruebas en procesos paralelos. Uso: tests/run_all.sh [ruta a godot]
cd "$(dirname "$0")/.." || exit 1
godot="${1:-godot}"
logs=$(mktemp -d)
trap 'rm -rf "$logs"' EXIT
status=0
pids=()
for filter in skip=test_bots_ only=bots_level only=finish_small,only=finish_medium only=finish_large only=finish_giant; do
	(
		for part in ${filter//,/ }; do
			"$godot" --headless --path . -s tests/run_tests.gd -- "$part" || exit 1
		done
	) >"$logs/$filter" 2>&1 &
	pids+=($!)
done
for pid in "${pids[@]}"; do wait "$pid" || status=1; done
cat "$logs"/* | grep -v "^Godot Engine\|^$"
if grep -q "SCRIPT ERROR\|Parse Error" "$logs"/*; then status=1; fi
exit $status
