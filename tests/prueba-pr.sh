#!/usr/bin/env bash
# shellcheck disable=SC2034  # Las aserciones usan sus variables dentro de eval.
# Modos PR de git sync contra un GitHub simulado (ssh falso + gh con estado), sin red.
# Lo ejecuta: bash scripts/verify.sh --completo
set -uo pipefail
PRUEBAS=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
SYNC=$PRUEBAS/../scripts/git-sync.sh F=$PRUEBAS/github-falso
E=$(mktemp -d /tmp/tunning-prueba-pr.XXXXXX)
export GITHUB_FALSO=$E/github GH_ESTADO=$E/gh GIT_SSH_COMMAND=$F/ssh PATH=$F:$PATH
export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=commit.gpgsign GIT_CONFIG_VALUE_0=false
# Configuración global y de la App aisladas: tu ~/.gitconfig y tu clave no entran en la prueba.
export GIT_CONFIG_GLOBAL=$E/gitconfig GIT_CONFIG_NOSYSTEM=1 XDG_CONFIG_HOME=$E/config
printf '[user]\n\tname = Persona Prueba\n\temail = prueba@example.invalid\n' > "$GIT_CONFIG_GLOBAL"
mkdir -p "$GITHUB_FALSO/prueba" "$GH_ESTADO"
ok=0 mal=0
SECCION=''
seccion() { SECCION=$1; }
afirmar() { if eval "$2"; then ok=$((ok+1)); else printf '  FALLA [%s] %s\n' "$SECCION" "$1"; mal=$((mal+1)); fi; }
correr() { (cd "$E/pr" && bash "$SYNC" "$@" </dev/null) >"$E/salida.log" 2>&1; }
correr_tty() { local r=$1; shift; (cd "$E/pr" && printf '%b' "$r" | script -qec "$(printf '%q ' bash "$SYNC" "$@")" /dev/null) >"$E/salida.log" 2>&1; }
en_log() { grep -q -- "$1" "$GH_ESTADO/log"; }

git init -q --bare -b main "$GITHUB_FALSO/prueba/pr.git"
git clone -q ssh://git@github.com/prueba/pr.git "$E/pr" 2>/dev/null; cd "$E/pr" || exit
echo base > a.txt; git add -A; git commit -qm base; git push -q origin HEAD:main
git config tunning.responsible revisora; git switch -qc 30-trabajo; echo cambio >> a.txt

seccion '1. syncPR crea issue sin casillas y PR listo para revisión que lo cierra'
correr --tunning-mode=syncPR "Cambio de prueba"; estado=$?
afirmar 'termina bien' '[[ $estado == 0 ]]'
afirmar 'rama publicada' '[[ $(git -C "$GITHUB_FALSO/prueba/pr.git" rev-parse 30-trabajo) == $(git rev-parse HEAD) ]]'
afirmar 'issue #1 sin casillas: la fusión es la aceptación' '! grep -q "^- \[" "$GH_ESTADO/1/cuerpo" && grep -q "Cambios de .30-trabajo. hacia .main." "$GH_ESTADO/1/cuerpo"'
afirmar 'PR #2 listo (no borrador) con Closes #1' '[[ $(cat "$GH_ESTADO/2/borrador") == false && $(cat "$GH_ESTADO/2/cuerpo") == "Closes #1" ]] && en_log "pr create .*--draft=false" && grep -q "PR #2 creado:" "$E/salida.log"'
afirmar 'título del PR = asunto del commit' '[[ $(cat "$GH_ESTADO/2/titulo") == "$(git log -1 --format=%s --no-merges)" ]] && grep -Eq "^[^@ ]+@[^ ]+ [0-9]{1,2}[a-z]+[0-9]{2}:[0-9]{2} - Cambio de prueba$" "$GH_ESTADO/2/titulo"'
afirmar 'syncPR pide la revisión al responsable y no le asigna el PR' 'en_log "pulls/2/requested_reviewers -f reviewers\[\]=revisora" && ! en_log "issues/2/assignees" && grep -q "Revisión del PR #2 pedida a revisora" "$E/salida.log"'

