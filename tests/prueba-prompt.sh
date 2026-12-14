#!/usr/bin/env bash
# shellcheck disable=SC2034  # Las aserciones usan sus variables dentro de eval.
# Prompt: diseño de referencia byte a byte y recarga de .bashrc en un pty real (instalación temporal).
# Lo ejecuta: bash scripts/verify.sh --completo
set -uo pipefail
PRUEBAS=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
REPO=$PRUEBAS/.. S=$PRUEBAS
T=$(mktemp -d /tmp/tunning-prueba-prompt.XXXXXX)
bash "$REPO/setup.sh" --no-packages --profile debian --target-dir "$T" >/dev/null 2>&1 || { echo "instalación falló"; exit 1; }
ok=0 mal=0
SECCION=''
seccion() { SECCION=$1; }
afirmar() { if eval "$2"; then ok=$((ok+1)); else printf '  FALLA [%s] %s\n' "$SECCION" "$1"; mal=$((mal+1)); fi; }
ajustar() { sed -i "s/^export TUNNING_PROMPT=.*/export TUNNING_PROMPT=$1/" "$T/.config/tunning/settings.sh"; }
sesion() {  # ejecuta líneas en un bash interactivo con pty y deja el volcado en $T/volcado
    printf '%s\n' "$@" 'exit' > "$T/entrada"
    (cd "$T" && env -i HOME="$T" PATH="$S/starship-falso:/usr/bin:/bin" TERM=xterm-256color TUNNING_DEVUP_BOOT=0 HOSTNAME=equipo USER=yo \
        script -qec "bash --rcfile $T/.bashrc -i < $T/entrada" /dev/null) > "$T/salida" 2>&1
}
volcar='declare -p PROMPT_COMMAND PS0 PS2 STARSHIP_PROMPT_COMMAND 2>/dev/null > "$HOME/volcado"'
ajustar bash
sesion '. ~/.bashrc' '. ~/.bashrc' "$volcar"
afirmar 'Bash: tres cargas dejan un solo indicador y un history -a' 'grep -qx "declare -- PROMPT_COMMAND=\$'"'"'__construir_indicador\\\\nhistory -a'"'"'" "$T/volcado" && ! grep -q STARSHIP "$T/volcado"'
ajustar starship
sesion "$volcar" '. ~/.bashrc' '. ~/.bashrc' "$volcar"
afirmar 'Starship: PS0 con un solo gancho tras recargar' '[[ $(grep -o starship_preexec_ps0 "$T/volcado" | wc -l) == 1 ]]'
afirmar 'Starship: sin indicador Bash ni history -a doble' 'grep -qx "declare -- PROMPT_COMMAND=\$'"'"'starship_precmd\\\\nhistory -a'"'"'" "$T/volcado" && ! grep -q "STARSHIP_PROMPT_COMMAND" "$T/volcado"'
sesion "ajustar() { :; }" "sed -i 's/^export TUNNING_PROMPT=.*/export TUNNING_PROMPT=starship/' ~/.config/tunning/settings.sh" '. ~/.bashrc' \
       "sed -i 's/^export TUNNING_PROMPT=.*/export TUNNING_PROMPT=bash/' ~/.config/tunning/settings.sh" '. ~/.bashrc' "$volcar"
ajustar bash
sesion "sed -i 's/^export TUNNING_PROMPT=.*/export TUNNING_PROMPT=starship/' ~/.config/tunning/settings.sh" '. ~/.bashrc' \
       "sed -i 's/^export TUNNING_PROMPT=.*/export TUNNING_PROMPT=bash/' ~/.config/tunning/settings.sh" '. ~/.bashrc' "$volcar"
afirmar 'Bash → Starship → Bash: sin restos de Starship en PROMPT_COMMAND, PS0 ni PS2' 'grep -qx "declare -- PROMPT_COMMAND=\$'"'"'__construir_indicador\\\\nhistory -a'"'"'" "$T/volcado" && ! grep -q "STARSHIP\|starship" "$T/volcado"'
ajustar starship
sesion "sed -i 's/^export TUNNING_PROMPT=.*/export TUNNING_PROMPT=bash/' ~/.config/tunning/settings.sh" '. ~/.bashrc' \
       "sed -i 's/^export TUNNING_PROMPT=.*/export TUNNING_PROMPT=starship/' ~/.config/tunning/settings.sh" '. ~/.bashrc' "$volcar"
