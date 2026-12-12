[![Guía de uso: instala tu terminal y conserva preferencias y respaldos](../assets/brand/guia-de-uso-terminal-tuning-jovanny-co-header.png)](#instalar-o-actualizar)

[Ir a la instalación →](#instalar-o-actualizar)

# Guía de Terminal Tuning: instalación, terminal y sincronización Git

[Volver a la portada](../README.md)

Configuración reproducible de los tres componentes de uso diario: **prompt Material MD3**, **`git sync`** y **`devup`**. Ubuntu 26 sobre WSL2 usa el prompt Bash de la terminal de referencia. Se conservan Starship, fastfetch y eza como opciones, y la variante de Google Cloud Shell sin iconos Nerd Font.

## Instalar o actualizar

En Ubuntu 26.04, con `bash` y `git` disponibles, clona este repo y ejecuta:

```bash
git clone https://github.com/JovannyCO/terminal-tuning.git
cd terminal-tuning
bash setup.sh
source ~/.bashrc
```

Puedes invocar `setup.sh` por ruta absoluta desde cualquier directorio. Detecta Ubuntu/WSL2 o Cloud Shell antes de instalar. Instala los paquetes base necesarios y copia los comandos y la configuración a tu usuario:

```text
~/.local/bin/devup
~/.local/bin/git-sync
~/.config/tunning/bashrc_append.sh
~/.config/tunning/prompt-bash.sh
~/.config/tunning/settings.sh
```

Los comandos instalados son archivos independientes: mover o borrar el checkout no los rompe. El instalador integra un bloque en `.bashrc` y configura `git sync`, `git syncPR` y `git syncPRmerge` en `.gitconfig`, conservando la identidad, firma y demás ajustes existentes.

Para aplicar solo los archivos cuando ya tienes las dependencias, o inspeccionar primero los cambios:

```bash
bash setup.sh --no-packages
bash setup.sh --no-packages --dry-run
```

Cada actualización guarda los archivos reemplazados bajo `~/.local/state/tunning/backups/<fecha>/`, con sus rutas relativas y un `manifest.json`. Si hay un error al escribir los archivos, intenta restaurar los ya modificados. Una reinstalación sin cambios no duplica bloques ni crea nuevos respaldos. Los marcadores incompletos de `.bashrc` provocan un error antes de modificar la configuración.

Sin opciones nuevas conserva el prompt y los extras de `settings.sh`; la detección del entorno sigue siendo automática. El instalador lee únicamente preferencias literales conocidas, sin ejecutar ese archivo, y se detiene si contiene una configuración inválida. Las opciones explícitas cambian la selección.

`--target-dir /tmp/tunning-prueba --no-packages` prepara una instalación aislada sin cambiar `HOME`. Sirve para inspeccionar archivos; no activa esa configuración en tu sesión.

### Compatibilidad con instalaciones anteriores

**Terminal Tuning** es el nombre público del proyecto antes llamado **Tunning**.
La configuración conserva los identificadores históricos `tunning` para que las
instalaciones anteriores mantengan sus preferencias, respaldos y alias. Siguen
vigentes `~/.config/tunning`, `~/.local/state/tunning`, las opciones Git
`tunning.*`, las variables `TUNNING_*` y los marcadores de los bloques gestionados
en Bash y Git. El estado de sincronización sigue bajo `tunning-sync/` en el
directorio Git. La reinstalación utiliza esas mismas rutas y ajustes.

Para un checkout existente, comprueba `git remote -v` y actualiza `origin` según
el transporte que ya utilices. Si tienes SSH configurado:

```bash
git remote set-url origin git@github.com:JovannyCO/terminal-tuning.git
git remote -v
```

Para conservar HTTPS:

```bash
git remote set-url origin https://github.com/JovannyCO/terminal-tuning.git
git remote -v
```

GitHub normalmente redirige la URL anterior tras un renombre. Actualiza también
los enlaces que mantengas fuera del repositorio. Puedes conservar el nombre de
la carpeta de tu checkout y seguir usando tu rama actual. Después de actualizar
sus archivos, ejecuta `bash setup.sh --no-packages` para reinstalar las copias
de usuario. El renombre conserva identidad, autenticación, firma y preferencias.

## Apariencia y teclado

El prompt Bash muestra usuario/host en naranja, directorio en azul cian sobre gris, rama Git en teal, reloj a la derecha y `╰ ❯` en la segunda línea. La flecha cambia de verde a rojo cuando falla un comando.

| Rol | Color |
|---|---|
| Primario | `#FF6D00` |
| Secundario | `#00897B` |
| Terciario (azul cian) | `#02BCF9` |
| Superficie | `#1C1B1F` |
| Superficie variante | `#2B2930` |

Incluye los atajos de la terminal de referencia: flechas arriba/abajo para buscar en el historial por prefijo, Tab para recorrer completados y Shift+Tab para retroceder. Conserva la zona horaria del sistema en Ubuntu/WSL y el tipo de terminal declarado por el emulador.

Para activar también fastfetch y eza, o elegir el prompt Starship anterior:

```bash
bash setup.sh --extras
bash setup.sh --prompt starship
```

Starship activa también los extras. `--prompt bash` conserva los extras previamente activados. Para volver a Bash sin extras: `bash setup.sh --no-packages --prompt bash --no-extras`. Desactivar extras conserva sus binarios y archivos de configuración; deja de activarlos al abrir la terminal.

### Windows Terminal

1. Instala **JetBrainsMono Nerd Font Mono** en **Windows** desde [Nerd Fonts v3.4.0](https://github.com/ryanoasis/nerd-fonts/releases/tag/v3.4.0).
2. En el `settings.json` de Windows Terminal, añade el objeto interior `Material MD3` de [configs/windows_terminal_scheme.json](../configs/windows_terminal_scheme.json) al array `schemes`.
3. Añade las propiedades de [configs/windows_terminal_profile.json](../configs/windows_terminal_profile.json) al perfil `Ubuntu-26.04`, conservando sus campos de identificación. También puedes aplicarlas a `profiles.defaults` si quieres esa apariencia en todos los perfiles.

El perfil reproduce fuente tamaño 13, peso normal, opacidad 92, acrílico, márgenes `14, 10, 14, 10` y antialiasing `cleartype`. El instalador Linux no modifica Windows Terminal; Microsoft documenta los [esquemas](https://learn.microsoft.com/en-us/windows/terminal/customize-settings/color-schemes) y la [apariencia por perfil](https://learn.microsoft.com/en-us/windows/terminal/customize-settings/profile-appearance).

En Ubuntu fuera de WSL, instala la misma fuente en el sistema que ejecuta tu emulador y selecciónala en sus preferencias.

## Git sync

```bash
git sync
git sync "Fix del botón de login"
git syncPR "Describir el cambio" --issue 123
```

Los tres alias ejecutan [scripts/git-sync.sh](../scripts/git-sync.sh), instalado
en `~/.local/bin/git-sync`, y se apoyan en git; los modos PR, también en `gh`.
`git sync` confirma, integra, comprueba y publica el repositorio y sus submódulos
inicializados, de hijos a padres. Si algo falla, se detiene en ese repositorio
sin publicar sus padres y conserva el trabajo. Repetirlo sin cambios no crea
commits. El contrato completo y la configuración están en la [guía de PR](GIT-PR.md).

`.brand` y los repositorios `__X` (no los kits `___X`) son de solo lectura: el
alias no los recorre ni modifica y el padre registra su SHA tal como esté.

Las comprobaciones son los valores de `tunning.test` o, sin ellos,
`bash scripts/verify.sh` si existe:

```bash
git config --add tunning.test 'bash scripts/verify.sh'
git config --add tunning.test 'npm test'
```

Para publicar, configura tu nombre y correo, la autenticación del remoto y, si
firmas, `commit.gpgsign` y tu clave; la configuración de shell establece
`GPG_TTY` en sesiones interactivas. Puedes clonar este repositorio por HTTPS sin
SSH.

`git sync` publica todos los archivos no ignorados de cada repositorio. Mantén credenciales, claves privadas y archivos `.env` fuera del control de versiones; `.gitignore` no protege archivos que ya están versionados. La firma verifica la autoría e integridad, pero no cifra los archivos. Consulta la [guía de GitHub para evitar publicar datos sensibles](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/removing-sensitive-data-from-a-repository#avoiding-accidental-commits-in-the-future).

Antes de sincronizar, revisa los archivos pendientes:

```bash
git status --short --ignore-submodules=none
git submodule foreach --recursive 'git status --short --branch'
```

## devup

[Scripts de actualización](../scripts/devup.sh) recuperados de la copia de trabajo y compartidos por ambos entornos:

```bash
devup          # pregunta: todo / ligero / no; espera hasta 15 segundos
devup -y       # apt update, upgrade y autoremove; después las CLI
devup -l       # solo Firebase mediante npm, codex update y claude update
devup --boot   # pregunta una vez por arranque, únicamente con entrada interactiva
```

Sin conexión, `--boot` lo intenta al abrir otra terminal. Varias terminales comparten el marcador de arranque; un bloqueo evita actualizaciones simultáneas. Si una actualización falla, las restantes se intentan y el comando termina con error y un resumen. Una actualización completa exitosa registra la fecha bajo `~/.cache/devup/` (o `XDG_CACHE_HOME`).

Las herramientas ausentes se omiten. `devup` no instala NVM, Codex ni Claude; Firebase se instala/actualiza cuando está disponible npm. La configuración carga NVM antes de invocar el actualizador. Usa `TUNNING_DEVUP_BOOT=0` para omitir la pregunta de arranque en una sesión.

## Google Cloud Shell

```bash
bash setup-cloudshell.sh
source ~/.bashrc
```

El instalador común también lo detecta con `bash setup.sh`. Una instalación nueva selecciona Starship y extras; las reinstalaciones conservan tu elección. Mantiene la inicialización de Google antes de la personalización, hostname `CSE`, fastfetch y eza sin iconos, y `America/Bogota` como zona predeterminada cuando `TZ` no está definida. También el prompt Bash de respaldo evita glifos Nerd Font.

Los tres binarios se instalan en `~/.local/bin`, con versiones y SHA256 oficiales fijados. Esa descarga está preparada para x86_64 y comprueba todos los archivos antes de instalarlos; conserva ejecutables de usuario existentes. La configuración y los comandos permanecen en HOME. Los temas y fuentes del navegador/editor requieren sus propias opciones: [compatibilidad y límites](COMPATIBILIDAD.md), [prompt de validación real](../promptTMP.md).

## Comprobaciones y documentación

```bash
bash scripts/verify.sh
```

Este verificador comprueba sintaxis Bash y JSON, incluidos los archivos JSONC
del proyecto con comentarios en líneas independientes. Comprueba enlaces y
anclas locales de Markdown fuera de bloques de código, y las cabeceras y
dimensiones de los PNG.
No analiza la sintaxis TOML ni sustituye una comprobación funcional de Starship.
Usa Bash, awk, python3 y herramientas básicas de Ubuntu, sin ejecutar instaladores
ni utilizar la red. Ejecuta las comprobaciones en local antes de publicar.
Terminal Tuning mantiene sus comprobaciones en la terminal, sin configuración `.github`
ni publicación de estados de pruebas o criterios en GitHub. La
[guía de PR](GIT-PR.md) explica qué exige la fusión; GitHub conserva sus
protecciones remotas.

[VALIDACION-Ubuntu-26-WSL2.md](../VALIDACION-Ubuntu-26-WSL2.md) conserva el diagnóstico inicial y el estado de su reconciliación. [SETUP-Firebase-Ubuntu-26.md](../SETUP-Firebase-Ubuntu-26.md) documenta por separado WSL, Node y Firebase; sus versiones son una referencia histórica.

[![Cierre de la guía de uso: reinstala las copias y comprueba tu configuración](../assets/brand/guia-de-uso-terminal-tuning-jovanny-co-footer.png)](#comprobaciones-y-documentación)

[Revisar las comprobaciones →](#comprobaciones-y-documentación)