seccion '2. Repetir syncPR reutiliza issue y PR; un borrador anterior pasa a listo'
echo true > "$GH_ESTADO/2/borrador"
correr --tunning-mode=syncPR; estado=$?
afirmar 'sin issue ni PR nuevos' '[[ $estado == 0 && $(cat "$GH_ESTADO/contador") == 2 ]] && grep -q "PR #2 actualizado (issue #1)" "$E/salida.log"'
afirmar 'marca listo el borrador' 'en_log "pr ready 2 -R prueba/pr" && [[ $(cat "$GH_ESTADO/2/borrador") == false ]]'
lineas=$(wc -l < "$GH_ESTADO/log"); correr --tunning-mode=syncPR; estado=$?
afirmar 'un PR ya listo no se toca' '[[ $estado == 0 ]] && ! tail -n +"$((lineas+1))" "$GH_ESTADO/log" | grep -q "pr ready"'

seccion '2a. Si el responsable es el autor del PR: avisa y no le asigna el PR'
echo revisora > "$GH_ESTADO/yo"; echo revisora > "$GH_ESTADO/2/autor"
correr --tunning-mode=syncPR; estado=$?
afirmar 'avisa con la salida y no asigna' '[[ $estado == 0 ]] && grep -q "GitHub no deja pedir la revisión del PR #2 a su autor (revisora): configura una App de los PR" "$E/salida.log" && ! en_log "issues/2/assignees"'
rm -f "$GH_ESTADO/yo"; echo autor > "$GH_ESTADO/2/autor"

seccion '2b. Si gh no puede leer los cierres, se detiene sin duplicar issue ni fusionar'
touch "$GH_ESTADO/falla-cierres"
correr --tunning-mode=syncPR; estado=$?
afirmar 'syncPR se detiene sin issue nuevo' '[[ $estado != 0 && $(cat "$GH_ESTADO/contador") == 2 ]] && grep -q "No pude leer los issues que cierra el PR #2" "$E/salida.log"'
correr --tunning-mode=syncPRmerge; estado=$?
afirmar 'syncPRmerge se detiene sin fusionar' '[[ $estado != 0 ]] && ! en_log "pr merge"'
rm -f "$GH_ESTADO/falla-cierres"

seccion '3. syncPRmerge muestra las casillas pendientes y no fusiona'
printf -- '- [ ] Criterio del issue\n' > "$GH_ESTADO/1/cuerpo"
lineas=$(wc -l < "$GH_ESTADO/log"); correr --tunning-mode=syncPRmerge; estado=$?
afirmar 'se detiene' '[[ $estado != 0 ]]'
afirmar 'muestra la casilla' 'grep -q "El issue #1 tiene casillas pendientes:" "$E/salida.log" && grep -q "\- \[ \] Criterio del issue" "$E/salida.log"'
afirmar 'ni ready ni merge ni revisión' '! tail -n +"$((lineas+1))" "$GH_ESTADO/log" | grep -q "pr ready\|pr merge\|requested_reviewers"'

seccion '4. Issues cerrados se ignoran; sin terminal un borrador se detiene'
echo true > "$GH_ESTADO/2/borrador"; lineas=$(wc -l < "$GH_ESTADO/log")
sed -i 's/^- \[ \]/- [x]/' "$GH_ESTADO/1/cuerpo"
mkdir -p "$GH_ESTADO/9"; printf -- '- [ ] criterio olvidado\n' > "$GH_ESTADO/9/cuerpo"; echo CLOSED > "$GH_ESTADO/9/estado"
printf 'Closes #1\n\nCloses #9' > "$GH_ESTADO/2/cuerpo"
correr --tunning-mode=syncPRmerge; estado=$?
afirmar 'no menciona el issue cerrado' '! grep -q "#9" "$E/salida.log"'
afirmar 'se detiene por borrador' '[[ $estado != 0 ]] && grep -q "El PR #2 es borrador" "$E/salida.log" && ! tail -n +"$((lineas+1))" "$GH_ESTADO/log" | grep -q "pr ready"'

seccion '5. Con terminal: «n» no marca listo; «s» marca listo y fusiona ese SHA'
correr_tty 'n\n' --tunning-mode=syncPRmerge; estado=$?
afirmar 'pregunta y respeta el no' '[[ $estado != 0 ]] && grep -q "¿Marcarlo listo y fusionarlo?" "$E/salida.log" && ! tail -n +"$((lineas+1))" "$GH_ESTADO/log" | grep -q "pr ready"'
correr_tty 's\n' --tunning-mode=syncPRmerge; estado=$?
afirmar 'marca listo y fusiona' '[[ $estado == 0 ]] && en_log "pr ready 2" && en_log "pr merge 2 -R prueba/pr --merge --match-head-commit $(git rev-parse HEAD)"'

