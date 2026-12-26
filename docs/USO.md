[![Guía de uso: instala tu terminal y conserva tus preferencias](../assets/brand/guia-de-uso-terminal-tuning-jovanny-co-header.png)](#instalar-o-actualizar)

[Ir a la instalación →](#instalar-o-actualizar)

# Guía de Terminal Tuning: instalación, terminal y sincronización Git

[Volver a la portada](../README.md)

Configuración reproducible de los tres componentes de uso diario: **prompt Material MD3**, **`git sync`** y **`devup`**. Ubuntu 26 sobre WSL2 usa el prompt Bash de la terminal de referencia. Se conservan Starship, fastfetch y eza como opciones, y una variante sin iconos Nerd Font para Google Cloud Shell y Debian (Linux de ChromeOS).

## Instalar o actualizar

En Ubuntu 26.04 o Debian 13 (incluido Linux de ChromeOS), con `bash` y `git` disponibles, clona este repo y ejecuta:

```bash
git clone https://github.com/JovannyCO/terminal-tuning.git
cd terminal-tuning
bash setup.sh
source ~/.bashrc
```

Puedes invocar `setup.sh` por ruta absoluta desde cualquier directorio. Detecta Ubuntu/WSL2, Debian o Cloud Shell antes de instalar. Instala los paquetes base necesarios y `gh` desde su repositorio oficial (cli.github.com, con la clave verificada por SHA256), y copia los comandos y la configuración a tu usuario:

```text
~/.local/bin/devup
~/.local/bin/git-sync
~/.config/tunning/bashrc_append.sh
~/.config/tunning/prompt-bash.sh
~/.config/tunning/settings.sh
```

Los comandos instalados son archivos independientes: mover o borrar el checkout no los rompe. El instalador integra un bloque en `.bashrc` y configura `git sync`, `git syncPR` y `git syncPRmerge` en `.gitconfig`, conservando la firma y demás ajustes existentes. Con terminal pregunta tu nombre y correo globales de Git, con los actuales como valor predeterminado (Enter los conserva); sin terminal usa `--git-nombre` y `--git-correo`, o conserva los existentes. Esa identidad es la única firma de tus commits.

### Proveedores de IA

Con terminal, `bash setup.sh` pregunta qué CLI de IA instalar: una, varias, todas o ninguna (Enter). Marca las que ya tienes y las omite; una instalada solo en Windows no cuenta para WSL.

| Proveedor | Id | Comando | Instalador oficial | Documentación |
|---|---|---|---|---|
| Claude Code (Anthropic) | `claude` | `claude` | `https://claude.ai/install.sh` | [Claude Code](https://code.claude.com/docs/en/setup) |
| Codex (OpenAI) | `codex` | `codex` | `https://chatgpt.com/codex/install.sh` | [Codex CLI](https://github.com/openai/codex#installing-and-running-codex-cli) |
| Antigravity (Google) | `antigravity` | `agy` | `https://antigravity.google/cli/install.sh` | [Antigravity CLI](https://antigravity.google/docs/install/?tab=cli) |
| Grok (xAI) | `grok` | `grok` | `https://x.ai/cli/unified/install.sh` | [Grok Build](https://docs.x.ai/build/overview) |

Para responder sin pregunta, o ver primero qué haría:

```bash
bash setup.sh --ia claude,codex
bash setup.sh --ia todos --dry-run
bash setup.sh --ia ninguno
```

Sin terminal y sin `--ia` no instala ninguna. `--no-packages` tampoco pregunta y no admite `--ia`.

Es el binario nativo de cada proveedor, sin npm ni `sudo`, disponible en `~/.local/bin`. El instalador oficial se descarga completo por HTTPS antes de ejecutarse y comprueba el SHA del binario que baja; como cambia con cada versión, Terminal Tuning no fija su huella. Se ejecutan al final, con la configuración ya escrita: si uno falla, los demás y la configuración se completan, y `setup.sh` termina con error y dice cuál fue. Cada CLI pide iniciar sesión la primera vez que la abres.

### Aplicar solo los archivos

Para aplicar solo los archivos cuando ya tienes las dependencias, o inspeccionar primero los cambios:

```bash
bash setup.sh --no-packages
bash setup.sh --no-packages --dry-run
```

El instalador prepara y valida todo en un directorio temporal antes de escribir, y reemplaza cada archivo de forma atómica. Si falla una escritura, devuelve los ya escritos a su versión anterior. No guarda respaldos: los archivos instalados salen de este repositorio, y en `.bashrc` y `.gitconfig` solo cambian el bloque de Terminal Tuning y los alias `sync*`. Una reinstalación sin cambios no duplica bloques ni crea nuevos respaldos. Los marcadores incompletos de `.bashrc` provocan un error antes de modificar la configuración.

Sin opciones nuevas conserva el prompt, los íconos y los extras de `settings.sh`; la detección del entorno sigue siendo automática. El instalador lee únicamente preferencias literales conocidas, sin ejecutar ese archivo, y se detiene si contiene una configuración inválida. Las opciones explícitas cambian la selección.

`--target-dir /tmp/tunning-prueba --no-packages` prepara una instalación aislada sin cambiar `HOME`. Sirve para inspeccionar archivos; no activa esa configuración en tu sesión.

## Apariencia y teclado

El prompt Bash muestra usuario/host en naranja, directorio en azul cian sobre gris, rama Git en teal, reloj a la derecha y `╰ ❯` en la segunda línea. La flecha cambia de verde a rojo cuando falla un comando.

| Rol | Color |
|---|---|
| Primario | `#FF6D00` |
| Secundario | `#00897B` |
| Terciario (azul cian) | `#02BCF9` |
| Superficie | `#1C1B1F` |
| Superficie variante | `#2B2930` |

Incluye los atajos de la terminal de referencia: flechas arriba/abajo para buscar en el historial por prefijo (cada comando se guarda al volver al prompt, así las terminales nuevas también lo encuentran), Tab para recorrer completados y Shift+Tab para retroceder. Conserva la zona horaria del sistema en Ubuntu/WSL y el tipo de terminal declarado por el emulador.

Para activar también fastfetch y eza, o elegir el prompt Starship:

```bash
bash setup.sh --extras
bash setup.sh --prompt starship
```

### Íconos del prompt

Los iconos Nerd Font son los de la terminal de referencia: logo del sistema, rama y estados de Git monocromos con la paleta MD3, de una columna. Aparecen en el prompt, Starship, fastfetch, eza y `devup`, y necesitan la fuente en el emulador; sin ella se ven como `�`. Los emojis (📂, 🌿, 🕒) funcionan con cualquier fuente, también con Cascadia, la predeterminada de Windows Terminal, que dibuja las puntas redondeadas.

Al instalar paquetes, el instalador prepara **JetBrainsMono Nerd Font Mono** v3.4.0 (descarga oficial verificada por SHA256, sin `sudo`):

- **WSL:** la instala para tu usuario de Windows y la asigna al perfil de la distribución en Windows Terminal. Antes guarda `settings.json.tunning-FECHA.bak` y solo cambia `font.face` de ese perfil. Si `settings.json` tiene comentarios o no contiene el perfil, no lo toca. Cierra y abre Windows Terminal para cargar la fuente.
- **Ubuntu de escritorio:** la instala en `~/.local/share/fonts/JetBrainsMonoNerdFont`; fontconfig la usa para los iconos aunque el emulador tenga otra fuente.

Si la fuente queda lista, el prompt usa iconos Nerd Font; si no, emojis. Debian y Cloud Shell usan siempre emojis, porque sus terminales eligen la fuente de una lista propia. `--iconos` fija la elección, que se conserva al reinstalar:

```bash
bash setup.sh --no-packages --iconos emoji
bash setup.sh --no-packages --iconos nerd
```

Starship activa también los extras. `--prompt bash` conserva los extras previamente activados. Para volver a Bash sin extras: `bash setup.sh --no-packages --prompt bash --no-extras`. Desactivar extras conserva sus binarios y archivos de configuración; deja de activarlos al abrir la terminal.

### Windows Terminal

El instalador pone la fuente en Windows y en el perfil de la distribución ([íconos del prompt](#íconos-del-prompt)). Para el resto de la apariencia de la terminal de referencia:

1. Si instalas sin paquetes, instala **JetBrainsMono Nerd Font Mono** en **Windows** desde [Nerd Fonts v3.4.0](https://github.com/ryanoasis/nerd-fonts/releases/tag/v3.4.0) y ejecuta `bash setup.sh --no-packages --iconos nerd`.
2. En el `settings.json` de Windows Terminal, añade el objeto interior `Material MD3` de [configs/windows_terminal_scheme.json](../configs/windows_terminal_scheme.json) al array `schemes`.
3. Añade las propiedades de [configs/windows_terminal_profile.json](../configs/windows_terminal_profile.json) al perfil `Ubuntu-26.04`, conservando sus campos de identificación. También puedes aplicarlas a `profiles.defaults` si quieres esa apariencia en todos los perfiles.

El perfil reproduce fuente tamaño 13, peso normal, opacidad 92, acrílico, márgenes `14, 10, 14, 10` y antialiasing `cleartype`. Fuera de la fuente del perfil de la distribución, el instalador no modifica Windows Terminal; Microsoft documenta los [esquemas](https://learn.microsoft.com/en-us/windows/terminal/customize-settings/color-schemes) y la [apariencia por perfil](https://learn.microsoft.com/en-us/windows/terminal/customize-settings/profile-appearance).

En Ubuntu fuera de WSL, el instalador pone la fuente en `~/.local/share/fonts`; también puedes seleccionarla en las preferencias de tu emulador. En Debian se usa la variante sin iconos Nerd Font, porque la Terminal de ChromeOS elige la fuente de su propia lista; sus fuentes Powerline dibujan las puntas de las cápsulas.

## Git sync

```bash
git sync
git sync "Fix del botón de login"
git syncPR "Describir el cambio" --issue 123
git syncPRlist
```

`git syncPRlist` muestra, con un URL que puedes abrir con Ctrl+clic, los PR
abiertos de todos tus repositorios. Los cuatro alias ejecutan [scripts/git-sync.sh](../scripts/git-sync.sh), instalado
en `~/.local/bin/git-sync`, y se apoyan en git; los modos PR, también en `gh`.
`git sync` confirma, integra, comprueba y publica el repositorio y sus submódulos
inicializados, de hijos a padres. Si algo falla, se detiene en ese repositorio
sin publicar sus padres y conserva el trabajo. Repetirlo sin cambios no crea
commits. Con terminal pide lo que falta (identidad, rama, remoto, `gh auth login`);
sin terminal se detiene con el motivo, sin quedar esperando. El contrato completo
y la configuración están en la [guía de PR](GIT-PR.md#con-y-sin-terminal). Para
que `git syncPR` te pida la revisión en lugar de crear el PR a tu nombre,
configura una [App de los PR](GIT-PR.md#app-de-los-pr).

`.brand` y los repositorios `__X` (no los kits `___X`) son de solo lectura: el
alias no los recorre ni modifica y el padre registra su SHA tal como esté. Un
`__X` se publica solo desde la raíz de su propio clon.

Las comprobaciones son los valores de `tunning.test` o, sin ellos,
`bash scripts/verify.sh` si existe:

```bash
git config --add tunning.test 'bash scripts/verify.sh'
git config --add tunning.test 'npm test'
```

Si faltan tu nombre y correo de Git, el alias los pide. Configura la
autenticación del remoto y, si firmas, tu clave: con ella el alias firma sus commits y merges aunque falte `commit.gpgsign`, y no publica si la firma falla. La configuración de shell establece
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
devup -l       # solo Firebase mediante npm, codex update, claude update y grok update
devup --boot   # pregunta una vez por arranque, únicamente con entrada interactiva
```

Sin conexión, `--boot` lo intenta al abrir otra terminal. Varias terminales comparten el marcador de arranque; un bloqueo evita actualizaciones simultáneas. Si una actualización falla, las restantes se intentan y el comando termina con error y un resumen. Una actualización completa exitosa registra la fecha bajo `~/.cache/devup/` (o `XDG_CACHE_HOME`).

Las herramientas ausentes se omiten. `devup` no instala NVM ni los [proveedores de IA](#proveedores-de-ia): esos los ofrece `setup.sh`. Antigravity no está en la lista porque se actualiza solo en segundo plano. Firebase se instala/actualiza cuando está disponible npm. La configuración carga NVM antes de invocar el actualizador. Usa `TUNNING_DEVUP_BOOT=0` para omitir la pregunta de arranque en una sesión.

## Google Cloud Shell

```bash
bash setup-cloudshell.sh
source ~/.bashrc
```

El instalador común también lo detecta con `bash setup.sh`. Una instalación nueva selecciona Starship y extras; las reinstalaciones conservan tu elección. Mantiene la inicialización de Google antes de la personalización, hostname `CSE`, fastfetch con el logo de Google Cloud, eza sin iconos y `America/Bogota` como zona predeterminada cuando `TZ` no está definida. Starship y el prompt Bash de respaldo usan emojis en lugar de iconos Nerd Font y conservan las cápsulas redondeadas, cuyas puntas dibuja el terminal xterm.js de Cloud Shell Editor.

Los tres binarios se instalan en `~/.local/bin`, con versiones y SHA256 oficiales fijados. Esa descarga está preparada para x86_64 y comprueba todos los archivos antes de instalarlos; conserva ejecutables de usuario existentes. La configuración y los comandos permanecen en HOME. Los temas y fuentes del navegador/editor requieren sus propias opciones: [compatibilidad y límites](COMPATIBILIDAD.md), [prompt de validación real](../promptTMP.md).

## Comprobaciones y documentación

```bash
bash scripts/verify.sh --completo
```

Este verificador comprueba sintaxis Bash, JSON y TOML, incluidos los archivos JSONC
del proyecto con comentarios en líneas independientes. Comprueba enlaces y
anclas locales de Markdown fuera de bloques de código, y las cabeceras y
dimensiones de los PNG. Si `shellcheck` está instalado (`sudo apt install shellcheck`),
analiza los scripts Bash y se detiene ante cualquier aviso.
Con `--completo` ejecuta además las pruebas de `tests/`: `git sync` y los modos PR
contra remotos locales y un GitHub simulado, la recarga de `.bashrc` en una
terminal real y el prompt de referencia comparado byte a byte. No sustituye una
comprobación funcional de Starship.
Usa Bash, awk, python3 y herramientas básicas de Ubuntu, en destinos temporales,
sin ejecutar instaladores ni utilizar la red. Ejecuta las comprobaciones en local antes de publicar.
Terminal Tuning mantiene sus comprobaciones en la terminal, sin configuración `.github`
ni publicación de estados de pruebas o criterios en GitHub. La
[guía de PR](GIT-PR.md) explica qué exige la fusión; GitHub conserva sus
protecciones remotas.

[SETUP-Firebase-Ubuntu-26.md](../SETUP-Firebase-Ubuntu-26.md) documenta por separado WSL, Node y Firebase.

[![Cierre de la guía de uso: reinstala las copias y comprueba tu configuración](../assets/brand/guia-de-uso-terminal-tuning-jovanny-co-footer.png)](#comprobaciones-y-documentación)

[Revisar las comprobaciones →](#comprobaciones-y-documentación)
