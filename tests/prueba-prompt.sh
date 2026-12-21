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
# Sin Nerd Font (Debian y Cloud Shell), los únicos glifos privados son las puntas U+E0B4/U+E0B6: las dibujan
# xterm.js (Cloud Shell Editor) y las fuentes Powerline de la Terminal de ChromeOS. Escritas como bytes.
punta_izq=$'\xee\x82\xb6' punta_der=$'\xee\x82\xb4'
solo_puntas() { [[ $(LC_ALL=C.UTF-8 grep -oP '[\x{E000}-\x{F8FF}\x{F0000}-\x{FFFFD}]' | LC_ALL=C sort -u | tr -d '\n') == "$punta_der$punta_izq" ]]; }
# Render del indicador Bash en el perfil debian, dentro de un repo Git.
git init -q -b main "$T/repo" && git -C "$T/repo" -c user.name=x -c user.email=x@x commit -q --allow-empty -m x
sesion 'cd ~/repo' 'COLUMNS=80 __construir_indicador; printf "%s" "$__indicador_tunning_renderizado" | sed $'"'"'s/\001[^\002]*\002//g; s/\x1b\[[0-9;]*m//g'"'"' > ~/render'
afirmar 'solo las puntas redondeadas como glifos privados, sin medios círculos' 'solo_puntas < "$T/render" && ! grep -q "[◖◗]" "$T/render"'
afirmar 'identidad separada del directorio; directorio y rama unidos' 'grep -qF "yo@equipo $punta_der $punta_izq 📂 ~/repo $punta_der$punta_izq 🌿 main" "$T/render"'
afirmar 'reloj al final de la primera línea y ╰ ❯ en la segunda' 'head -1 "$T/render" | grep -qE "─$punta_izq 🕒 [0-9]{2}:[0-9]{2} $punta_der\$" && sed -n 2p "$T/render" | grep -qx "╰ ❯ "'
# Diseño de referencia byte a byte: Nerd Font (TUNNING_ICONOS=nerd o ausente en WSL y Ubuntu) y cápsulas con emojis
# (Debian, Cloud Shell y TUNNING_ICONOS=emoji),
# con hora, usuario y ancho fijos. Si cambias el diseño a propósito, copia aquí la huella que muestra el fallo.
render() {
    env -i HOME="$T/referencia" PATH=/usr/bin:/bin TERM=xterm-256color LC_ALL=C.UTF-8 USER=yo TUNNING_EQUIPO=equipo TUNNING_PROFILE="$1" TUNNING_ICONOS="${2:-}" \
        bash -c 'date() { echo 07:47; }; cd "$HOME/repo"; . "$1"; COLUMNS=100; __construir_indicador; printf "%s" "$__indicador_tunning_renderizado"' _ "$REPO/configs/prompt-bash.sh"
}
git init -q -b trabajo "$T/referencia/repo" && git -C "$T/referencia/repo" -c user.name=x -c user.email=x@x -c commit.gpgsign=false commit -q --allow-empty -m x
for par in 'wsl 4322af736a484ee9c78bd137541910721302aa9c27cb05ae99a1b17d8625a4ad' 'debian ff3b049032b2a3fc8cd840efbbb7307f2d58d13dbf5c8a18b2e71c09043c6121' \
           'cloudshell ff3b049032b2a3fc8cd840efbbb7307f2d58d13dbf5c8a18b2e71c09043c6121'; do
    perfil=${par% *} esperado=${par#* }
    obtenido=$(render "$perfil" | sha256sum | cut -d ' ' -f 1)
    afirmar "prompt $perfil idéntico al de referencia (huella actual: $obtenido)" '[[ $obtenido == "$esperado" ]]'
done
afirmar 'Cloud Shell: solo las puntas redondeadas como glifos privados' 'render cloudshell | solo_puntas'
# WSL con TUNNING_ICONOS=emoji (su valor predeterminado): las mismas cápsulas con emojis que Debian y Cloud Shell.
afirmar 'WSL con emojis: idéntico a Debian y Cloud Shell' '[[ $(render wsl emoji | sha256sum | cut -d " " -f 1) == ff3b049032b2a3fc8cd840efbbb7307f2d58d13dbf5c8a18b2e71c09043c6121 ]]'
afirmar 'Debian ignora TUNNING_ICONOS=nerd: su terminal no tiene Nerd Font' '[[ $(render debian nerd | sha256sum | cut -d " " -f 1) == ff3b049032b2a3fc8cd840efbbb7307f2d58d13dbf5c8a18b2e71c09043c6121 ]]'

# Preferencia de íconos: predeterminada por perfil y conservada al reinstalar.
iconos_guardados() { grep -x "export TUNNING_ICONOS=$2" "$T/$1/.config/tunning/settings.sh" >/dev/null; }
# Sin la fuente lista (y sin instalar paquetes) se usan emojis; con ella, Nerd Font. Un destino de prueba
# WSL nunca toca Windows, así que queda en emojis.
bash "$REPO/setup.sh" --no-packages --profile wsl --target-dir "$T/wsl" >/dev/null 2>&1
bash "$REPO/setup.sh" --no-packages --profile ubuntu --target-dir "$T/ubuntu" >/dev/null 2>&1
afirmar 'sin la fuente Nerd: emojis en WSL, Ubuntu y Debian' 'iconos_guardados wsl emoji && iconos_guardados ubuntu emoji && iconos_guardados . emoji'
mkdir -p "$T/ubuntu/.local/share/fonts/JetBrainsMonoNerdFont"
for estilo in Regular Bold Italic BoldItalic; do : > "$T/ubuntu/.local/share/fonts/JetBrainsMonoNerdFont/JetBrainsMonoNerdFontMono-$estilo.ttf"; done
bash "$REPO/setup.sh" --no-packages --profile ubuntu --target-dir "$T/ubuntu" >/dev/null 2>&1
afirmar 'Ubuntu con la fuente Nerd instalada: íconos Nerd Font automáticos' 'iconos_guardados ubuntu nerd && grep -qx "export TUNNING_ICONOS_ORIGEN=auto" "$T/ubuntu/.config/tunning/settings.sh"'
bash "$REPO/setup.sh" --no-packages --profile ubuntu --iconos emoji --target-dir "$T/ubuntu" >/dev/null 2>&1
bash "$REPO/setup.sh" --no-packages --profile ubuntu --target-dir "$T/ubuntu" >/dev/null 2>&1
afirmar 'Ubuntu: --iconos emoji explícito se conserva aunque la fuente esté instalada' 'iconos_guardados ubuntu emoji && grep -qx "export TUNNING_ICONOS_ORIGEN=usuario" "$T/ubuntu/.config/tunning/settings.sh"'
bash "$REPO/setup.sh" --no-packages --profile wsl --iconos nerd --extras --target-dir "$T/wsl" >/dev/null 2>&1
bash "$REPO/setup.sh" --no-packages --profile wsl --target-dir "$T/wsl" >/dev/null 2>&1
afirmar 'WSL: --iconos nerd se conserva al reinstalar e instala Starship y fastfetch Nerd Font' \
    'iconos_guardados wsl nerd && cmp -s "$T/wsl/.config/starship.toml" "$REPO/configs/starship.toml" && cmp -s "$T/wsl/.config/fastfetch/config.jsonc" "$REPO/configs/fastfetch.jsonc"'
bash "$REPO/setup.sh" --no-packages --profile wsl --iconos=emoji --target-dir "$T/wsl" >/dev/null 2>&1
afirmar 'WSL con emojis instala Starship y fastfetch sin glifos' \
    'iconos_guardados wsl emoji && cmp -s "$T/wsl/.config/starship.toml" "$REPO/configs/starship-sin-glifos.toml" && cmp -s "$T/wsl/.config/fastfetch/config.jsonc" "$REPO/configs/fastfetch-sin-glifos.jsonc"'
afirmar 'Debian y Cloud Shell rechazan --iconos nerd; un valor inválido se rechaza' \
    '! bash "$REPO/setup.sh" --no-packages --profile debian --iconos nerd --target-dir "$T/rechazo" >/dev/null 2>&1 && ! bash "$REPO/setup.sh" --no-packages --profile cloudshell --iconos nerd --target-dir "$T/rechazo" >/dev/null 2>&1 && ! bash "$REPO/setup.sh" --no-packages --profile wsl --iconos x --target-dir "$T/rechazo" >/dev/null 2>&1 && [[ ! -e $T/rechazo/.bashrc ]]'

# Variantes de Starship y fastfetch que instala cada perfil sin Nerd Font.
bash "$REPO/setup.sh" --no-packages --profile debian --extras --target-dir "$T/debian-extras" >/dev/null 2>&1
bash "$REPO/setup.sh" --no-packages --profile cloudshell --target-dir "$T/cloud" >/dev/null 2>&1
afirmar 'Debian instala Starship con cápsulas y fastfetch con el logo del sistema' \
    'cmp -s "$T/debian-extras/.config/starship.toml" "$REPO/configs/starship-sin-glifos.toml" && cmp -s "$T/debian-extras/.config/fastfetch/config.jsonc" "$REPO/configs/fastfetch-sin-glifos.jsonc"'
# Un editor que borre el área de uso privado dejaría las claves con un espacio inicial.
afirmar 'fastfetch Nerd Font: cada clave lleva su ícono' '! grep -q "\"key\": \" " "$REPO/configs/fastfetch.jsonc"'
afirmar 'Cloud Shell instala las cápsulas y el logo de Google Cloud' \
    'cmp -s "$T/cloud/.config/starship.toml" "$REPO/configs/starship-sin-glifos.toml" && cmp -s "$T/cloud/.config/fastfetch/config.jsonc" "$REPO/configs/fastfetch-cloudshell.jsonc"'

# Identidad Git: opciones sin terminal, conservación de lo existente y preguntas con terminal.
mkdir -p "$T/git"; printf '[user]\n\tname = Nombre Previo\n\temail = previo@example.invalid\n\tsigningkey = ABCDEF\n[commit]\n\tgpgsign = true\n' > "$T/git/.gitconfig"
dato_git() { git config --file "$T/git/.gitconfig" --get "$1"; }
bash "$REPO/setup.sh" --no-packages --profile ubuntu --target-dir "$T/git" >/dev/null 2>&1
afirmar 'sin opciones ni terminal conserva nombre, correo y firma' '[[ $(dato_git user.name) == "Nombre Previo" && $(dato_git user.email) == previo@example.invalid && $(dato_git user.signingkey) == ABCDEF && $(dato_git commit.gpgsign) == true ]]'
bash "$REPO/setup.sh" --no-packages --profile ubuntu --target-dir "$T/git" --git-nombre '💡 Nombre Nuevo' --git-correo=nuevo@Example.CO >/dev/null 2>&1
afirmar '--git-nombre y --git-correo cambian solo la identidad' '[[ $(dato_git user.name) == "💡 Nombre Nuevo" && $(dato_git user.email) == nuevo@Example.CO && $(dato_git user.signingkey) == ABCDEF ]]'
cp "$T/git/.gitconfig" "$T/git/antes"
afirmar 'correo o nombre inválidos se rechazan sin tocar el destino' '! bash "$REPO/setup.sh" --no-packages --profile ubuntu --target-dir "$T/git" --git-correo sin-arroba >/dev/null 2>&1 && ! bash "$REPO/setup.sh" --no-packages --profile ubuntu --target-dir "$T/git" --git-nombre "a<b" >/dev/null 2>&1 && cmp -s "$T/git/antes" "$T/git/.gitconfig"'
instalar_tty() { printf '%b' "$1" | script -qec "$(printf '%q ' bash "$REPO/setup.sh" --no-packages --profile ubuntu --target-dir "$T/git")" /dev/null > "$T/git/salida" 2>&1; }
instalar_tty '\n\n'
afirmar 'con terminal pregunta y Enter conserva los valores actuales' 'grep -q "Nombre \[💡 Nombre Nuevo\]" "$T/git/salida" && grep -q "Correo \[nuevo@Example.CO\]" "$T/git/salida" && cmp -s "$T/git/antes" "$T/git/.gitconfig"'
instalar_tty 'Otra Persona\nmal\notra@example.invalid\n'
afirmar 'con terminal guarda lo escrito y repite la pregunta ante un correo inválido' '[[ $(dato_git user.name) == "Otra Persona" && $(dato_git user.email) == otra@example.invalid ]] && grep -q "Valor no válido" "$T/git/salida"'

# Windows Terminal: solo cambia la fuente del perfil WSL de la distribución, con respaldo.
fuente_nerd() { bash "$REPO/scripts/install-nerd-font.sh" perfil-terminal "$@" 2>/dev/null; }
mkdir -p "$T/wt"
cat > "$T/wt/settings.json" <<'JSON'
{"$schema": "https://aka.ms/terminal-profiles-schema", "defaultProfile": "{x}", "copyOnSelect": true,
 "profiles": {"defaults": {"opacity": 80}, "list": [
   {"name": "Windows PowerShell", "guid": "{p}"},
   {"name": "Ubuntu-26.04", "guid": "{x}", "source": "Microsoft.WSL", "colorScheme": "Material MD3", "font": {"size": 14}, "fontFace": "Cascadia Mono"},
   {"name": "Ubuntu-26.04", "guid": "{y}", "source": "Otro"}]},
 "schemes": [{"name": "Material MD3", "background": "#1C1B1F"}]}
JSON
cp "$T/wt/settings.json" "$T/wt/original.json"
fuente_nerd "$T/wt/settings.json" Ubuntu-26.04
afirmar 'Windows Terminal: el perfil WSL recibe la fuente y conserva su tamaño y colores' \
    'python3 -I -c "import json,sys; d=json.load(open(sys.argv[1])); p=d[\"profiles\"][\"list\"]; assert p[1][\"font\"]=={\"size\":14,\"face\":\"JetBrainsMono Nerd Font Mono\"} and \"fontFace\" not in p[1] and p[1][\"colorScheme\"]==\"Material MD3\" and \"font\" not in p[0] and \"font\" not in p[2] and d[\"profiles\"][\"defaults\"]=={\"opacity\":80} and d[\"schemes\"] and d[\"copyOnSelect\"]" "$T/wt/settings.json"'
afirmar 'Windows Terminal: respaldo idéntico al original' 'ls "$T"/wt/settings.json.tunning-*.bak >/dev/null && cmp -s "$T"/wt/settings.json.tunning-*.bak "$T/wt/original.json"'
fuente_nerd "$T/wt/settings.json" Ubuntu-26.04
afirmar 'Windows Terminal: reinstalar no crea otro respaldo' '[[ $(ls "$T"/wt/settings.json.tunning-*.bak | wc -l) == 1 ]]'
afirmar 'Windows Terminal: sin el perfil de la distribución, falla sin escribir' '! fuente_nerd "$T/wt/original.json" Debian && cmp -s "$T/wt/original.json" "$T"/wt/settings.json.tunning-*.bak'
printf '// comentario\n{"profiles": {"list": [{"name": "Ubuntu-26.04", "source": "Microsoft.WSL"}]}}\n' > "$T/wt/comentado.json"; cp "$T/wt/comentado.json" "$T/wt/comentado.orig"
afirmar 'Windows Terminal: un settings.json con comentarios no se modifica' '! fuente_nerd "$T/wt/comentado.json" Ubuntu-26.04 && cmp -s "$T/wt/comentado.json" "$T/wt/comentado.orig" && ! ls "$T"/wt/comentado.json.tunning-* >/dev/null 2>&1'

if ((mal)); then printf '%s: %s OK, %s fallos. Fixture: %s\n' "${0##*/}" "$ok" "$mal" "$T"; exit 1; fi
rm -rf -- "$T"; printf '%s: %s OK.\n' "${0##*/}" "$ok"
