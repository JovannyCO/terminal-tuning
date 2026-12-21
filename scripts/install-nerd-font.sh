#!/usr/bin/env bash
# JetBrainsMono Nerd Font Mono para el prompt con íconos Nerd Font.
# Uso: install-nerd-font.sh instalar|comprobar wsl|ubuntu DESTINO
#      install-nerd-font.sh perfil-terminal SETTINGS.json DISTRIBUCIÓN   (solo edita el perfil; lo usan las pruebas)
# Termina con 0 cuando la fuente queda lista para la terminal y con 1 si no: el
# instalador usa entonces emojis. No necesita sudo ni permisos de administrador.
# Versión oficial v3.4.0; el SHA256 coincide con SHA-256.txt de esa release (verificado el 2026-12-21).
set -Eeuo pipefail

readonly VERSION_FUENTE=v3.4.0
readonly DIRECCION_FUENTE="https://github.com/ryanoasis/nerd-fonts/releases/download/$VERSION_FUENTE/JetBrainsMono.tar.xz"
readonly HUELLA_FUENTE=ef552a3e638f25125c6ad4c51176a6adcdce295ab1d2ffacf0db060caf8c1582
readonly NOMBRE_FUENTE='JetBrainsMono Nerd Font Mono'
readonly ESTILOS=(Regular Bold Italic BoldItalic)

avisar() { printf 'Fuente Nerd: %s\n' "$*" >&2; }

# Asigna la fuente al perfil WSL de la distribución en un settings.json de Windows Terminal.
# Conserva el resto del archivo y del perfil; guarda un respaldo antes de escribir.
# Si el archivo tiene comentarios u otra sintaxis que json no acepta, no lo toca.
ajustar_perfil_terminal() {
    local archivo=$1 distribucion=$2
    command -v python3 >/dev/null || { avisar 'falta python3 para editar Windows Terminal.'; return 1; }
    python3 -I - "$archivo" "$distribucion" "$NOMBRE_FUENTE" <<'PYTHON'
import json, os, sys, tempfile, time, shutil
ruta, distribucion, fuente = sys.argv[1:4]
try:
    with open(ruta, encoding="utf-8-sig") as f:
        datos = json.load(f)
except (OSError, ValueError) as error:
    print(f"Fuente Nerd: no se pudo leer {ruta} como JSON ({error}); no se modificó.", file=sys.stderr)
    sys.exit(1)
perfiles = datos.get("profiles") if isinstance(datos, dict) else None
lista = perfiles.get("list") if isinstance(perfiles, dict) else perfiles
encontrados = [p for p in (lista or []) if isinstance(p, dict) and p.get("name") == distribucion
               and p.get("source") in ("Microsoft.WSL", "Windows.Terminal.Wsl")]
if not encontrados:
    print(f"Fuente Nerd: {ruta} no tiene el perfil WSL '{distribucion}'.", file=sys.stderr)
    sys.exit(1)
cambio = False
for perfil in encontrados:
    tipo = perfil.get("font") if isinstance(perfil.get("font"), dict) else {}
    if tipo.get("face") != fuente or "fontFace" in perfil:
        tipo["face"] = fuente
        perfil["font"] = tipo
        perfil.pop("fontFace", None)
        cambio = True
if not cambio:
    sys.exit(0)
respaldo = f"{ruta}.tunning-{time.strftime('%Y%m%d-%H%M%S')}.bak"
shutil.copy2(ruta, respaldo)
directorio = os.path.dirname(os.path.abspath(ruta))
descriptor, temporal = tempfile.mkstemp(prefix=".tunning-", dir=directorio)
with os.fdopen(descriptor, "w", encoding="utf-8") as f:
    json.dump(datos, f, indent=4, ensure_ascii=False)
    f.write("\n")
os.replace(temporal, ruta)
print(f"Windows Terminal: perfil '{distribucion}' con {fuente} (respaldo: {respaldo}).", file=sys.stderr)
PYTHON
}