seccion '6. gh sin sesión: sin terminal se detiene; con terminal lanza gh auth login'
touch "$GH_ESTADO/sin-sesion"; git switch -qc 31-otra; echo otra >> a.txt
correr --tunning-mode=syncPR "Otra"; estado=$?
afirmar 'sin terminal se detiene antes de confirmar' '[[ $estado != 0 ]] && grep -q "gh no está autenticado" "$E/salida.log" && [[ -n $(git status --porcelain) ]]'
correr_tty '' --tunning-mode=syncPR "Otra"; estado=$?
afirmar 'con terminal inicia sesión y publica' '[[ $estado == 0 ]] && grep -q "iniciando gh auth login" "$E/salida.log" && en_log "auth login" && [[ $(git -C "$GITHUB_FALSO/prueba/pr.git" rev-parse 31-otra) == $(git rev-parse HEAD) ]]'

seccion '6b. syncPRmerge crea su PR nuevo en borrador y no lo fusiona sin marcarlo listo'
git switch -qc 33-merge; echo merge >> a.txt
correr --tunning-mode=syncPRmerge "Para fusionar"; estado=$?
pr=$(grep -o 'PR #[0-9]* creado' "$E/salida.log" | grep -o '[0-9]*')
afirmar 'borrador, asignado y sin fusionar' '[[ $estado != 0 && -n $pr && $(cat "$GH_ESTADO/$pr/borrador") == true ]] && en_log "issues/$pr/assignees -f assignees\[\]=revisora" && ! en_log "pr merge $pr"'

seccion '7. tunning.prApp: una GitHub App crea issue y PR; el responsable revisa'
git switch -q 30-trabajo; git switch -qc 32-app; git config tunning.prApp 12345
git config tunning.test 'echo "TOKEN-EN-PRUEBAS=[${GH_TOKEN:-}]"'
echo app >> a.txt; antes=$(git rev-parse HEAD)
correr --tunning-mode=syncPR "Por la App"; estado=$?
afirmar 'sin clave: se detiene antes de confirmar' '[[ $estado != 0 && $(git rev-parse HEAD) == "$antes" ]] && grep -q "Falta la clave de la App de los PR" "$E/salida.log"'
mkdir -p "$XDG_CONFIG_HOME/tunning"; openssl genrsa -out "$XDG_CONFIG_HOME/tunning/app-pr.pem" 2048 2>/dev/null
openssl rsa -in "$XDG_CONFIG_HOME/tunning/app-pr.pem" -pubout -out "$GH_ESTADO/app.pub" 2>/dev/null; echo 12345 > "$GH_ESTADO/app-id"
touch "$GH_ESTADO/app-sin-instalar"
correr --tunning-mode=syncPR "Por la App"; estado=$?
afirmar 'sin instalar en el repositorio: se detiene antes de confirmar' '[[ $estado != 0 && $(git rev-parse HEAD) == "$antes" ]] && grep -q "La App de los PR no está instalada en prueba/pr" "$E/salida.log"'
rm -f "$GH_ESTADO/app-sin-instalar"; lineas=$(wc -l < "$GH_ESTADO/log")
correr --tunning-mode=syncPR "Por la App"; estado=$?
nuevas() { tail -n +"$((lineas+1))" "$GH_ESTADO/log"; }
afirmar 'JWT firmado con la clave y verificado: token de instalación' 'nuevas | grep -q "^\[curl\] JWT válido https://api.github.com/repos/prueba/pr/installation" && nuevas | grep -q "^\[curl\] JWT válido https://api.github.com/app/installations/77/access_tokens"'
afirmar 'la App crea issue y PR' '[[ $estado == 0 ]] && nuevas | grep -q "^\[token-app-prueba\[bot\]\] pr create" && nuevas | grep -q "^\[token-app-prueba\[bot\]\] issue create"'
pr=$(grep -o 'PR #[0-9]* creado' "$E/salida.log" | grep -o '[0-9]*')
afirmar 'pide la revisión a la responsable y no le asigna el PR' '[[ -n $pr ]] && nuevas | grep -q "requested_reviewers -f reviewers\[\]=revisora" && grep -q "Revisión del PR #$pr pedida a revisora" "$E/salida.log" && ! nuevas | grep -q "issues/$pr/assignees"'
afirmar 'ni el token ni el JWT llegan a las comprobaciones' 'grep -q "TOKEN-EN-PRUEBAS=\[\]" "$E/salida.log"'
afirmar 'ni el token ni el JWT aparecen en la línea de comandos' '! sed "s/^\[[^ ]*\] //" "$GH_ESTADO/log" | grep -q "token-\|eyJ"'
lineas=$(wc -l < "$GH_ESTADO/log")
correr --tunning-mode=syncPRmerge; estado=$?
afirmar 'syncPRmerge usa tu cuenta' '[[ -n $(nuevas) ]] && ! nuevas | grep -q "^\[token-\|^\[curl\]"'

