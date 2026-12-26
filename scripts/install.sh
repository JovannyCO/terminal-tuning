#!/usr/bin/env bash
# Instala configuraciones; --target-dir permite preparar otro destino.
set -Eeuo pipefail

DIRECTORIO_REPOSITORIO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
# Delimitan el bloque gestionado en .bashrc.
MARCADOR_INICIO='# === TUNNING TERMINAL SETUP - MATERIAL MD3 ==='
MARCADOR_FIN='## FIN TUNNING TERMINAL SETUP ##'
directorio_preparacion=''
restauracion_habilitada=false
declare -a rutas_destino=() archivos_origen=() permisos=() archivos_modificados=()

detener_con_error() { printf 'Error: %s\n' "$*" >&2; exit 1; }

limpiar_temporales() {
    local codigo_salida=$?
    trap - ERR
    if [[ -n $directorio_preparacion ]]; then rm -rf -- "$directorio_preparacion"; fi
    return "$codigo_salida"
}

escribir_archivo_atomico() {
    local ruta_destino=$1 archivo_origen=$2 permiso=$3 directorio_padre archivo_temporal codigo_salida
    directorio_padre=$(dirname -- "$ruta_destino")
    mkdir -p -- "$directorio_padre" || return
    archivo_temporal=$(mktemp "$directorio_padre/.tunning-XXXXXX") || return
    if cp -- "$archivo_origen" "$archivo_temporal" && chmod "$permiso" "$archivo_temporal" && mv -fT -- "$archivo_temporal" "$ruta_destino"; then
        return 0
    else
        codigo_salida=$?
        rm -f -- "$archivo_temporal"
        return "$codigo_salida"
    fi
}