# Carpeta LocalAppData del usuario de Windows, como ruta de WSL.
carpeta_local_windows() {
    local ruta
    command -v cmd.exe >/dev/null && command -v wslpath >/dev/null || return 1
    # cmd.exe arranca en medio segundo; PowerShell tarda varios. /mnt/c evita el aviso de ruta UNC.
    ruta=$(cd /mnt/c 2>/dev/null; cmd.exe /d /c 'echo %LOCALAPPDATA%' 2>/dev/null | tr -d '\r') || return 1
    [[ $ruta == [A-Za-z]:\\* ]] || return 1
    wslpath -u "$ruta"
}

archivos_settings_terminal() {
    local local_windows=$1 ruta
    for ruta in "$local_windows"/Packages/Microsoft.WindowsTerminal_*/LocalState/settings.json \
                "$local_windows"/Packages/Microsoft.WindowsTerminalPreview_*/LocalState/settings.json \
                "$local_windows/Microsoft/Windows Terminal/settings.json"; do
        [[ -f $ruta ]] && printf '%s\n' "$ruta"
    done
    return 0
}

fuente_en_windows() {
    local local_windows=$1 estilo
    for estilo in "${ESTILOS[@]}"; do
        [[ -f $local_windows/Microsoft/Windows/Fonts/JetBrainsMonoNerdFontMono-$estilo.ttf || -f /mnt/c/Windows/Fonts/JetBrainsMonoNerdFontMono-$estilo.ttf ]] || return 1
    done
}

perfil_con_fuente() {
    local archivo=$1 distribucion=$2
    python3 -I - "$archivo" "$distribucion" "$NOMBRE_FUENTE" <<'PYTHON' 2>/dev/null
import json, sys
ruta, distribucion, fuente = sys.argv[1:4]
datos = json.load(open(ruta, encoding="utf-8-sig"))
perfiles = datos.get("profiles")
lista = perfiles.get("list") if isinstance(perfiles, dict) else perfiles
sys.exit(0 if any(isinstance(p, dict) and p.get("name") == distribucion and
                  (p.get("font") or {}).get("face") == fuente for p in lista or []) else 1)
PYTHON
}

descargar_fuente() {
    local directorio=$1 estilo
    command -v curl >/dev/null && command -v tar >/dev/null && command -v sha256sum >/dev/null || { avisar 'faltan curl, tar o sha256sum.'; return 1; }
    printf 'Preparar %s %s\n' "$NOMBRE_FUENTE" "$VERSION_FUENTE"
    curl --fail --location --silent --show-error --connect-timeout 15 --max-time 300 "$DIRECCION_FUENTE" --output "$directorio/fuente.tar.xz" || { avisar 'no se pudo descargar.'; return 1; }
    printf '%s  %s\n' "$HUELLA_FUENTE" "$directorio/fuente.tar.xz" | sha256sum --check --status || { avisar 'el SHA256 no coincide; no se instaló.'; return 1; }
    local archivos=()
    for estilo in "${ESTILOS[@]}"; do archivos+=("JetBrainsMonoNerdFontMono-$estilo.ttf"); done
    tar -xJf "$directorio/fuente.tar.xz" -C "$directorio" -- "${archivos[@]}" || { avisar 'el paquete no contiene los estilos esperados.'; return 1; }
    for estilo in "${archivos[@]}"; do [[ -f $directorio/$estilo && ! -L $directorio/$estilo ]] || return 1; done
}

instalar_en_windows() {
    local directorio=$1 local_windows=$2 carpeta estilo destino ruta_windows
    carpeta="$local_windows/Microsoft/Windows/Fonts"
    mkdir -p -- "$carpeta"
    for estilo in "${ESTILOS[@]}"; do
        destino="$carpeta/JetBrainsMonoNerdFontMono-$estilo.ttf"
        # Una fuente cargada por Windows puede estar bloqueada: si ya es idéntica, no se copia.
        cmp -s -- "$directorio/JetBrainsMonoNerdFontMono-$estilo.ttf" "$destino" 2>/dev/null || cp -f -- "$directorio/JetBrainsMonoNerdFontMono-$estilo.ttf" "$destino" || { avisar "no se pudo copiar $destino (¿Windows Terminal la está usando?)."; return 1; }
        ruta_windows=$(wslpath -w "$destino")
        (cd /mnt/c && reg.exe add 'HKCU\Software\Microsoft\Windows NT\CurrentVersion\Fonts' /v "$NOMBRE_FUENTE ${estilo/BoldItalic/Bold Italic} (TrueType)" /t REG_SZ /d "$ruta_windows" /f) >/dev/null 2>&1 || { avisar 'no se pudo registrar la fuente en Windows.'; return 1; }
    done
    printf 'Instalada en Windows: %s\n' "$carpeta"
}

