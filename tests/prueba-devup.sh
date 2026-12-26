#!/usr/bin/env bash
# shellcheck disable=SC2034  # Las aserciones usan sus variables dentro de eval.
# devup con sudo, npm y las CLI de IA simulados: sin red y sin actualizar nada real.
# Lo ejecuta: bash scripts/verify.sh --completo
set -uo pipefail
PRUEBAS=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
E=$(mktemp -d /tmp/tunning-prueba-devup.XXXXXX)
ok=0 mal=0
afirmar() { if eval "$2"; then ok=$((ok+1)); else printf '  FALLA %s\n' "$1"; mal=$((mal+1)); fi; }
# El PATH solo tiene lo necesario: las CLI que ya tenga el equipo no entran en la prueba.
mkdir "$E/bin"
for herramienta in bash mkdir flock touch sed; do ln -s "$(command -v "$herramienta")" "$E/bin/"; done
for herramienta in sudo npm codex claude grok; do
    printf '#!/bin/sh\necho "%s $*" >> "%s/ordenes"\n[ ! -e "%s/falla-%s" ]\n' "$herramienta" "$E" "$E" "$herramienta" > "$E/bin/$herramienta"
    chmod +x "$E/bin/$herramienta"
done
correr() { : > "$E/ordenes"; env -i HOME="$E" PATH="$E/bin" bash "$PRUEBAS/../scripts/devup.sh" "$@" </dev/null >"$E/salida" 2>&1; }
ordenes() { paste -sd ';' "$E/ordenes"; }
CLI='npm install -g firebase-tools@latest;codex update;claude update;grok update'

correr -l; estado=$?
afirmar '-l actualiza Firebase, Codex, Claude Code y Grok, sin apt' '[[ $estado == 0 && $(ordenes) == "$CLI" ]]'
correr -y; estado=$?
afirmar '-y agrega apt y registra la fecha' '[[ $estado == 0 && $(ordenes) == "sudo apt update;sudo apt upgrade -y;sudo apt autoremove -y;$CLI" && -e $E/.cache/devup/last-update ]]'
touch "$E/falla-codex" "$E/falla-grok"; correr -l; estado=$?
afirmar 'una falla no detiene las demás y se nombra al final' '[[ $estado == 1 && $(ordenes) == "$CLI" ]] && grep -q "Fallaron: Codex Grok" "$E/salida"'
rm "$E"/falla-* "$E/bin/grok"; correr -l; estado=$?
afirmar 'sin Grok instalado, se omite con aviso' '[[ $estado == 0 && $(ordenes) == "${CLI%;grok update}" ]] && grep -q "Grok: .grok. no está instalado; se omite" "$E/salida"'
correr --help
afirmar 'la ayuda nombra Grok' 'grep -q "claude y grok" "$E/salida"'

if ((mal)); then printf '%s: %s OK, %s fallos. Fixture: %s\n' "${0##*/}" "$ok" "$mal" "$E"; exit 1; fi
rm -rf -- "$E"; printf '%s: %s OK.\n' "${0##*/}" "$ok"
