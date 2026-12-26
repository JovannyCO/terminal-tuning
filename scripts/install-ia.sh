#!/usr/bin/env bash
# CLI de proveedores de IA: el binario nativo, con el instalador oficial de cada uno, sin npm ni sudo.
# Uso: install-ia.sh elegir DESTINO [LISTA]   Escribe los id por instalar; sin LISTA, los pregunta.
#      install-ia.sh instalar DESTINO ID...   Termina con 1 si alguno falla; los demás se completan.
# LISTA: id separados por comas, «todos» o «ninguno». Los que ya están instalados se omiten.
set -Eeuo pipefail

# id|comando|nombre|intérprete|instalador, como los da la documentación oficial (verificada el 2026-12-26):
# code.claude.com/docs/en/setup, github.com/openai/codex, antigravity.google/docs/install, docs.x.ai/build/overview.
# Sumar un proveedor es agregar su línea. El instalador cambia con cada versión y no se fija su huella:
# cada uno comprueba el SHA del binario que descarga.
readonly PROVEEDORES=(
    'claude|claude|Claude Code (Anthropic)|bash|https://claude.ai/install.sh'
    'codex|codex|Codex (OpenAI)|sh|https://chatgpt.com/codex/install.sh'
    'antigravity|agy|Antigravity (Google)|bash|https://antigravity.google/cli/install.sh'
    'grok|grok|Grok (xAI)|bash|https://x.ai/cli/unified/install.sh'
)

avisar() { printf 'IA: %s\n' "$*" >&2; }

# Deja en id, comando, nombre, interprete y direccion el proveedor con ese número, id o comando.
leer_proveedor() {
    local buscado=$1 indice
    for indice in "${!PROVEEDORES[@]}"; do
        IFS='|' read -r id comando nombre interprete direccion <<< "${PROVEEDORES[indice]}"
        if [[ $buscado == "$id" || $buscado == "$comando" || $buscado == "$((indice + 1))" ]]; then return 0; fi
    done
    return 1
}

# Un destino alternativo solo cuenta lo suyo. En WSL, el PATH trae las CLI de Windows (/mnt/…): no cuentan.
esta_instalado() {
    local ruta
    if [[ -x $destino/.local/bin/$1 ]]; then return 0; fi
    [[ $destino == "$HOME" ]] || return 1
    while IFS= read -r ruta; do
        if [[ $ruta != /mnt/* ]]; then return 0; fi
    done < <(type -aP "$1")
    return 1
}

# Deja en seleccion los id de la lista, sin repetir; termina con 1 si alguno no existe.
interpretar_lista() {
    local lista=${1,,} elemento
    local -a elementos=()
    seleccion=()
    read -r -a elementos <<< "${lista//,/ }"
    case ${elementos[*]} in
        ''|ninguno) return 0 ;;
        todos) elementos=(); for elemento in "${!PROVEEDORES[@]}"; do elementos+=("$((elemento + 1))"); done ;;
    esac
    for elemento in "${elementos[@]}"; do
        leer_proveedor "$elemento" || { avisar "proveedor desconocido: $elemento."; return 1; }
        if [[ " ${seleccion[*]} " != *" $id "* ]]; then seleccion+=("$id"); fi
    done
}

preguntar() {
    local indice respuesta intento pendientes=0 marca
    printf 'Proveedores de IA (CLI oficial de cada uno, en ~/.local/bin):\n' >&2
    for indice in "${!PROVEEDORES[@]}"; do
        leer_proveedor "$((indice + 1))"
        marca=''
        if esta_instalado "$comando"; then marca=' · ya instalado'; else pendientes=$((pendientes + 1)); fi
        printf '  %s) %s: %s%s\n' "$((indice + 1))" "$nombre" "$comando" "$marca" >&2
    done
    seleccion=()
    if ((pendientes == 0)); then return 0; fi
    for intento in 1 2 3; do
        read -rep '  Cuáles instalar (números o nombres; «todos»; Enter, ninguno): ' respuesta || return 1
        if interpretar_lista "$respuesta"; then return 0; fi
    done
    return 1
}

elegir() {
    local elegido
    local -a por_instalar=()
    if (($#)); then interpretar_lista "$1" || return 1; else preguntar || return 1; fi
    for elegido in "${seleccion[@]}"; do
        leer_proveedor "$elegido"
        if esta_instalado "$comando"; then avisar "$nombre ya está instalado; se omite."; else por_instalar+=("$id"); fi
    done
    printf '%s\n' "${por_instalar[*]}"
}

# Con ~/.local/bin en el PATH, los instaladores no agregan su propio bloque a .bashrc.
instalar() {
    local elegido guion
    local -a listos=() fallidos=()
    directorio_descarga=$(mktemp -d)
    trap 'rm -rf -- "$directorio_descarga"' EXIT
    for elegido in "$@"; do
        leer_proveedor "$elegido" || { avisar "proveedor desconocido: $elegido."; return 1; }
        guion=$directorio_descarga/$id.sh
        printf '\n==> %s\n' "$nombre"
        if ! curl --fail --location --proto '=https' --silent --show-error --connect-timeout 15 --max-time 60 "$direccion" --output "$guion"; then
            avisar "no se pudo descargar $direccion."
        elif [[ $(head -n 1 -- "$guion" | tr -d '\0') != '#!'* ]]; then
            avisar "$direccion no devolvió un instalador."
        elif ! HOME=$destino PATH="$destino/.local/bin:$PATH" CODEX_NON_INTERACTIVE=1 "$interprete" "$guion" </dev/null; then
            avisar "falló el instalador de $nombre."
        elif [[ ! -x $destino/.local/bin/$comando ]]; then
            avisar "el instalador de $nombre terminó sin dejar $destino/.local/bin/$comando."
        else
            listos+=("$comando")
            continue
        fi
        fallidos+=("$nombre")
    done
    printf '\n'
    if ((${#listos[@]})); then printf 'IA lista: %s. Cada una pide iniciar sesión la primera vez que la abres.\n' "${listos[*]}"; fi
    if ((${#fallidos[@]})); then
        printf -v guion '%s, ' "${fallidos[@]}"
        avisar "no se instaló: ${guion%, }. Vuelve a ejecutar setup.sh para reintentarlo."
        return 1
    fi
}

(($# >= 2)) || { sed -n '3,5p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 2; }
accion=$1 destino=$2
shift 2
declare -a seleccion=()
case $accion in
    elegir) elegir "$@" ;;
    instalar) instalar "$@" ;;
    *) avisar "acción desconocida: $accion."; exit 2 ;;
esac
