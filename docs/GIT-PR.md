[![Git sync y PR: publica con git y fusiona con gh lo que está listo](../assets/brand/flujo-git-pr-terminal-tuning-jovanny-co-header.png)](#fusión)

[Ver la fusión →](#fusión)

# Git sync, PR y fusión

[Guía de terminal](USO.md#git-sync)

Cuatro alias en un solo archivo, [scripts/git-sync.sh](../scripts/git-sync.sh).
Tres publican el repositorio y sus submódulos inicializados de hijos a padres; el
cuarto lista los PR pendientes. Git publica; `gh` gestiona issues, PR y metadatos.

| Alias | Qué hace |
|---|---|
| `git sync ["mensaje"]` | Confirma, integra, comprueba y publica cada repositorio. |
| `git syncPR ["mensaje"] [--issue N] [--descripcion TEXTO]` | `git sync`, más issue y PR listo para revisión, con sus metadatos. |
| `git syncPRmerge ["mensaje"] [--issue N]` | `git syncPR`, más la fusión de los PR listos. |
| `git syncPRlist [--bots]` | Lista, con su URL, los PR abiertos de tus repositorios y aquellos en los que eres autor, asignado o revisor, desde cualquier carpeta. Los de bots (Dependabot…) se cuentan aparte; `--bots` los muestra. |

Con `--staged` se confirma solo lo preparado con `git add` y los submódulos que
avanzaron; el resto del árbol queda intacto para otros trabajos en curso.

## Con y sin terminal

Con terminal, el alias pide lo que falta antes de confirmar nada:

- tu nombre y correo de Git, que se guardan en `~/.gitconfig`;
- una rama nueva si estás en la base (modos PR) o en un HEAD separado con cambios;
- la URL de un remoto ausente;
- `gh auth login`, si `gh` no tiene sesión;
- en `git syncPRmerge`, si quieres marcar listo un PR en borrador.

Sin terminal (agentes, CI) no pregunta: se detiene con el motivo y git tampoco
pide credenciales (`GIT_TERMINAL_PROMPT=0`). Los conflictos sin resolver lo
detienen antes del commit, en ambos casos.

## Publicar

Cada repositorio, empezando por los submódulos más profundos, sigue estos pasos:

1. `git add -A` y commit `usuario@host 12diciembre04:40 - mensaje`. El mensaje
   predeterminado es `Cambios en la matrix`; con `tunning.ref` se añade
   `(owner/repo#N)`. En Cloud Shell, el host es `CSE`. Con una clave configurada
   (`user.signingkey`, o una clave GPG secreta de tu `user.email`) el commit y los
   merges se firman aunque falte `commit.gpgsign`; `commit.gpgsign=false` explícito
   se respeta. Si la firma falla, se detiene sin publicar.
2. Integra mediante merge `<remoto>/<rama>`, `<remoto>/production` y, en los
   modos PR, `<remoto>/<base>`, cuando existen. Si el remoto registra para un
   submódulo un commit que el checkout local ya contiene, registra el local; si
   no lo contiene, se detiene. Si el merge tiene conflictos, se detiene:
   resuélvelos, `git add` y repite.
3. Ejecuta las comprobaciones sin stdin. Si una falla o cambia el árbol, se
   detienen ese repositorio y sus padres.
4. Publica con `git push --recurse-submodules=check` en `branch.<rama>.pushRemote`,
   `remote.pushDefault` o el remoto de la rama (`origin`), y crea el upstream si falta.

`.brand` y los repositorios `__X` (no `___X`) son de solo lectura: no se recorren
ni se modifican, y el padre registra su SHA tal como esté. Dentro de uno de
ellos como dependencia (por `.brand`, desde una subcarpeta o como submódulo), el
alias se niega; un `__X` se publica solo desde la raíz de su propio clon. Un submódulo con HEAD separado y sin cambios se omite;
si tiene cambios, el alias pide una rama nueva. Los submódulos sin clonar se omiten.

## PR

En cada repositorio con remoto en github.com y commits frente a su base:

- **Base:** `tunning.prBase` o la rama predeterminada en GitHub. Si la rama
  activa es la base, el alias pide una rama nueva antes de confirmar nada.
- **Issue:** el de `--issue` (solo en el repositorio raíz), si no el de
  `tunning.issue`, si no el que cierra el PR abierto, y si no uno nuevo sin
  casillas: la fusión del PR es la aceptación, así que ningún issue que crea el
  alias queda cerrado con casillas sin marcar.
- **Título:** el asunto del commit de esa ejecución, `usuario@equipo
  12diciembre06:20 - mensaje`. Sin commit, la misma firma con el mensaje o, si es
  el predeterminado, con el título del issue.
- **Descripción:** con `--descripcion`, el PR guarda el resumen de lo que hizo un
  agente de IA, como memoria para quien revisa. En un PR nuevo va en el cuerpo; en
  uno existente se añade una sección `### <asunto del commit>` por cada ejecución
  que confirma cambios. Sin `--descripcion`, el cuerpo es solo `Closes #N`.
- **PR:** `gh pr create` con `Closes #N`, o reutiliza el abierto. El issue se
  asigna a `tunning.responsible` o, si no está, al dueño del repositorio.
  `git syncPR` deja el PR listo para revisión (también marca listo uno en
  borrador) y solo le pide la revisión a esa persona, para que apruebe, rechace o
  pida cambios: nunca le asigna el PR. GitHub no permite pedírsela al autor del
  PR, que es quien lo crea; el alias lo avisa y la salida es una
  [App de los PR](#app-de-los-pr). `git syncPRmerge` crea el PR en borrador
  y se lo asigna.
- **Metadatos:** el PR hereda del issue las etiquetas, el hito y los Projects,
  con sus campos de selección única e iteración. También hereda del issue de
  `tunning.ref` si es del mismo repositorio, y suma `tunning.prLabels`. Si algo
  falla, avisa sin detenerse. Para los Projects, `gh` necesita el permiso
  `project` (`gh auth refresh -s project`).

## App de los PR

El autor de un PR es quien lo crea, y GitHub no deja que el autor revise su propio
PR. Con `tunning.prApp`, `git syncPR` crea y actualiza el issue y el PR con una
GitHub App tuya (autor `<app>[bot]`, como Copilot), y tú quedas solo como revisor:
puedes aprobar, rechazar o pedir cambios. No hay una segunda cuenta en la terminal.
Los commits y el `push` siguen siendo tuyos, con tu identidad y tu firma.
La App firma un JWT con su clave privada (`openssl`) y lo cambia por un token de
instalación de una hora; ni el JWT ni el token llegan a git, a las comprobaciones
o a la línea de comandos. `git syncPRmerge` usa tu cuenta.

Preparación, una sola vez:

1. Abre el [registro prellenado](https://github.com/settings/apps/new?url=https://github.com/JovannyCO/terminal-tuning&public=false&webhook_active=false&issues=write&pull_requests=write&contents=read)
   (privada, sin webhook; issues y PR de escritura, contenido de lectura), ponle
   un nombre y pulsa **Create GitHub App**.
2. En su página, anota el **App ID**, pulsa **Generate a private key** y guarda el
   archivo como `~/.config/tunning/app-pr.pem` (`chmod 600`).
3. **Install App** en tu cuenta, con todos los repositorios o los que publiques
   con `git syncPR`, y configura el alias:

   ```bash
   git config --global tunning.prApp APP_ID
   ```

Sin la clave o sin la App instalada en un repositorio, el alias se detiene con el
motivo antes de confirmar nada.

## Fusión

`git syncPRmerge` fusiona de hijos a padres, solo si:

- el PR no es borrador: `git syncPR` lo deja listo; el que crea
  `git syncPRmerge` nace en borrador y se marca listo con `gh pr ready` o
  respondiendo `s` cuando el alias lo pregunta;
- ni el issue ni los demás issues abiertos que cierra el PR tienen casillas
  `- [ ]` pendientes; si las tienen, el alias las muestra;
- las comprobaciones pasaron en esa misma ejecución, sobre ese SHA.

Con una clave configurada (la misma que firma los commits), el merge lo firmas tú:
el alias lo crea en local sin cambiar tu checkout (`git merge-tree` y
`git commit-tree -S`), con el mensaje de GitHub (`Merge pull request #N from
owner/rama` y el título), y lo envía a la base. GitHub marca el PR como fusionado y
el alias cierra los issues que siguen abiertos. Con `gh pr merge`, GitHub firmaría el
merge con su propia clave. Si hay conflictos, la firma falla o la base rechaza el
push (por ejemplo, si una protección exige fusionar por PR), se detiene sin fusionar.

Sin clave usa `gh pr merge --merge --match-head-commit <SHA>`. GitHub aplica sus
propias reglas (revisiones, protecciones) y no se usa `--admin`. Si una fusión
falla, los padres se detienen. Marcar una casilla afirma que el
criterio se cumplió y se verificó; que pasen las pruebas no basta.

## Configuración

| Clave | Uso |
|---|---|
| `tunning.test` | Comprobación; admite varios valores (`git config --add`) y se ejecuta con `bash -c` en la raíz del repositorio. Sin valores: `bash scripts/verify.sh`, si existe. |
| `tunning.prBase` | Base de los PR. |
| `tunning.issue` | Issue del repositorio (útil en submódulos). |
| `tunning.responsible` | Responsable de los issues y revisor de los PR de `git syncPR`. |
| `tunning.prApp` | App ID de la GitHub App que crea issues y PR en `git syncPR`; su clave va en `~/.config/tunning/app-pr.pem`: [App de los PR](#app-de-los-pr). |
| `tunning.prLabels` | Etiquetas adicionales del PR; admite varios valores. |
| `tunning.ref` | `owner/repo#N` de la celda: sufijo del commit y metadatos del PR. |

Después de cambiar el checkout, reinstala con `bash setup.sh --no-packages`.

[![Fusiona solo lo que está listo: PR listo, casillas marcadas y pruebas del mismo SHA](../assets/brand/flujo-git-pr-terminal-tuning-jovanny-co-footer.png)](#configuración)

[Revisar la configuración →](#configuración)