# Si falla una escritura, devuelve los archivos ya escritos a su versión anterior,
# guardada solo durante la ejecución en el directorio temporal.
restaurar_archivos() {
    local indice ruta_destino archivo_anterior restauracion_fallida=false
    for ((indice=${#archivos_modificados[@]} - 1; indice >= 0; indice--)); do
        ruta_destino=${archivos_modificados[indice]}
        archivo_anterior="$directorio_preparacion/anteriores/${ruta_destino#"$directorio_destino"/}"
        if [[ -L $archivo_anterior ]]; then
            rm -f -- "$ruta_destino" && cp -a --no-dereference -- "$archivo_anterior" "$ruta_destino" || restauracion_fallida=true
        elif [[ -e $archivo_anterior ]]; then
            escribir_archivo_atomico "$ruta_destino" "$archivo_anterior" "$(stat -c '%a' -- "$archivo_anterior")" || restauracion_fallida=true
        else
            rm -f -- "$ruta_destino" || restauracion_fallida=true
        fi
    done
    if [[ $restauracion_fallida == true ]]; then
        printf 'Error: la restauración está incompleta; las versiones anteriores quedan en %s\n' "$directorio_preparacion/anteriores" >&2
        directorio_preparacion=''
    else
        printf 'Se restauraron los archivos modificados.\n' >&2
    fi
}

manejar_error() {
    local codigo_salida=$1
    trap - ERR INT TERM
    set +e
    if [[ $restauracion_habilitada == true ]]; then restaurar_archivos; fi
    printf 'Error: no se completó la instalación (código %s).\n' "$codigo_salida" >&2
    exit "$codigo_salida"
}
trap limpiar_temporales EXIT
trap 'manejar_error "$?"' ERR
trap 'manejar_error 130' INT
trap 'manejar_error 143' TERM

mostrar_ayuda() {
    cat <<'AYUDA'
Uso: bash setup.sh [opciones]
  --profile auto|wsl|ubuntu|debian|cloudshell  Detectar el entorno (predeterminado: auto).
  --prompt bash|starship              Seleccionar el indicador de la terminal.
  --iconos emoji|nerd                 Fijar los íconos del prompt. Sin la opción: nerd cuando
                                     JetBrainsMono Nerd Font queda lista (se instala con los
                                     paquetes en WSL y Ubuntu) y emoji si no.
  --extras                           Activar eza y fastfetch además de Starship.
  --no-extras                        Desactivar extras; requiere el indicador Bash.
  --git-nombre NOMBRE                Nombre global de Git (con terminal se pregunta).
  --git-correo CORREO                Correo global de Git (con terminal se pregunta).
  --ia LISTA                         Proveedores de IA por instalar (con terminal se pregunta):
                                     claude,codex,antigravity,grok, «todos» o «ninguno».
  --no-packages                      Solo instalar configuración y comandos.
  --target-dir RUTA                   Preparar un destino alternativo.
  --dry-run                          Mostrar cambios sin escribir el destino.
  -h, --help                         Mostrar esta ayuda.
AYUDA
}

perfil_solicitado=auto
indicador_solicitado=''
iconos_solicitados=''
nombre_git_solicitado=''
correo_git_solicitado=''
extras_solicitados=''
ia_solicitada=''
omitir_paquetes=false
simular_instalacion=false
destino_solicitado=''
while (($#)); do
    case $1 in
        -h|--help) mostrar_ayuda; exit 0 ;;
        --profile|--prompt|--iconos|--git-nombre|--git-correo|--ia|--target-dir)
            opcion=$1
            (($# >= 2)) && [[ -n $2 && $2 != --* ]] || detener_con_error "$opcion requiere un valor."
            case $opcion in
                --profile) perfil_solicitado=$2 ;;
                --prompt) indicador_solicitado=$2 ;;
                --iconos) iconos_solicitados=$2 ;;
                --git-nombre) nombre_git_solicitado=$2 ;;
                --git-correo) correo_git_solicitado=$2 ;;
                --ia) ia_solicitada=$2 ;;
                --target-dir) destino_solicitado=$2 ;;
            esac
            shift 2 ;;
        --profile=*) perfil_solicitado=${1#*=}; shift ;;
        --prompt=*) indicador_solicitado=${1#*=}; [[ -n $indicador_solicitado ]] || detener_con_error '--prompt requiere un valor.'; shift ;;
        --iconos=*) iconos_solicitados=${1#*=}; [[ -n $iconos_solicitados ]] || detener_con_error '--iconos requiere un valor.'; shift ;;
        --git-nombre=*) nombre_git_solicitado=${1#*=}; [[ -n $nombre_git_solicitado ]] || detener_con_error '--git-nombre requiere un valor.'; shift ;;
        --git-correo=*) correo_git_solicitado=${1#*=}; [[ -n $correo_git_solicitado ]] || detener_con_error '--git-correo requiere un valor.'; shift ;;
        --ia=*) ia_solicitada=${1#*=}; [[ -n $ia_solicitada ]] || detener_con_error '--ia requiere un valor.'; shift ;;
        --target-dir=*) destino_solicitado=${1#*=}; [[ -n $destino_solicitado ]] || detener_con_error '--target-dir requiere un valor.'; shift ;;
        --extras)
            [[ $extras_solicitados != false ]] || detener_con_error '--extras y --no-extras son incompatibles.'
            extras_solicitados=true; shift ;;
        --no-extras)
            [[ $extras_solicitados != true ]] || detener_con_error '--extras y --no-extras son incompatibles.'
            extras_solicitados=false; shift ;;
        --no-packages) omitir_paquetes=true; shift ;;
        --dry-run) simular_instalacion=true; shift ;;
        *) detener_con_error "Opción desconocida: $1. Usa --help." ;;
    esac
done
case $perfil_solicitado in auto|wsl|ubuntu|debian|cloudshell) ;; *) detener_con_error "--profile: valor inválido: $perfil_solicitado." ;; esac
case $iconos_solicitados in ''|emoji|nerd) ;; *) detener_con_error "--iconos: valor inválido: $iconos_solicitados." ;; esac
case $indicador_solicitado in ''|bash|starship) ;; *) detener_con_error "--prompt: valor inválido: $indicador_solicitado." ;; esac
[[ -z $ia_solicitada || $omitir_paquetes != true ]] || detener_con_error '--ia y --no-packages son incompatibles.'

for herramienta_necesaria in git realpath mktemp cp mv chmod mkdir cmp cat stat rm date dirname uname; do
    command -v "$herramienta_necesaria" >/dev/null || detener_con_error "Se requiere el comando $herramienta_necesaria."
done