seccion '7b. Con clave GPG, syncPRmerge firma el merge del PR en local y lo envía a la base'
# Clave GPG temporal en un GNUPGHOME aislado; GIT_CONFIG_COUNT=0 quita el commit.gpgsign=false de la prueba.
git config --unset tunning.prApp; export GNUPGHOME=$E/gnupg TUNNING_ESPERA_GITHUB=0; mkdir -m 700 "$GNUPGHOME"
gpg --batch --quiet --passphrase '' --quick-gen-key 'Persona Prueba <prueba@example.invalid>' ed25519 sign never 2>/dev/null
desnudo=$GITHUB_FALSO/prueba/pr.git
git fetch -q origin; git switch -qc 34-firmado origin/main; echo firmado > f.txt
correr --tunning-mode=syncPR "Merge firmado"; pr=$(grep -o 'PR #[0-9]* creado' "$E/salida.log" | grep -o '[0-9]*')
issue=$(grep -o 'Closes #[0-9]*' "$GH_ESTADO/$pr/cuerpo" | grep -o '[0-9]*' | head -1)
cabeza=$(git rev-parse HEAD); lineas=$(wc -l < "$GH_ESTADO/log")
GIT_CONFIG_COUNT=0 correr --tunning-mode=syncPRmerge; estado=$?
afirmar 'fusiona sin gh pr merge: el merge llega a main con el PR como segundo padre' '[[ $estado == 0 && $(git -C "$desnudo" rev-parse main^2) == "$cabeza" ]] && ! nuevas | grep -q "pr merge"'
afirmar 'merge firmado con la clave del usuario y a su nombre' '[[ $(git -C "$desnudo" log -1 --format="%G? %an %cn" main) == "G Persona Prueba Persona Prueba" ]]'
afirmar 'mensaje como el de GitHub, con el título del PR' '[[ $(git -C "$desnudo" log -1 --format=%s main) == "Merge pull request #$pr from prueba/34-firmado" ]] && git -C "$desnudo" log -1 --format=%b main | grep -q "Merge firmado"'
afirmar 'el checkout no cambia' '[[ $(git branch --show-current) == 34-firmado && $(git rev-parse HEAD) == "$cabeza" && -z $(git status --porcelain) ]]'
afirmar 'PR fusionado e issue cerrado' 'grep -q "PR #$pr fusionado con tu firma" "$E/salida.log" && [[ -n $issue && $(cat "$GH_ESTADO/$issue/estado") == CLOSED ]]'
git fetch -q origin; git switch -qc 35-falla origin/main; echo falla > g.txt
correr --tunning-mode=syncPR "Firma que falla"; pr=$(grep -o 'PR #[0-9]* creado' "$E/salida.log" | grep -o '[0-9]*')
main_antes=$(git -C "$desnudo" rev-parse main); git config user.signingkey 0000000000000000
GIT_CONFIG_COUNT=0 correr --tunning-mode=syncPRmerge; estado=$?
afirmar 'si la firma falla se detiene: ni merge en main ni gh pr merge' '[[ $estado != 0 && $(git -C "$desnudo" rev-parse main) == "$main_antes" ]] && grep -q "No se pudo firmar el merge del PR #$pr" "$E/salida.log" && ! en_log "pr merge $pr"'
git config --unset user.signingkey; unset GNUPGHOME TUNNING_ESPERA_GITHUB

