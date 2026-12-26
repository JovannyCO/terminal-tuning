[![Compatibilidad: compara la automatización y los límites de cada entorno](../assets/brand/compatibilidad-terminal-tuning-jovanny-co-header.png)](#compatibilidad-y-límites-de-automatización)

[Comparar los entornos →](#compatibilidad-y-límites-de-automatización)

# Compatibilidad y límites de automatización

[Volver a la portada](../README.md) · [Guía de uso](USO.md)

Terminal Tuning automatiza la configuración de Bash y sus comandos de usuario. La
apariencia de cada emulador y editor también depende de su interfaz.

| Entorno | Se automatiza | Paso del usuario | Estado de validación |
|---|---|---|---|
| Ubuntu 26.04 sobre WSL2 | Prompt Bash con iconos Nerd Font (emojis si la fuente no queda lista), JetBrainsMono Nerd Font en el usuario de Windows y en el perfil de Windows Terminal (con respaldo), atajos, comandos y preferencias | Esquema de colores y demás apariencia en Windows Terminal; configuración de WSL | Instalación en el equipo de referencia y pruebas aisladas; distribución nueva pendiente |
| Ubuntu 26.04 | Los mismos componentes, con la fuente en `~/.local/share/fonts`; extras opcionales desde APT | Colores en el emulador | Pruebas del instalador; revisión visual del emulador pendiente |
| Debian 13 (Linux de ChromeOS) | Prompt con cápsulas y emojis, sin iconos Nerd Font, comandos y preferencias; extras opcionales desde APT (amd64 y arm64) | Fuente y tema en la Terminal de ChromeOS | Revisado en una Chromebook real ([#37](https://github.com/JovannyCO/terminal-tuning/issues/37)): recarga de `.bashrc` y fastfetch; puntas redondeadas U+E0B4/U+E0B6 comprobadas en su Terminal; instalación de los cuatro proveedores de IA y `devup` ([#64](https://github.com/JovannyCO/terminal-tuning/issues/64)) |
| Google Cloud Shell x86_64 | Inicialización de Google, Starship y extras en HOME, cápsulas con emojis sin iconos Nerd Font, logo de Google Cloud, Bash de respaldo | Tema/fuente disponibles en la interfaz; validación con promptTMP | Instalada en una sesión real de Cloud Shell Editor; cápsulas, logo y persistencia tras reconectar pendientes de revisión |
| Otros sistemas o arquitecturas | Sin soporte declarado | Adaptar y probar antes de instalar | El instalador rechaza sistemas fuera de alcance; los extras Cloud requieren x86_64 |

Debian 13 sobre WSL2 usa el perfil WSL. `--no-packages` aplica archivos y comandos, sin instalar las herramientas
opcionales. `--target-dir` prepara archivos aislados; no activa otra terminal.
La instalación real de los [proveedores de IA](USO.md#proveedores-de-ia) está pendiente de
revisión en los entornos que no la mencionan en la tabla.
Las pruebas no certifican autenticación, claves ni aplicaciones de tus proyectos.

## Debian 13 en Chromebook

La Terminal de ChromeOS elige la fuente de su propia lista, que no cubre los iconos
Nerd Font ni bien los medios círculos (`◖ ◗`). Sí dibuja las puntas powerline
(U+E0B4/U+E0B6): sus fuentes incluyen variantes Powerline. El prompt usa las
cápsulas de la terminal de referencia con emojis estándar. fastfetch muestra el logo del sistema real y omite la
terminal y la fuente, que Crostini no expone (mostraría `ld-linux-x86-64.so.2`). El instalador toma `gh` de su
repositorio oficial: el 2.46 de las distribuciones falla contra GitHub en
`gh issue view N` o `gh pr view N` sin `--json` (campo retirado `projectCards`).
Aun con esa versión, los alias `git sync` leen con `--json` o la API REST y editan
por REST.

## Google Cloud Shell y su editor

Las configuraciones y los binarios de usuario se guardan en HOME. Google ofrece
5 GB persistentes allí; los cambios fuera de HOME desaparecen al terminar la
VM. El modo efímero no conserva esos archivos. La inicialización de
`/google/devshell/bashrc.google` debe permanecer en `.bashrc`, y Cloud Shell
Editor no permite instalar extensiones propias. Consulta las
[limitaciones oficiales de Cloud Shell](https://docs.cloud.google.com/shell/docs/quotas-limits).

Los extras iniciales están fijados a Starship **1.26.0**, eza **0.23.5** y
fastfetch **2.69.0**, con SHA256 en el script. Para ellos no se ejecutan instaladores
descargados ni se usa `latest`; los [proveedores de IA](USO.md#proveedores-de-ia) que
elijas sí usan su instalador oficial, y sus binarios ocupan parte de esos 5 GB. Las copias ejecutables existentes en
`~/.local/bin` se conservan, aunque sean de otra versión. Las actualizaciones
de esos valores deben revisar el proveedor, el digest y el funcionamiento del
archivo; `devup` no actualiza estas tres herramientas.

Instalar una fuente en Linux no la registra en el selector del navegador. Usa
las opciones disponibles en **Terminal preferences**. Para el editor, Google
documenta **Settings → Themes → Color Theme** y el ajuste
`workbench.colorTheme`; elige un tema disponible en lugar de intentar instalar
uno con una extensión. [Personalización de Cloud Shell](https://docs.cloud.google.com/shell/docs/configuring-cloud-shell),
[temas del editor](https://docs.cloud.google.com/shell/docs/themes).

El prompt y los listados Cloud evitan iconos Nerd Font: usan emojis estándar,
cuya forma depende de la fuente seleccionada y del navegador. El prompt conserva
las cápsulas redondeadas de la terminal de referencia: el terminal xterm.js de
Cloud Shell Editor dibuja él mismo sus puntas powerline (U+E0B4, U+E0B6), sin la
fuente. Otra vista que no las dibuje las mostraría como rectángulos. La paleta MD3 incluye terciario
**azul cian `#02BCF9`**. Esto no garantiza que el editor web reproduzca toda la
apariencia de Windows Terminal.

Cloud Shell corre sobre una VM Ubuntu 24.04; fastfetch muestra el logo de
Google Cloud en lugar del de esa VM.

Usa [promptTMP.md](../promptTMP.md) con un agente dentro de Cloud Shell. Ese
procedimiento incluye instalación, reinstalación, comprobaciones funcionales y
una lista breve de revisión visual. Registra las limitaciones observadas.

## Identidad y publicación

Clonar Terminal Tuning por HTTPS no requiere SSH. Instalarlo no configura credenciales
ni firma de otros repositorios. El alias conserva la rama de trabajo de cada
repositorio: `main` para la principal pública de Terminal Tuning y `production` cuando
sea la principal privada configurada por su propietario. `git syncPR` prepara
PR y `git syncPRmerge` los fusiona cuando están listos y su issue no tiene
casillas pendientes. Consulta [Git sync](USO.md#git-sync).

[![Cierre de compatibilidad: valida la interfaz y la persistencia en una sesión real](../assets/brand/compatibilidad-terminal-tuning-jovanny-co-footer.png)](../promptTMP.md)

[Validar Cloud Shell →](../promptTMP.md)
