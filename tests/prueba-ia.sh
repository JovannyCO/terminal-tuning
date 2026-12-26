#!/usr/bin/env bash
# shellcheck disable=SC2034  # Las aserciones usan sus variables dentro de eval.
# Proveedores de IA en setup.sh, con curl y sudo simulados: sin red, sin apt y sin instalar nada real.
# Lo ejecuta: bash scripts/verify.sh --completo
set -uo pipefail
PRUEBAS=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
REPO=$PRUEBAS/..
E=$(mktemp -d /tmp/tunning-prueba-ia.XXXXXX)
ok=0 mal=0
SECCION=''
# Cada sección estrena destino y estado del simulador.
seccion() { SECCION=$1; D=$(mktemp -d "$E/destino.XXXXXX") IA_ESTADO=$(mktemp -d "$E/estado.XXXXXX"); }
afirmar() { if eval "$2"; then ok=$((ok+1)); else printf '  FALLA [%s] %s\n' "$SECCION" "$1"; mal=$((mal+1)); fi; }
# El perfil Cloud Shell, solo en el destino temporal, recorre la instalación completa sin claves de APT. HOME es otro
# que el destino: así no cuentan las CLI de IA que tenga el equipo en /usr/bin.
mkdir "$E/casa"
entorno() { env -i HOME="$E/casa" SHELL=/bin/bash TERM=xterm PATH="$PRUEBAS/ia-falso:/usr/bin:/bin" IA_ESTADO="$IA_ESTADO" CLOUD_SHELL=true "$@"; }
OPCIONES=(--prompt bash --no-extras --git-nombre 'Persona Prueba' --git-correo prueba@example.invalid)
correr() { entorno bash "$REPO/setup.sh" "${OPCIONES[@]}" --target-dir "$D" "$@" </dev/null >"$E/salida" 2>&1; }
correr_tty() {
    local respuestas=$1; shift
    printf '%b' "$respuestas" | entorno script -qec "$(printf '%q ' bash "$REPO/setup.sh" "${OPCIONES[@]}" --target-dir "$D" "$@")" /dev/null >"$E/salida" 2>&1
}
comandos() { local c r=''; for c in claude codex agy grok; do [[ ! -x $D/.local/bin/$c ]] || r+="$c "; done; printf '%s' "${r% }"; }
descargas() { cat "$IA_ESTADO/descargas" 2>/dev/null | wc -l; }
dice() { grep -qF -- "$1" "$E/salida"; }

seccion 'Pregunta: varios'
correr_tty '1, grok\n'; estado=$?
afirmar 'instala solo los elegidos, por número o por nombre' '[[ $estado == 0 && $(comandos) == "claude grok" && $(descargas) == 2 ]]'
afirmar 'ofrece los cuatro' 'dice "1) Claude Code" && dice "2) Codex" && dice "3) Antigravity" && dice "4) Grok"'
seccion 'Pregunta: todos'
correr_tty 'todos\n'; estado=$?
afirmar 'instala los cuatro' '[[ $estado == 0 && $(comandos) == "claude codex agy grok" ]]'
afirmar 'cada instalador usa su intérprete y Codex no pregunta' 'grep -qx "claude 1 bash" "$IA_ESTADO/ejecuciones" && grep -Eqx "codex 1 (sh|dash)" "$IA_ESTADO/ejecuciones"'
afirmar 'los instaladores ven ~/.local/bin en el PATH' '! grep -q "PATH sin" "$IA_ESTADO/ejecuciones"'
afirmar 'conserva lo que agregó un instalador a .bashrc' 'grep -qx "# bloque de agy" "$D/.bashrc"'
correr_tty ''; estado=$?
afirmar 'con todos instalados no pregunta ni descarga, y .bashrc sigue igual' '[[ $estado == 0 && $(descargas) == 4 && $(grep -cx "# bloque de agy" "$D/.bashrc") == 1 ]] && dice "ya instalado" && ! dice "Cuáles instalar"'
seccion 'Pregunta: Enter'
correr_tty '\n'; estado=$?
afirmar 'no instala ninguno y completa la configuración' '[[ $estado == 0 && -z $(comandos) && $(descargas) == 0 && -f $D/.config/tunning/settings.sh ]]'
seccion 'Pregunta: respuesta inválida'
correr_tty 'gpt\n2\n'; estado=$?
afirmar 'vuelve a preguntar' '[[ $estado == 0 && $(comandos) == codex ]] && dice "proveedor desconocido: gpt"'