instalar_en_linux() {
    local directorio=$1 destino_fuentes=$2 estilo
    mkdir -p -- "$destino_fuentes"
    for estilo in "${ESTILOS[@]}"; do
        install -m 644 -- "$directorio/JetBrainsMonoNerdFontMono-$estilo.ttf" "$destino_fuentes/JetBrainsMonoNerdFontMono-$estilo.ttf"
    done
    # fontconfig usa la fuente como respaldo para los íconos aunque el emulador tenga otra.
    if command -v fc-cache >/dev/null; then fc-cache -f "$destino_fuentes" >/dev/null 2>&1 || true; fi
    printf 'Instalada: %s\n' "$destino_fuentes"
}

fuentes_linux_listas() {
    local destino_fuentes=$1 estilo
    for estilo in "${ESTILOS[@]}"; do [[ -f $destino_fuentes/JetBrainsMonoNerdFontMono-$estilo.ttf ]] || return 1; done
}

# Windows Terminal: la fuente está en Windows y algún settings.json la asigna al perfil.
terminal_wsl_lista() {
    local local_windows=$1 distribucion=$2 archivo listo=1
    fuente_en_windows "$local_windows" || return 1
    while IFS= read -r archivo; do perfil_con_fuente "$archivo" "$distribucion" && listo=0; done < <(archivos_settings_terminal "$local_windows")
    return "$listo"
}

accion=${1:-}
case $accion in
    perfil-terminal)
        (($# == 3)) || { avisar 'uso: perfil-terminal SETTINGS.json DISTRIBUCIÓN'; exit 2; }
        ajustar_perfil_terminal "$2" "$3"; exit ;;
    instalar|comprobar) ;;
    *) avisar 'uso: instalar|comprobar wsl|ubuntu DESTINO'; exit 2 ;;
esac
(($# == 3)) || { avisar 'uso: instalar|comprobar wsl|ubuntu DESTINO'; exit 2; }
perfil=$2 destino=$3
destino_fuentes="$destino/.local/share/fonts/JetBrainsMonoNerdFont"

case $perfil in
    ubuntu)
        if fuentes_linux_listas "$destino_fuentes"; then exit 0; fi
        [[ $accion == instalar ]] || exit 1
        directorio=$(mktemp -d /tmp/tunning-fuente.XXXXXX)
        trap 'rm -rf -- "$directorio"' EXIT
        descargar_fuente "$directorio" || exit 1
        instalar_en_linux "$directorio" "$destino_fuentes" ;;
    wsl)
        # Windows Terminal dibuja con fuentes de Windows: una fuente en Linux no le sirve.
        # Solo se toca Windows al instalar en el HOME real, nunca para un destino de prueba.
        [[ $destino == "$HOME" && -n ${WSL_DISTRO_NAME:-} ]] || exit 1
        local_windows=$(carpeta_local_windows) || { avisar 'no se encontró la carpeta de usuario de Windows.'; exit 1; }
        if terminal_wsl_lista "$local_windows" "$WSL_DISTRO_NAME"; then exit 0; fi
        [[ $accion == instalar ]] || exit 1
        directorio=$(mktemp -d /tmp/tunning-fuente.XXXXXX)
        trap 'rm -rf -- "$directorio"' EXIT
        if ! fuente_en_windows "$local_windows"; then
            descargar_fuente "$directorio" || exit 1
            instalar_en_windows "$directorio" "$local_windows" || exit 1
        fi
        mapfile -t archivos_terminal < <(archivos_settings_terminal "$local_windows")
        ((${#archivos_terminal[@]})) || { avisar 'no se encontró settings.json de Windows Terminal.'; exit 1; }
        ajustado=1
        for archivo in "${archivos_terminal[@]}"; do ajustar_perfil_terminal "$archivo" "$WSL_DISTRO_NAME" && ajustado=0; done
        exit "$ajustado" ;;
    *) avisar "perfil sin Nerd Font: $perfil"; exit 1 ;;
esac