detectar_perfil() {
    local archivo_version_sistema=/etc/os-release linea distribucion_sistema='' version_distribucion='' valor version_nucleo
    if [[ -n ${CLOUD_SHELL:-} || -e /google/devshell/bashrc.google ]]; then
        perfil_detectado=cloudshell
        return
    fi
    [[ -r $archivo_version_sistema ]] || archivo_version_sistema=/usr/lib/os-release
    [[ -r $archivo_version_sistema ]] || detener_con_error 'No se pudo identificar el sistema operativo.'
    while IFS= read -r linea || [[ -n $linea ]]; do
        case $linea in
            ID=*|VERSION_ID=*)
                valor=${linea#*=}
                if [[ $valor == \"*\" || $valor == \'*\' ]]; then valor=${valor:1:${#valor}-2}; fi
                case $linea in ID=*) distribucion_sistema=$valor ;; VERSION_ID=*) version_distribucion=$valor ;; esac ;;
        esac
    done < "$archivo_version_sistema"
    case $distribucion_sistema/$version_distribucion in
        ubuntu/26.04) perfil_detectado=ubuntu ;;
        # Debian 13 es el contenedor Linux de ChromeOS: su Terminal no tiene Nerd Font.
        debian/13) perfil_detectado=debian ;;
        *) detener_con_error 'Este instalador requiere Ubuntu 26.04, Debian 13 o Google Cloud Shell.' ;;
    esac
    version_nucleo=$(uname -r)
    if [[ ${version_nucleo,,} == *microsoft* ]]; then perfil_detectado=wsl; fi
}