seccion '8. git syncPRlist: fuera de un repo, sin repetidos, orden natural, bots aparte'
B=$GH_ESTADO/busqueda; mkdir -p "$B"
printf 'prueba/b#10\tlisto\tDiez\thttps://github.com/prueba/b/pull/10\tUser\nprueba/b#2\tborrador\tDos\thttps://github.com/prueba/b/pull/2\tUser\nprueba/b#3\tlisto\tBump x\thttps://github.com/prueba/b/pull/3\tBot\n' > "$B/owner"
printf 'prueba/b#2\tborrador\tDos\thttps://github.com/prueba/b/pull/2\tUser\notra/c#1\tlisto\tUno\thttps://github.com/otra/c/pull/1\tUser\n' > "$B/author"
printf 'otra/c#1\tlisto\tUno\thttps://github.com/otra/c/pull/1\tUser\n' > "$B/review-requested"; echo 40 > "$B/dependabot"
listar() { (cd "$E" && bash "$SYNC" --tunning-mode=syncPRlist "$@" </dev/null) >"$E/salida.log" 2>&1; }
lineas=$(wc -l < "$GH_ESTADO/log"); listar; estado=$?
afirmar 'lista en orden natural y sin repetidos' '[[ $estado == 0 && $(grep -E "^[^ ]" "$E/salida.log" | head -3 | cut -d" " -f1 | tr "\n" " ") == "otra/c#1 prueba/b#2 prueba/b#10 " ]]'
afirmar 'cada PR con su URL en la línea siguiente' 'grep -A1 "^prueba/b#2  \[borrador\]  Dos$" "$E/salida.log" | grep -qx "    https://github.com/prueba/b/pull/2"'
afirmar 'bots aparte: Dependabot contado en GitHub y otros filtrados' '! grep -q "Bump x" "$E/salida.log" && grep -qx "3 PR abiertos. Además, 41 de bots (Dependabot…): git syncPRlist --bots" "$E/salida.log"'
afirmar 'Dependabot excluido en la búsqueda' '[[ $(nuevas | grep -c "search prs.*-- -author:app/dependabot") == 4 ]]'
listar --bots; estado=$?
afirmar '--bots muestra todos' '[[ $estado == 0 ]] && grep -q "Bump x" "$E/salida.log" && grep -qx "4 PR abiertos." "$E/salida.log"'
touch "$GH_ESTADO/falla-busqueda-review-requested"; listar; estado=$?
afirmar 'una búsqueda fallida no deja lista incompleta' '[[ $estado != 0 ]] && grep -q "la lista no estaría completa" "$E/salida.log" && ! grep -q "PR abiertos" "$E/salida.log"'
rm -f "$GH_ESTADO/falla-busqueda-review-requested" "$B"/*; listar; estado=$?
afirmar 'sin PR' '[[ $estado == 0 ]] && grep -qx "Sin PR abiertos." "$E/salida.log"'
correr --tunning-mode=sync --bots; estado=$?
afirmar '--bots solo vale en syncPRlist' '[[ $estado != 0 ]] && grep -q -- "--bots solo vale en syncPRlist" "$E/salida.log"'

seccion '9. --descripcion: memoria de lo hecho por IA en el PR'
git config --unset tunning.prApp; git config --unset tunning.test
git switch -q 30-trabajo; git switch -qc 35-ia; echo ia >> a.txt
correr --tunning-mode=syncPR "Cambio de IA" --descripcion "Resumen uno."; estado=$?
pr=$(grep -o 'PR #[0-9]* creado' "$E/salida.log" | grep -o '[0-9]*'); asunto1=$(git log -1 --format=%s --no-merges)
afirmar 'PR nuevo: título del commit y descripción bajo su asunto' '[[ $estado == 0 && $(cat "$GH_ESTADO/$pr/titulo") == "$asunto1" && $(cat "$GH_ESTADO/$pr/cuerpo") == "Closes #$((pr-1))"$'"'"'\n\n### '"'"'"$asunto1"$'"'"'\n\nResumen uno.'"'"' ]]'
echo ia2 >> a.txt; correr --tunning-mode=syncPR "Segundo cambio" --descripcion "Resumen dos."; estado=$?; asunto2=$(git log -1 --format=%s --no-merges)
afirmar 'PR existente: añade una sección por cambio confirmado' '[[ $estado == 0 ]] && grep -qx "### $asunto2" "$GH_ESTADO/$pr/cuerpo" && grep -qx "Resumen dos." "$GH_ESTADO/$pr/cuerpo" && grep -qx "Resumen uno." "$GH_ESTADO/$pr/cuerpo"'
antes=$(cat "$GH_ESTADO/$pr/cuerpo"); correr --tunning-mode=syncPR --descripcion "Resumen tres."; estado=$?
afirmar 'sin cambios confirmados no se duplica' '[[ $estado == 0 && $(cat "$GH_ESTADO/$pr/cuerpo") == "$antes" ]]'
correr --tunning-mode=sync --descripcion "x"; estado=$?
afirmar '--descripcion solo en modos PR' '[[ $estado != 0 ]] && grep -q -- "--descripcion necesita texto y un modo PR" "$E/salida.log"'

if ((mal)); then printf '%s: %s OK, %s fallos. Fixture: %s\n' "${0##*/}" "$ok" "$mal" "$E"; exit 1; fi
rm -rf -- "$E"; printf '%s: %s OK.\n' "${0##*/}" "$ok"