afirmar 'Starship → Bash → Starship: el indicador Bash no queda en STARSHIP_PROMPT_COMMAND' 'grep -qx "declare -- PROMPT_COMMAND=\$'"'"'starship_precmd\\\\nhistory -a'"'"'" "$T/volcado" && ! grep -q "__construir_indicador\|STARSHIP_PROMPT_COMMAND" "$T/volcado" && [[ $(grep -o starship_preexec_ps0 "$T/volcado" | wc -l) == 1 ]]'
# Gancho ajeno anterior a Terminal Tuning: se conserva y no se duplica.
ajustar bash; sed -i '1i PROMPT_COMMAND=gancho_ajeno; gancho_ajeno() { :; }' "$T/.bashrc"
sesion '. ~/.bashrc' "$volcar"
afirmar 'un prompt antiguo del .bashrc (gancho que reescribe PS1) no tapa el indicador' 'grep -qx "declare -- PROMPT_COMMAND=\$'"'"'__construir_indicador\\\\nhistory -a'"'"'" "$T/volcado"'
# Render del indicador Bash en el perfil debian, dentro de un repo Git.
git init -q "$T/repo" && git -C "$T/repo" -c user.name=x -c user.email=x@x commit -q --allow-empty -m x
sesion 'cd ~/repo' 'COLUMNS=80 __construir_indicador; printf "%s" "$__indicador_tunning_renderizado" | sed $'"'"'s/\001[^\002]*\002//g; s/\x1b\[[0-9;]*m//g'"'"' > ~/render'
afirmar 'sin glifos privados ni medios círculos' '! grep -qP "[\x{E000}-\x{F8FF}\x{F0000}-\x{FFFFD}◖◗]" "$T/render"'
afirmar 'misma separación identidad/directorio y directorio/rama' 'grep -q "yo@equipo   📂 ~/repo   🌿 master" "$T/render"'
afirmar 'reloj al final de la primera línea y ╰ ❯ en la segunda' 'head -1 "$T/render" | grep -qE "─ 🕒 [0-9]{2}:[0-9]{2} $" && sed -n 2p "$T/render" | grep -qx "╰ ❯ "'
# Diseño de referencia byte a byte: Nerd Font (WSL y Ubuntu), sin glifos (Debian) y cápsulas con emojis
# (Cloud Shell), con hora, usuario y ancho fijos. Si cambias el diseño a propósito, copia aquí la huella
# que muestra el fallo.
render() {
    env -i HOME="$T/referencia" PATH=/usr/bin:/bin TERM=xterm-256color LC_ALL=C.UTF-8 USER=yo TUNNING_EQUIPO=equipo TUNNING_PROFILE="$1" \
        bash -c 'date() { echo 07:47; }; cd "$HOME/repo"; . "$1"; COLUMNS=100; __construir_indicador; printf "%s" "$__indicador_tunning_renderizado"' _ "$REPO/configs/prompt-bash.sh"
}
git init -q -b trabajo "$T/referencia/repo" && git -C "$T/referencia/repo" -c user.name=x -c user.email=x@x -c commit.gpgsign=false commit -q --allow-empty -m x
for par in 'wsl 4322af736a484ee9c78bd137541910721302aa9c27cb05ae99a1b17d8625a4ad' 'debian e25ae6d6013e211ec2dd96c1d9adc620a1ce329295b3dfe4db1e18654f4338af' \
           'cloudshell ff3b049032b2a3fc8cd840efbbb7307f2d58d13dbf5c8a18b2e71c09043c6121'; do
    perfil=${par% *} esperado=${par#* }
    obtenido=$(render "$perfil" | sha256sum | cut -d ' ' -f 1)
    afirmar "prompt $perfil idéntico al de referencia (huella actual: $obtenido)" '[[ $obtenido == "$esperado" ]]'
done
# Cloud Shell: su terminal xterm.js dibuja las puntas U+E0B4/U+E0B6 sin la fuente; los demás glifos privados no.
afirmar 'Cloud Shell: solo las puntas redondeadas como glifos privados' \
    '[[ $(render cloudshell | LC_ALL=C.UTF-8 grep -oP "[\x{E000}-\x{F8FF}\x{F0000}-\x{FFFFD}]" | LC_ALL=C sort -u | tr -d "\n") == $'"'"'\xee\x82\xb4\xee\x82\xb6'"'"' ]]'

# Variantes de Starship y fastfetch que instala cada perfil sin Nerd Font.
bash "$REPO/setup.sh" --no-packages --profile debian --extras --target-dir "$T/debian-extras" >/dev/null 2>&1
bash "$REPO/setup.sh" --no-packages --profile cloudshell --target-dir "$T/cloud" >/dev/null 2>&1
afirmar 'Debian instala Starship y fastfetch sin glifos' \
    'cmp -s "$T/debian-extras/.config/starship.toml" "$REPO/configs/starship-sin-glifos.toml" && cmp -s "$T/debian-extras/.config/fastfetch/config.jsonc" "$REPO/configs/fastfetch-sin-glifos.jsonc"'
afirmar 'Cloud Shell instala las cápsulas y el logo de Google Cloud' \
    'cmp -s "$T/cloud/.config/starship.toml" "$REPO/configs/starship-cloudshell.toml" && cmp -s "$T/cloud/.config/fastfetch/config.jsonc" "$REPO/configs/fastfetch-cloudshell.jsonc"'

if ((mal)); then printf '%s: %s OK, %s fallos. Fixture: %s\n' "${0##*/}" "$ok" "$mal" "$T"; exit 1; fi
rm -rf -- "$T"; printf '%s: %s OK.\n' "${0##*/}" "$ok"