# Analiza palabras literales sin evaluar variables, sustituciones ni comandos.
leer_palabras_literales() {
    local texto=$1 indice caracter siguiente_caracter palabra='' comilla='' palabra_iniciada=false
    palabras=()
    for ((indice=0; indice<${#texto}; indice++)); do
        caracter=${texto:indice:1}
        if [[ $comilla == "'" ]]; then
            if [[ $caracter == "'" ]]; then comilla=''; else palabra+=$caracter; fi
        elif [[ $caracter == \\ ]]; then
            ((indice + 1 < ${#texto})) || return 1
            ((indice+=1))
            siguiente_caracter=${texto:indice:1}
            if [[ $comilla == '"' && $siguiente_caracter != '$' && $siguiente_caracter != '`' && $siguiente_caracter != '"' && $siguiente_caracter != \\ ]]; then palabra+='\'; fi
            palabra+=$siguiente_caracter
            palabra_iniciada=true
        elif [[ $comilla == '"' ]]; then
            if [[ $caracter == '"' ]]; then comilla=''; else palabra+=$caracter; fi
        elif [[ $caracter == "'" || $caracter == '"' ]]; then
            comilla=$caracter
            palabra_iniciada=true
        elif [[ $caracter == '#' ]]; then
            break
        elif [[ $caracter == ' ' || $caracter == $'\t' || $caracter == $'\r' ]]; then
            if [[ $palabra_iniciada == true ]]; then palabras+=("$palabra"); palabra=''; palabra_iniciada=false; fi
        else
            palabra+=$caracter
            palabra_iniciada=true
        fi
    done
    [[ -z $comilla ]] || return 1
    if [[ $palabra_iniciada == true ]]; then palabras+=("$palabra"); fi
}

declare -A preferencias_guardadas=()
declare -a palabras=()
leer_preferencias_guardadas() {
    local ruta_archivo=$1 numero_linea=0 linea clave valor
    [[ -e $ruta_archivo ]] || return 0
    [[ -f $ruta_archivo && -r $ruta_archivo ]] || detener_con_error "No se puede leer el archivo de preferencias: $ruta_archivo."
    while IFS= read -r linea || [[ -n $linea ]]; do
        ((numero_linea+=1))
        leer_palabras_literales "$linea" || detener_con_error "$ruta_archivo:$numero_linea: comillas o escape sin cierre."
        ((${#palabras[@]})) || continue
        if [[ ${palabras[0]} == export ]]; then palabras=("${palabras[@]:1}"); fi
        ((${#palabras[@]} == 1)) && [[ ${palabras[0]} == *=* ]] || detener_con_error "$ruta_archivo:$numero_linea: se esperaba una preferencia literal."
        clave=${palabras[0]%%=*}
        valor=${palabras[0]#*=}
        case "$clave=$valor" in
            TUNNING_PROFILE=*) continue ;; # El perfil siempre se detecta: el guardado no cuenta.
            TUNNING_PROMPT=bash|TUNNING_PROMPT=starship|TUNNING_EXTRAS=true|TUNNING_EXTRAS=false|TUNNING_ICONOS=emoji|TUNNING_ICONOS=nerd|TUNNING_ICONOS_ORIGEN=auto|TUNNING_ICONOS_ORIGEN=usuario) ;;
            *) detener_con_error "$ruta_archivo:$numero_linea: preferencia desconocida o inválida." ;;
        esac
        [[ ! -v preferencias_guardadas[$clave] ]] || detener_con_error "$ruta_archivo:$numero_linea: preferencia repetida."
        preferencias_guardadas[$clave]=$valor
    done < "$ruta_archivo"
}

proteger_literal_bash() {
    local valor=$1
    if [[ $valor =~ ^[a-zA-Z0-9_/@%+=:,.-]+$ ]]; then
        printf '%s' "$valor"
    else
        valor=${valor//\'/\'\\\'\'}
        printf "'%s'" "$valor"
    fi
}

preparar_archivo_bashrc() {
    local ruta_archivo=$1 linea linea_sin_espacios dentro_del_bloque=false contenido_ajeno=''
    : > "$directorio_preparacion/bashrc-contenido_ajeno"
    if [[ -e $ruta_archivo ]]; then
        [[ -f $ruta_archivo && -r $ruta_archivo ]] || detener_con_error "No se puede leer el archivo de Bash: $ruta_archivo."
        while IFS= read -r linea || [[ -n $linea ]]; do
            linea_sin_espacios=${linea#"${linea%%[![:space:]]*}"}
            linea_sin_espacios=${linea_sin_espacios%"${linea_sin_espacios##*[![:space:]]}"}
            if [[ $linea_sin_espacios == "$MARCADOR_INICIO" ]]; then
                [[ $dentro_del_bloque == false ]] || detener_con_error '.bashrc contiene bloques de Terminal Tuning anidados; corrige los marcadores.'
                dentro_del_bloque=true
            elif [[ $linea_sin_espacios == "$MARCADOR_FIN" ]]; then
                [[ $dentro_del_bloque == true ]] || detener_con_error '.bashrc contiene un cierre de Terminal Tuning sin apertura.'
                dentro_del_bloque=false
            elif [[ $dentro_del_bloque == false ]]; then
                if [[ $perfil == cloudshell && ( $linea_sin_espacios == 'source /google/devshell/bashrc.google' || $linea_sin_espacios == '. /google/devshell/bashrc.google' ) ]]; then continue; fi
                printf '%s\n' "$linea" >> "$directorio_preparacion/bashrc-contenido_ajeno"
            fi
        done < "$ruta_archivo"
    fi
    [[ $dentro_del_bloque == false ]] || detener_con_error '.bashrc contiene un bloque de Terminal Tuning sin cierre; no se ha modificado.'
    contenido_ajeno=$(cat -- "$directorio_preparacion/bashrc-contenido_ajeno")
    {
        printf '%s\n\n%s\n' "$contenido_ajeno" "$MARCADOR_INICIO"
        if [[ $perfil == cloudshell ]]; then printf '%s\n' '[ ! -r /google/devshell/bashrc.google ] || . /google/devshell/bashrc.google'; fi
        printf '. %s\n%s\n' "$(proteger_literal_bash "$directorio_configuracion/bashrc_append.sh")" "$MARCADOR_FIN"
    } > "$directorio_preparacion/bashrc"
}

preparar_configuracion_git() {
    local ruta_archivo=$1 nombre_alias comando_alias
    if [[ -e $ruta_archivo ]]; then cp -- "$ruta_archivo" "$directorio_preparacion/gitconfig"; else : > "$directorio_preparacion/gitconfig"; fi
    comando_alias="!$(proteger_literal_bash "$directorio_destino/.local/bin/git-sync")"
    for nombre_alias in sync syncPR syncPRmerge syncPRlist; do
        if ! git config --file "$directorio_preparacion/gitconfig" "alias.$nombre_alias" "$comando_alias --tunning-mode=$nombre_alias"; then
            detener_con_error 'La configuración Git no es válida; no se ha modificado el destino.'
        fi
    done
}

# Identidad Git: la única firma de los commits es la del usuario. Con terminal se preguntan nombre y
# correo globales, con los actuales como predeterminados (Enter los conserva); sin ella valen
# --git-nombre/--git-correo o se conservan los existentes. Se escriben en el .gitconfig del destino.
nombre_git_valido() { [[ -n $1 && $1 != *[$'\n\r\t<>']* && $1 =~ [^[:space:]] ]]; }
correo_git_valido() { [[ $1 =~ ^[^[:space:]@\<\>]+@[^[:space:]@\<\>]+\.[^[:space:]@\<\>]+$ ]]; }
preguntar_dato_git() {
    local etiqueta=$1 actual=$2 validador=$3 respuesta intento
    for intento in 1 2 3; do
        read -rep "$etiqueta${actual:+ [$actual]}: " respuesta || return 1
        respuesta=${respuesta:-$actual}
        if "$validador" "$respuesta"; then printf '%s' "$respuesta"; return 0; fi
        printf 'Valor no válido.\n' >&2
    done
    return 1
}
preparar_identidad_git() {
    local archivo=$directorio_preparacion/gitconfig nombre_actual correo_actual
    nombre_actual=$(git config --file "$archivo" --get user.name) || nombre_actual=''
    correo_actual=$(git config --file "$archivo" --get user.email) || correo_actual=''
    nombre_git=${nombre_git_solicitado:-$nombre_actual}
    correo_git=${correo_git_solicitado:-$correo_actual}
    if [[ -t 0 && -t 2 && $simular_instalacion != true ]]; then
        printf 'Identidad Git (firma de tus commits):\n' >&2
        [[ -n $nombre_git_solicitado ]] || nombre_git=$(preguntar_dato_git '  Nombre' "$nombre_actual" nombre_git_valido) || detener_con_error 'Nombre de Git no válido.'
        [[ -n $correo_git_solicitado ]] || correo_git=$(preguntar_dato_git '  Correo' "$correo_actual" correo_git_valido) || detener_con_error 'Correo de Git no válido.'
    fi
    if [[ -n $nombre_git ]]; then nombre_git_valido "$nombre_git" || detener_con_error "Nombre de Git no válido: $nombre_git."; fi
    if [[ -n $correo_git ]]; then correo_git_valido "$correo_git" || detener_con_error "Correo de Git no válido: $correo_git."; fi
    if [[ -n $nombre_git && $nombre_git != "$nombre_actual" ]]; then git config --file "$archivo" user.name "$nombre_git"; fi
    if [[ -n $correo_git && $correo_git != "$correo_actual" ]]; then git config --file "$archivo" user.email "$correo_git"; fi
}

# Cómo firmará git sync con esta configuración (solo informativo).
describir_firma_git() {
    local archivo=$directorio_preparacion/gitconfig activa clave
    activa=$(git config --file "$archivo" --type=bool --get commit.gpgsign 2>/dev/null) || activa=''
    clave=$(git config --file "$archivo" --get user.signingkey) || clave=''
    if [[ $activa == false ]]; then printf 'desactivada (commit.gpgsign=false)';
    elif [[ -n $clave ]]; then printf 'clave %s' "$clave";
    elif [[ -n $correo_git ]] && command -v gpg >/dev/null && gpg --batch --list-secret-keys --with-colons -- "<$correo_git>" 2>/dev/null | grep -q '^sec:'; then printf 'clave GPG de %s' "$correo_git";
    else printf 'sin clave'; fi
}

agregar_archivo_al_plan() {
    local archivo_origen=$2 permiso=$3 ruta_destino="$directorio_destino/$1"
    [[ -f $archivo_origen && -r $archivo_origen ]] || detener_con_error "No se puede leer el archivo fuente: $archivo_origen."
    if [[ -L $ruta_destino || ! -e $ruta_destino ]] || ! cmp -s -- "$archivo_origen" "$ruta_destino" || [[ $(stat -c '%a' -- "$ruta_destino") != "$permiso" ]]; then
        rutas_destino+=("$ruta_destino")
        archivos_origen+=("$archivo_origen")
        permisos+=("$permiso")
    fi
}

aplicar_cambios() {
    local indice ruta_destino archivo_anterior
    for ruta_destino in "${rutas_destino[@]}"; do
        [[ -e $ruta_destino || -L $ruta_destino ]] || continue
        archivo_anterior="$directorio_preparacion/anteriores/${ruta_destino#"$directorio_destino"/}"
        mkdir -p -- "$(dirname -- "$archivo_anterior")"
        cp -a --no-dereference -- "$ruta_destino" "$archivo_anterior"
    done
    restauracion_habilitada=true
    for ((indice=0; indice<${#rutas_destino[@]}; indice++)); do
        escribir_archivo_atomico "${rutas_destino[indice]}" "${archivos_origen[indice]}" "${permisos[indice]}"
        archivos_modificados+=("${rutas_destino[indice]}")
    done
    restauracion_habilitada=false
}

# gh desde su repositorio APT oficial: el de las distribuciones (2.46) choca con la API actual de
# GitHub. La clave de cli.github.com se verificó por SHA256 el 2026-12-12; si cambia, el instalador se detiene.
CLAVE_GH_SHA256=6084d5d7bd8e288441e0e94fc6275570895da18e6751f70f057485dc2d1a811b
configurar_repositorio_gh() {
    local clave=/etc/apt/keyrings/githubcli-archive-keyring.gpg lista=/etc/apt/sources.list.d/github-cli.list
    if ! printf '%s  %s\n' "$CLAVE_GH_SHA256" "$clave" | sha256sum --check --status 2>/dev/null; then
        curl --fail --location --silent --show-error --connect-timeout 15 --max-time 60 \
            https://cli.github.com/packages/githubcli-archive-keyring.gpg --output "$directorio_preparacion/githubcli.gpg"
        printf '%s  %s\n' "$CLAVE_GH_SHA256" "$directorio_preparacion/githubcli.gpg" | sha256sum --check --status ||
            detener_con_error 'La clave de GitHub CLI no coincide con su SHA256; revisa cli.github.com antes de actualizar la huella.'
        sudo install -D -m 644 "$directorio_preparacion/githubcli.gpg" "$clave"
    fi
    printf 'deb [arch=%s signed-by=%s] https://cli.github.com/packages stable main\n' "$(dpkg --print-architecture)" "$clave" > "$directorio_preparacion/github-cli.list"
    cmp -s "$directorio_preparacion/github-cli.list" "$lista" || sudo install -D -m 644 "$directorio_preparacion/github-cli.list" "$lista"
}

detectar_perfil
perfil=$perfil_solicitado
if [[ $perfil == auto ]]; then perfil=$perfil_detectado; fi
if [[ $perfil != "$perfil_detectado" && ( -z $destino_solicitado || $omitir_paquetes != true ) ]]; then
    detener_con_error "Perfil solicitado: $perfil; entorno detectado: $perfil_detectado."
fi
if [[ $destino_solicitado == '~' ]]; then destino_solicitado=$HOME;
elif [[ $destino_solicitado == \~/* ]]; then destino_solicitado="$HOME/${destino_solicitado:2}"; fi
directorio_destino=$(realpath -ms -- "${destino_solicitado:-$HOME}")
directorio_configuracion="$directorio_destino/.config/tunning"
leer_preferencias_guardadas "$directorio_configuracion/settings.sh"
indicador_terminal=${indicador_solicitado:-${preferencias_guardadas[TUNNING_PROMPT]:-}}
if [[ -z $indicador_terminal ]]; then
    if [[ $perfil == cloudshell ]]; then indicador_terminal=starship; else indicador_terminal=bash; fi
fi
if [[ $indicador_terminal == starship && $extras_solicitados == false ]]; then
    detener_con_error 'Starship requiere extras. Para desactivarlos usa --prompt bash --no-extras.'
fi
activar_extras=${extras_solicitados:-${preferencias_guardadas[TUNNING_EXTRAS]:-false}}
# Íconos Nerd Font solo con la fuente lista: Windows Terminal trae Cascadia, que dibuja las
# puntas de las cápsulas pero no los íconos. Al instalar paquetes, WSL y Ubuntu reciben
# JetBrainsMono Nerd Font (en Windows y su Terminal, o en ~/.local/share/fonts). Una elección
# con --iconos se conserva; la automática se recalcula en cada instalación. Cloud Shell y la
# Terminal de ChromeOS eligen la fuente de una lista propia: siempre emoji.
instalar_fuente=false
if [[ $perfil == @(cloudshell|debian) ]]; then
    [[ $iconos_solicitados != nerd ]] || detener_con_error "--iconos nerd no está disponible en $perfil: su terminal no ofrece Nerd Font."
    iconos_prompt=emoji iconos_origen=auto
elif [[ -n $iconos_solicitados ]]; then
    iconos_prompt=$iconos_solicitados iconos_origen=usuario
elif [[ ${preferencias_guardadas[TUNNING_ICONOS_ORIGEN]:-} == usuario && -n ${preferencias_guardadas[TUNNING_ICONOS]:-} ]]; then
    iconos_prompt=${preferencias_guardadas[TUNNING_ICONOS]} iconos_origen=usuario
else
    iconos_origen=auto
    if bash "$DIRECTORIO_REPOSITORIO/scripts/install-nerd-font.sh" comprobar "$perfil" "$directorio_destino" 2>/dev/null; then iconos_prompt=nerd;
    elif [[ $omitir_paquetes != true ]]; then iconos_prompt=nerd instalar_fuente=true;
    else iconos_prompt=emoji; fi
fi
if [[ $iconos_prompt == nerd && $omitir_paquetes != true ]]; then instalar_fuente=true; fi
if [[ $indicador_terminal == starship ]]; then activar_extras=true; fi
if [[ $perfil == cloudshell && $activar_extras == true && -n $destino_solicitado && $omitir_paquetes != true ]]; then
    detener_con_error 'Para preparar otro destino Cloud Shell usa --no-packages.'
fi
directorio_preparacion=$(mktemp -d /tmp/tunning-install.XXXXXX)
preparar_archivo_bashrc "$directorio_destino/.bashrc"
preparar_configuracion_git "$directorio_destino/.gitconfig"
# Proveedores de IA: se eligen al principio y se instalan al final, con la configuración ya escrita,
# para que lo que un instalador agregue a .bashrc no se pierda.
proveedores_ia=()
if [[ -n $ia_solicitada ]]; then
    seleccion_ia=$(bash "$DIRECTORIO_REPOSITORIO/scripts/install-ia.sh" elegir "$directorio_destino" "$ia_solicitada") || detener_con_error '--ia: usa claude, codex, antigravity, grok, todos o ninguno.'
    read -r -a proveedores_ia <<< "$seleccion_ia"
elif [[ -t 0 && -t 2 && $omitir_paquetes != true && $simular_instalacion != true ]]; then
    seleccion_ia=$(bash "$DIRECTORIO_REPOSITORIO/scripts/install-ia.sh" elegir "$directorio_destino") || detener_con_error 'Selección de proveedores de IA no válida.'
    read -r -a proveedores_ia <<< "$seleccion_ia"
fi
preparar_identidad_git
# El plan depende de los íconos: se rehace si la fuente no queda lista.
planificar_instalacion() {
    local ruta_archivo comando_instalable variante
    rutas_destino=() archivos_origen=() permisos=()
    printf 'export TUNNING_PROFILE=%s\nexport TUNNING_PROMPT=%s\nexport TUNNING_EXTRAS=%s\nexport TUNNING_ICONOS=%s\nexport TUNNING_ICONOS_ORIGEN=%s\n' \
        "$perfil" "$indicador_terminal" "$activar_extras" "$iconos_prompt" "$iconos_origen" > "$directorio_preparacion/settings.sh"
    agregar_archivo_al_plan '.config/tunning/settings.sh' "$directorio_preparacion/settings.sh" 644
    for ruta_archivo in bashrc_append.sh prompt-bash.sh; do
        agregar_archivo_al_plan ".config/tunning/$ruta_archivo" "$DIRECTORIO_REPOSITORIO/configs/$ruta_archivo" 644
    done
    for comando_instalable in 'devup.sh:devup' 'git-sync.sh:git-sync'; do
        agregar_archivo_al_plan ".local/bin/${comando_instalable#*:}" "$DIRECTORIO_REPOSITORIO/scripts/${comando_instalable%%:*}" 755
    done
    if [[ $activar_extras == true ]]; then
        variante=''
        if [[ $iconos_prompt == emoji ]]; then variante=-sin-glifos; fi
        agregar_archivo_al_plan '.config/starship.toml' "$DIRECTORIO_REPOSITORIO/configs/starship$variante.toml" 644
        # Cloud Shell muestra el logo de Google Cloud en lugar del de su VM Ubuntu.
        if [[ $perfil == cloudshell ]]; then variante=-cloudshell; fi
        agregar_archivo_al_plan '.config/fastfetch/config.jsonc' "$DIRECTORIO_REPOSITORIO/configs/fastfetch$variante.jsonc" 644
    fi
    # Activar los puntos de entrada cuando sus archivos de destino ya existen.
    agregar_archivo_al_plan '.gitconfig' "$directorio_preparacion/gitconfig" 600
    agregar_archivo_al_plan '.bashrc' "$directorio_preparacion/bashrc" 644
}
planificar_instalacion
printf 'Entorno: %s; indicador: %s; íconos: %s; extras: %s; destino: %s\n' "$perfil" "$indicador_terminal" "$iconos_prompt" "$activar_extras" "$directorio_destino"
if [[ -n $nombre_git && -n $correo_git ]]; then printf 'Git: %s <%s>; firma: %s\n' "$nombre_git" "$correo_git" "$(describir_firma_git)";
else printf 'Git: sin identidad completa; git sync la pedirá. Usa --git-nombre y --git-correo.\n'; fi
for ruta_destino in "${rutas_destino[@]}"; do printf '  Actualizar: %s\n' "$ruta_destino"; done
paquetes_base=(git curl ca-certificates bash-completion util-linux gnupg)
# Los modos PR de git sync necesitan gh. Cloud Shell ya lo trae y sus cambios fuera de HOME no persisten.
gh_oficial=true
if [[ $perfil == cloudshell ]]; then gh_oficial=false; command -v gh >/dev/null || paquetes_base+=(gh); fi
if [[ $omitir_paquetes != true ]]; then
    printf 'Paquetes: %s' "${paquetes_base[*]}"
    if [[ $gh_oficial == true ]]; then printf ', gh desde cli.github.com'; fi
    if [[ $activar_extras == true ]]; then printf ' y herramientas opcionales'; fi
    printf '\n'
fi
if [[ $instalar_fuente == true ]]; then
    if [[ $perfil == wsl ]]; then printf 'Fuente: JetBrainsMono Nerd Font Mono en tu usuario de Windows y en el perfil %s de Windows Terminal (con respaldo)\n' "${WSL_DISTRO_NAME:-de esta distribución}";
    else printf 'Fuente: JetBrainsMono Nerd Font Mono en %s/.local/share/fonts\n' "$directorio_destino"; fi
fi
if ((${#proveedores_ia[@]})); then printf 'IA: %s, con el instalador oficial de cada proveedor\n' "${proveedores_ia[*]}"; fi
if [[ $simular_instalacion == true ]]; then exit 0; fi
if [[ $omitir_paquetes != true ]]; then
    sudo apt-get update
    sudo apt-get install -y "${paquetes_base[@]}"
    if [[ $gh_oficial == true ]]; then
        configurar_repositorio_gh
        sudo apt-get update
        sudo apt-get install -y gh
    fi
    if [[ $activar_extras == true ]]; then
        if [[ $perfil == cloudshell ]]; then bash "$DIRECTORIO_REPOSITORIO/scripts/install-cloudshell-extras.sh";
        else sudo apt-get install -y starship eza fastfetch; fi
    fi
fi
if [[ $instalar_fuente == true ]] && ! bash "$DIRECTORIO_REPOSITORIO/scripts/install-nerd-font.sh" instalar "$perfil" "$directorio_destino"; then
    if [[ $iconos_origen == auto ]]; then
        printf 'La fuente Nerd no quedó lista: el prompt usará emojis.\n'
        iconos_prompt=emoji
        planificar_instalacion
    else
        printf 'La fuente Nerd no quedó lista; se conserva --iconos %s.\n' "$iconos_prompt"
    fi
fi
if ((${#rutas_destino[@]})); then aplicar_cambios;
else printf 'La configuración ya está actualizada.\n'; fi
ia_completa=true
if ((${#proveedores_ia[@]})); then
    bash "$DIRECTORIO_REPOSITORIO/scripts/install-ia.sh" instalar "$directorio_destino" "${proveedores_ia[@]}" || ia_completa=false
fi
printf 'Configuración completa. Abre una terminal nueva o ejecuta: source ~/.bashrc\n'
if [[ $perfil == wsl && $iconos_prompt == nerd ]]; then printf 'Windows Terminal: ciérralo y ábrelo para cargar la fuente. El esquema de colores está en configs/; consulta docs/USO.md.\n';
elif [[ $perfil == wsl ]]; then printf 'Windows Terminal: el prompt usa emojis. Consulta docs/USO.md para instalar la fuente Nerd.\n'; fi
[[ $ia_completa == true ]] || exit 1