seccion 'Sin terminal'
correr; estado=$?
afirmar 'sin --ia no pregunta ni instala' '[[ $estado == 0 && $(descargas) == 0 ]] && ! dice "Proveedores de IA"'
correr --ia codex,agy,codex; estado=$?
afirmar '--ia instala sin preguntar y sin repetir' '[[ $estado == 0 && $(comandos) == "codex agy" && $(descargas) == 2 ]] && ! dice "Cuáles instalar"'
correr --ia=ninguno; estado=$?
afirmar '--ia ninguno no instala' '[[ $estado == 0 && $(descargas) == 2 ]]'
correr --ia todos; estado=$?
afirmar 'los ya instalados se omiten' '[[ $estado == 0 && $(descargas) == 4 ]] && dice "Codex (OpenAI) ya está instalado"'

seccion 'Opciones que no escriben'
correr --ia claude,otro; estado=$?
afirmar 'un nombre desconocido se detiene antes de escribir' '[[ $estado != 0 && -z $(ls -A "$D") && ! -e $IA_ESTADO/sudo ]] && dice "proveedor desconocido: otro"'
correr --dry-run --ia claude,grok; estado=$?
afirmar '--dry-run los muestra sin descargar' '[[ $estado == 0 && -z $(ls -A "$D") && $(descargas) == 0 ]] && dice "IA: claude grok"'
correr --no-packages --ia claude; estado=$?
afirmar '--no-packages con --ia se rechaza' '[[ $estado != 0 && -z $(ls -A "$D") ]] && dice "incompatibles"'
correr_tty '' --no-packages; estado=$?
afirmar '--no-packages no pregunta' '[[ $estado == 0 && $(descargas) == 0 ]] && ! dice "Proveedores de IA"'

seccion 'Fallas'
touch "$IA_ESTADO/red-claude" "$IA_ESTADO/html-codex" "$IA_ESTADO/falla-antigravity"
correr --ia todos; estado=$?
afirmar 'los demás y la configuración se completan, con error al final' '[[ $estado == 1 && $(comandos) == grok && -f $D/.config/tunning/settings.sh ]] && dice "Configuración completa"'
afirmar 'dice cuáles fallaron' 'dice "no se instaló: Claude Code (Anthropic), Codex (OpenAI), Antigravity (Google)."'
afirmar 'no ejecuta una página en vez de un instalador' '! grep -q "^codex" "$IA_ESTADO/ejecuciones"'
rm "$IA_ESTADO"/{red,html,falla}-*; touch "$IA_ESTADO/vacio-claude"
correr --ia claude; estado=$?
afirmar 'un instalador que no deja su comando cuenta como falla' '[[ $estado == 1 ]] && dice "terminó sin dejar"'

seccion 'Detección en el PATH del usuario'
# Una función exportada responde por type, sin depender del equipo ni escribir en /mnt.
( type() { case $2 in claude) echo /opt/otro/claude ;; codex) echo /mnt/c/Users/yo/AppData/Roaming/npm/codex ;; *) return 1 ;; esac; }
  export -f type; HOME=$D bash "$REPO/scripts/install-ia.sh" elegir "$D" todos ) > "$E/salida" 2>/dev/null
afirmar 'fuera de ~/.local/bin cuenta; el de Windows, no' '[[ $(cat "$E/salida") == "codex antigravity grok" ]]'

if ((mal)); then printf '%s: %s OK, %s fallos. Fixture: %s\n' "${0##*/}" "$ok" "$mal" "$E"; exit 1; fi
rm -rf -- "$E"; printf '%s: %s OK.\n' "${0##*/}" "$ok"
