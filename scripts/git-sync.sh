#!/usr/bin/env bash
# git sync, syncPR y syncPRmerge publican el repositorio y sus submódulos apoyándose en git y gh;
# git syncPRlist lista los PR abiertos de todos tus repositorios.
set -euo pipefail

AYUDA='Uso: git sync ["mensaje"] [--staged]
     git syncPR ["mensaje"] [--issue N] [--descripcion TEXTO] [--staged]
     git syncPRmerge ["mensaje"] [--issue N] [--descripcion TEXTO] [--staged]
     git syncPRlist [--bots]
De hijos a padres: confirma, integra <remoto>/<rama> y production, comprueba y publica.
syncPR prepara issue y PR listos para revisión (con tunning.prApp, una GitHub App tuya
los crea y el responsable los revisa); syncPRmerge además fusiona los PR listos cuyo issue no tenga
casillas pendientes. syncPRlist muestra, con su URL, los PR abiertos de tus
repositorios y aquellos en los que eres autor, asignado o revisor; los de bots
(Dependabot…) se cuentan aparte y --bots los muestra. .brand y __X son de solo lectura; un __X se publica desde la raíz de su clon.
Comprobaciones: tunning.test (varios valores) o bash scripts/verify.sh.
--staged confirma solo lo preparado y los submódulos que avanzaron. --descripcion (agentes
de IA) deja en el PR el resumen de lo que confirmó la ejecución.
Con terminal pide lo que falta (identidad, rama, remoto, gh auth login); sin ella
termina sin esperar respuestas. Ver docs/GIT-PR.md.'

MODO=sync
if [[ ${1-} == --tunning-mode=* ]]; then MODO=${1#*=}; shift; fi
fallar() { printf 'git %s: %s\n' "$MODO" "$1" >&2; exit 1; }
case $MODO in sync|syncPR|syncPRmerge|syncPRlist) ;; *) fallar "Modo desconocido: $MODO." ;; esac

ISSUE='' DESCRIPCION='' SOLO_PREPARADO=false CON_BOTS=false
declare -a mensajes=()
while (($#)); do
    case $1 in
        -h|--help) printf '%s\n' "$AYUDA"; exit 0 ;;
        --staged) SOLO_PREPARADO=true; shift ;;
        --bots) [[ $MODO == syncPRlist ]] || fallar '--bots solo vale en syncPRlist.'; CON_BOTS=true; shift ;;
        --descripcion)
            [[ $MODO =~ ^syncPR(merge)?$ && -n ${2-} ]] || fallar '--descripcion necesita texto y un modo PR.'
            DESCRIPCION=$2; shift 2 ;;
        --issue)
            [[ $MODO != sync && ${2-} =~ ^[1-9][0-9]*$ ]] || fallar '--issue necesita un número y un modo PR.'
            ISSUE=$2; shift 2 ;;
        --) shift; mensajes+=("$@"); break ;;
        *) mensajes+=("$1"); shift ;;
    esac
done
MENSAJE=${mensajes[*]:-Cambios en la matrix}

# git syncPRlist: funciona en cualquier carpeta. Una búsqueda por relación, en paralelo; sin --bots,
# Dependabot se excluye en GitHub y solo se cuenta. Si una búsqueda falla, no se muestra una lista incompleta.
if [[ $MODO == syncPRlist ]]; then
    command -v gh >/dev/null || fallar 'Necesita GitHub CLI: sudo apt install gh.'
    yo=$(GH_PROMPT_DISABLED=1 gh api user -q .login) || fallar 'gh no está autenticado en github.com (gh auth login).'
    temporal=$(mktemp -d); trap 'rm -rf -- "$temporal"' EXIT
    sin_dependabot=(); [[ $CON_BOTS == true ]] || sin_dependabot=(-- -author:app/dependabot)
    trabajos=0
    for filtro in "--owner=$yo" --author=@me --assignee=@me --review-requested=@me; do
        GH_PROMPT_DISABLED=1 gh search prs --state=open --limit=1000 "$filtro" --json repository,number,isDraft,title,url,author \
            -q '.[] | [.repository.nameWithOwner + "#" + (.number | tostring), (if .isDraft then "borrador" else "listo" end), .title, .url, .author.type] | @tsv' \
            "${sin_dependabot[@]}" > "$temporal/$trabajos.tsv" &
        trabajos=$((trabajos + 1))
    done
    if [[ $CON_BOTS == false ]]; then
        GH_PROMPT_DISABLED=1 gh api -X GET search/issues -f q="is:pr is:open user:$yo author:app/dependabot" -F per_page=1 -q .total_count > "$temporal/dependabot" &
        trabajos=$((trabajos + 1))
    fi
    while ((trabajos--)); do wait -n || fallar 'gh no pudo buscar los PR; la lista no estaría completa.'; done
    total=0 bots=0
    [[ ! -s $temporal/dependabot ]] || bots=$(< "$temporal/dependabot")
    while IFS=$'\t' read -r pr estado titulo url tipo; do
        if [[ $tipo == Bot && $CON_BOTS == false ]]; then bots=$((bots + 1)); continue; fi
        printf '%s  [%s]  %s\n    %s\n' "$pr" "$estado" "$titulo" "$url"; total=$((total + 1))
    done < <(sort -t $'\t' -k1,1V -u "$temporal"/*.tsv)
    if ((total)); then printf '%s PR abiertos.' "$total"; else printf 'Sin PR abiertos.'; fi
    if ((bots)); then printf ' Además, %s de bots (Dependabot…): git syncPRlist --bots' "$bots"; fi
    printf '\n'
    exit 0
fi

# Con terminal se pide lo que falta; sin ella (agentes, CI) nada queda esperando una respuesta.
if [[ -t 0 && -t 2 ]]; then INTERACTIVO=true; else INTERACTIVO=false; export GIT_TERMINAL_PROMPT=0; fi
# Sin variables locales: read escribe directamente en la del llamador.
preguntar() {
    [[ $INTERACTIVO == true ]] || return 1
    read -rep "git $MODO: $1 " "$2" && [[ -n ${!2} ]]
}

RAIZ=$(git rev-parse --show-toplevel) || exit 1
REPO=$RAIZ RAMA='' REMOTO='' PUBLICAR_EN='' YO='' TOKEN_PR='' APP_PR='' AUTOR_APP=''
declare -a ORDEN=()
declare -A SLUG=() BASE=() PR=() INCIDENCIA=() ASUNTO=() TOKEN_APP=()

g() { GIT_LITERAL_PATHSPECS=1 git -C "$REPO" -c submodule.recurse=false "$@"; }
# TOKEN_PR (token de la App de tunning.prApp) va solo a gh, sin exportarse: no llega a git ni a las comprobaciones.
gh_() { if [[ -n $TOKEN_PR ]]; then GH_TOKEN=$TOKEN_PR GH_PROMPT_DISABLED=1 gh "$@"; else GH_PROMPT_DISABLED=1 gh "$@"; fi; }
rotulo() { if [[ $1 == "$RAIZ" ]]; then printf .; else printf '%s' "${1#"$RAIZ"/}"; fi; }
avisar() { printf '=> [%s] %s\n' "$(rotulo "$REPO")" "$1"; }
detener() { fallar "[$(rotulo "$REPO")] $1"; }
es_solo_lectura() { local nombre=${1##*/}; [[ $nombre == .brand || $nombre =~ ^__[^_] ]]; }
# Un __X se publica solo desde la raíz de su propio clon. Como dependencia no: por .brand (el PWD lógico lo
# conserva; desde una subcarpeta el alias pasa a la raíz física y deja GIT_PREFIX) ni como submódulo de otro repo.
es_dependencia() {
    [[ /${PWD#/}/ == */.brand/* || -n ${GIT_PREFIX-} || -n $(git rev-parse --show-superproject-working-tree) ]]
}
# Rutas de los submódulos registrados en el índice, separadas por NUL.
submodulos() { git -C "$1" ls-files -z --stage | grep -z '^160000 ' | while IFS= read -r -d '' e; do printf '%s\0' "${e#*$'\t'}"; done; }

# Hijos antes que padres; las dependencias de solo lectura y los submódulos sin clonar no se recorren.
recorrer() {
    local ruta
    while IFS= read -r -d '' ruta; do
        ruta="$1/$ruta"
        if [[ -e $ruta/.git ]] && ! es_solo_lectura "$ruta"; then recorrer "$ruta"; fi
    done < <(submodulos "$1")
    ORDEN+=("$1")
}

# Rama, remoto de integración y remoto de publicación del repositorio actual (RAMA vacía si HEAD está separado).
leer_rama() {
    local remoto url
    RAMA=$(g symbolic-ref --quiet --short HEAD) || RAMA=
    [[ -n $RAMA ]] || return 0
    REMOTO=$(g config --get "branch.$RAMA.remote") || REMOTO=origin
    PUBLICAR_EN=$(g config --get "branch.$RAMA.pushRemote") || PUBLICAR_EN=$(g config --get remote.pushDefault) || PUBLICAR_EN=$REMOTO
    for remoto in "$REMOTO" "$PUBLICAR_EN"; do
        g remote get-url "$remoto" >/dev/null 2>&1 && continue
        preguntar "Falta el remoto $remoto. URL del repositorio:" url || detener "La rama $RAMA no tiene remoto ($remoto)."
        g remote add "$remoto" "$url" || detener "No pude crear el remoto $remoto."
    done
}

# Crea y activa una rama con el nombre que dé el usuario (solo con terminal).
nueva_rama() {
    local nombre
    preguntar "$1 Nombre de la rama nueva (p. ej., 123-cambio):" nombre || return 1
    g check-ref-format --branch "$nombre" >/dev/null || detener "Nombre de rama inválido: $nombre."
    g switch --quiet -c "$nombre" || detener "No pude crear la rama $nombre."
    leer_rama
}

repositorio_github() {
    local url; url=$(g remote get-url "$PUBLICAR_EN"); url=${url%/}; url=${url%.git}
    case $url in
        git@github.com:*) printf '%s' "${url#git@github.com:}" ;;
        ssh://git@github.com/*) printf '%s' "${url#ssh://git@github.com/}" ;;
        https://github.com/*) printf '%s' "${url#https://github.com/}" ;;
    esac
}

sin_cambios() { [[ -z $(g status --porcelain --untracked-files=all --ignore-submodules=dirty) ]]; }
limpio() { if [[ $SOLO_PREPARADO == true ]]; then g diff --cached --quiet; else sin_cambios; fi; }

# usuario@equipo 12diciembre04:40: inicio de los commits y de los títulos de PR.
# Firma criptográfica: con una clave configurada (user.signingkey, o una clave GPG secreta del correo
# de Git), los commits y merges de sync se firman aunque falte commit.gpgsign. Un commit.gpgsign=false
# explícito es decisión del usuario y se respeta. Si la firma falla, el commit no se crea y nada se publica.
opcion_firma() {
    local activa clave formato programa correo
    activa=$(g config --type=bool --get commit.gpgsign 2>/dev/null) || activa=''
    [[ $activa != false ]] || return 0
    clave=$(g config --get user.signingkey) || clave=''
    if [[ -n $clave ]]; then printf -- '-S'; return 0; fi
    formato=$(g config --get gpg.format) || formato=openpgp
    [[ $formato == openpgp ]] || return 0
    programa=$(g config --get gpg.openpgp.program || g config --get gpg.program) || programa=gpg
    correo=$(g config --get user.email) || return 0
    command -v "$programa" >/dev/null || return 0
    if "$programa" --batch --list-secret-keys --with-colons -- "<$correo>" 2>/dev/null | grep -q '^sec:'; then printf -- '-S'; fi
}

firma() {
    local meses=(enero febrero marzo abril mayo junio julio agosto septiembre octubre noviembre diciembre) equipo dia mes hora
    equipo=$(hostname)
    if [[ ${TUNNING_PROFILE-} == cloudshell || -n ${CLOUD_SHELL-} || -e /google/devshell/bashrc.google ]]; then equipo=CSE; fi
    read -r dia mes hora < <(date '+%-d %-m %H:%M')
    printf '%s@%s %s%s%s' "$(id -un)" "$equipo" "$dia" "${meses[mes-1]}" "$hora"
}

confirmar() {
    local ref ruta asunto; local -a hijos=()
    if [[ $SOLO_PREPARADO == true ]]; then
        while IFS= read -r -d '' ruta; do [[ ! -e $REPO/$ruta/.git ]] || hijos+=("$ruta"); done < <(submodulos "$REPO")
        if ((${#hijos[@]})); then g add -- "${hijos[@]}"; fi
    else g add -A; fi
    if g diff --cached --quiet; then return 0; fi
    ref=$(g config --get tunning.ref) || ref=
    [[ $ref =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+#[1-9][0-9]*$ ]] || ref=
    asunto="$(firma) - $1${ref:+ ($ref)}"
    local firmar; firmar=$(opcion_firma)
    g commit --quiet ${firmar:+"$firmar"} -m "$asunto" ||
        detener "No se pudo crear el commit${firmar:+ firmado}: revisa tu clave (git config user.signingkey, gpg --list-secret-keys). No se publicó nada."
    # El asunto del cambio de esta ejecución titula el PR y encabeza su descripción.
    [[ $1 != "$MENSAJE" ]] || ASUNTO[$REPO]=$asunto
    avisar "Confirmado $(g rev-parse --short HEAD): $1"
}

# Tras integrar, cada submódulo debe contener lo que el remoto registra; si es así, se registra el local.
conciliar_submodulos() {
    local ruta registrado actual
    while IFS= read -r -d '' ruta; do
        [[ -e $REPO/$ruta/.git ]] || continue
        registrado=$(g rev-parse "HEAD:$ruta"); actual=$(git -C "$REPO/$ruta" rev-parse HEAD)
        [[ $registrado != "$actual" ]] || continue
        git -C "$REPO/$ruta" merge-base --is-ancestor "$registrado" "$actual" 2>/dev/null ||
            detener "El remoto registra en $ruta el commit ${registrado:0:12}, que su checkout no contiene; intégralo y repite."
        g add -- "$ruta"
    done < <(submodulos "$REPO")
    confirmar 'Registrar submódulos'
}

integrar() {
    local rama
    # Refspec explícito: independiente de remote.<nombre>.fetch.
    g fetch --quiet --prune --no-recurse-submodules "$REMOTO" "+refs/heads/*:refs/remotes/$REMOTO/*"
    for rama in "$RAMA" production ${BASE[$REPO]:+"${BASE[$REPO]}"}; do
        g rev-parse --verify --quiet "refs/remotes/$REMOTO/$rama" >/dev/null || continue
        if ! g merge-base --is-ancestor "$REMOTO/$rama" HEAD; then
            avisar "Integrando $REMOTO/$rama..."
            local firmar; firmar=$(opcion_firma)
            if ! g merge --quiet --no-edit ${firmar:+"$firmar"} "$REMOTO/$rama"; then
                [[ -z $(g diff --name-only --diff-filter=U) && -n $firmar ]] &&
                    detener "No se pudo firmar la integración de $REMOTO/$rama: revisa tu clave; git merge --abort la deshace. No se publicó nada."
                detener "Conflictos al integrar $REMOTO/$rama: resuélvelos (git status), git add y repite."
            fi
        fi
    done
    conciliar_submodulos
}

comprobar() {
    local comando cabeza; local -a comandos=()
    mapfile -t comandos < <(g config --get-all tunning.test || true)
    if ((${#comandos[@]} == 0)) && [[ -f $REPO/scripts/verify.sh ]]; then comandos=('bash scripts/verify.sh'); fi
    limpio || detener 'Quedan cambios sin confirmar; no se publica.'
    cabeza=$(g rev-parse HEAD)
    for comando in "${comandos[@]}"; do
        avisar "Comprobando: $comando"
        (cd -- "$REPO" && bash -c "$comando" </dev/null) || detener "Falló «$comando»; no se publica."
    done
    [[ $(g rev-parse HEAD) == "$cabeza" ]] && limpio || detener 'Las comprobaciones cambiaron el árbol; no se publica.'
}

publicar() {
    local -a upstream=()
    g rev-parse --verify --quiet "$RAMA@{upstream}" >/dev/null || upstream=(--set-upstream)
    g push --quiet --recurse-submodules=check "${upstream[@]}" "$PUBLICAR_EN" "HEAD:refs/heads/$RAMA"
    avisar "Publicado $PUBLICAR_EN/$RAMA ($(g rev-parse --short HEAD))."
}

identidad() {
    local clave valor
    for clave in user.name user.email; do
        git -C "$RAIZ" config --get "$clave" >/dev/null && continue
        preguntar "Falta $clave de Git (se guarda en ~/.gitconfig):" valor || fallar "Falta $clave: git config --global $clave …"
        git config --global "$clave" "$valor"
    done
}

autenticar_gh() {
    command -v gh >/dev/null || fallar 'Los modos PR necesitan GitHub CLI: sudo apt install gh.'
    if ! gh_ auth status --hostname github.com >/dev/null 2>&1; then
        [[ $INTERACTIVO == true ]] || fallar 'gh no está autenticado en github.com (gh auth login).'
        printf 'git %s: gh no está autenticado; iniciando gh auth login.\n' "$MODO" >&2
        gh auth login --hostname github.com && gh_ auth status --hostname github.com >/dev/null 2>&1 ||
            fallar 'gh no está autenticado en github.com (gh auth login).'
    fi
    YO=$(gh_ api user -q .login) || fallar 'gh no pudo leer tu usuario de GitHub.'
    # syncPR con tunning.prApp: la App crea issue y PR, y el responsable los revisa.
    [[ $MODO == syncPR ]] && APP_PR=$(git -C "$RAIZ" config --get tunning.prApp) || return 0
    [[ -r $CLAVE_APP ]] || fallar "Falta la clave de la App de los PR ($CLAVE_APP): docs/GIT-PR.md#app-de-los-pr."
    command -v openssl >/dev/null && command -v curl >/dev/null || fallar 'La App de los PR necesita openssl y curl.'
}

# La App firma un JWT con su clave (openssl) y lo cambia por un token de instalación de una hora.
# El JWT va a curl por la entrada estándar, no en la línea de comandos.
CLAVE_APP=${XDG_CONFIG_HOME:-$HOME/.config}/tunning/app-pr.pem
base64url() { openssl base64 -A | tr '+/' '-_' | tr -d '='; }
api_app() { printf 'Authorization: Bearer %s\n' "$3" | curl -fsS -X "$1" -H @- -H 'Accept: application/vnd.github+json' "https://api.github.com/$2"; }
token_app() {
    local ahora cabecera carga jwt respuesta instalacion re_id='"id": *([0-9]+)' re_slug='"app_slug": *"([^"]+)"' re_token='"token": *"([^"]+)"'
    ahora=$(date +%s)
    cabecera=$(printf '{"alg":"RS256","typ":"JWT"}' | base64url)
    carga=$(printf '{"iat":%s,"exp":%s,"iss":"%s"}' "$((ahora - 60))" "$((ahora + 540))" "$APP_PR" | base64url)
    jwt="$cabecera.$carga.$(printf '%s.%s' "$cabecera" "$carga" | openssl dgst -sha256 -sign "$CLAVE_APP" -binary | base64url)" ||
        detener "No pude firmar con la clave de la App de los PR ($CLAVE_APP)."
    respuesta=$(api_app GET "repos/$1/installation" "$jwt") && [[ $respuesta =~ $re_id ]] ||
        detener "La App de los PR no está instalada en $1: instálala desde su página en GitHub (docs/GIT-PR.md#app-de-los-pr)."
    instalacion=${BASH_REMATCH[1]}
    [[ $respuesta =~ $re_slug ]] && AUTOR_APP="${BASH_REMATCH[1]}[bot]"
    respuesta=$(api_app POST "app/installations/$instalacion/access_tokens" "$jwt") && [[ $respuesta =~ $re_token ]] ||
        detener "La App de los PR no pudo obtener su token para $1."
    TOKEN_APP[$REPO]=${BASH_REMATCH[1]}
}

# Antes de confirmar nada: conflictos, rama de cada repo y, en modos PR, su base y repositorio de GitHub.
preparar() {
    for REPO in "${ORDEN[@]}"; do
        [[ -z $(g ls-files --unmerged) ]] || detener 'Hay conflictos sin resolver: resuélvelos (git status), git add y repite.'
        leer_rama
        if [[ -z $RAMA ]] && ! sin_cambios; then
            nueva_rama 'HEAD separado con cambios.' || detener 'HEAD separado con cambios: elige una rama (git switch <rama>) y repite.'
        fi
        [[ -n $RAMA && $MODO != sync ]] || continue
        SLUG[$REPO]=$(repositorio_github); [[ -n ${SLUG[$REPO]} ]] || continue
        BASE[$REPO]=$(g config --get tunning.prBase) || BASE[$REPO]=$(gh_ repo view "${SLUG[$REPO]}" --json defaultBranchRef -q .defaultBranchRef.name)
        if [[ -n $APP_PR ]]; then token_app "${SLUG[$REPO]}"; fi
        if [[ $RAMA == "${BASE[$REPO]}" ]]; then
            nueva_rama "Estás en la base ${BASE[$REPO]}." || detener "Estás en la base ${BASE[$REPO]}: crea una rama (git switch -c 123-cambio) y repite."
        fi
    done
}

cierres_pr() {
    gh_ api graphql -f o="${1%%/*}" -f r="${1#*/}" -F n="$2" -q '.data.repository.pullRequest.closingIssuesReferences.nodes[].number' \
        -f query='query($o:String!,$r:String!,$n:Int!){repository(owner:$o,name:$r){pullRequest(number:$n){closingIssuesReferences(first:20){nodes{number}}}}}'
}

# Ediciones por REST (gh api): funcionan igual en cualquier versión de gh.
asignar() { gh_ api -X POST "repos/$1/issues/$2/assignees" -f "assignees[]=$3" >/dev/null || avisar "No pude asignar #$2 a $3."; }

# En syncPR el responsable solo revisa el PR (aprobar, rechazar o pedir cambios): nunca se le
# asigna. GitHub no deja pedírselo al autor del PR ($4, quien lo creó). syncPRmerge asigna.
encargar() {
    if [[ $MODO != syncPR ]]; then
        asignar "$@"
    elif [[ ${3,,} == "${4,,}" ]]; then
        avisar "GitHub no deja pedir la revisión del PR #$2 a su autor ($3): configura una App de los PR (docs/GIT-PR.md#app-de-los-pr)."
    elif gh_ api -X POST "repos/$1/pulls/$2/requested_reviewers" -f "reviewers[]=$3" >/dev/null; then
        avisar "Revisión del PR #$2 pedida a $3."
    else
        avisar "No pude pedir la revisión del PR #$2 a $3."
    fi
}

color_etiqueta() { case $1 in proveedor:*) printf FF8A1F ;; celda:*) printf 1F6FEB ;; modelo:*) printf 8957E5 ;; esfuerzo:*) printf 2DA44E ;; *) printf EDEDED ;; esac; }

# El PR hereda del issue etiquetas, hito y Projects (con sus campos de selección e iteración). Nunca detiene.
heredar_metadatos() {
    local slug=$1 pr=$2 issue=$3 datos tipo a b c d pr_id='' hito='' etiqueta proyecto item campo clase valor
    local -a argumentos=() proyectos=() campos=() fallos=()
    datos=$(gh_ api graphql -f o="${slug%%/*}" -f r="${slug#*/}" -F i="$issue" -F p="$pr" -f query='query($o:String!,$r:String!,$i:Int!,$p:Int!){repository(owner:$o,name:$r){
        issue(number:$i){labels(first:100){nodes{name}} milestone{number}
          projectItems(first:20){nodes{project{id closed} fieldValues(first:50){nodes{
            ... on ProjectV2ItemFieldSingleSelectValue{optionId field{... on ProjectV2FieldCommon{id}}}
            ... on ProjectV2ItemFieldIterationValue{iterationId field{... on ProjectV2FieldCommon{id}}}}}}}}
        pullRequest(number:$p){id milestone{number}}}}' -q '.data.repository as $r
        | ("PR\t" + $r.pullRequest.id),
          ($r.issue.labels.nodes[] | "ETIQUETA\t" + .name),
          (if $r.issue.milestone and ($r.pullRequest.milestone | not) then "HITO\t" + ($r.issue.milestone.number | tostring) else empty end),
          ($r.issue.projectItems.nodes[] | select(.project.closed | not) | .project.id as $p | ("PROYECTO\t" + $p),
            (.fieldValues.nodes[] | select(.field.id) | "CAMPO\t" + $p + "\t" + .field.id + "\t"
              + (if .optionId then "singleSelectOptionId\t" + .optionId else "iterationId\t" + .iterationId end)))') ||
        { avisar "No pude leer los metadatos del issue #$issue (gh auth status)."; return 0; }
    while IFS=$'\t' read -r tipo a b c d; do
        case $tipo in
            PR) pr_id=$a ;; ETIQUETA) argumentos+=(-f "labels[]=$a") ;; HITO) hito=$a ;;
            PROYECTO) proyectos+=("$a") ;; CAMPO) campos+=("$a"$'\t'"$b"$'\t'"$c"$'\t'"$d") ;;
        esac
    done <<< "$datos"
    while IFS= read -r etiqueta; do
        [[ -n $etiqueta ]] || continue
        gh_ label create "$etiqueta" -R "$slug" --color "$(color_etiqueta "$etiqueta")" >/dev/null 2>&1 || :
        argumentos+=(-f "labels[]=$etiqueta")
    done < <(g config --get-all tunning.prLabels || true)
    if ((${#argumentos[@]})); then gh_ api -X POST "repos/$slug/issues/$pr/labels" "${argumentos[@]}" >/dev/null || fallos+=(etiquetas); fi
    if [[ -n $hito ]]; then gh_ api -X PATCH "repos/$slug/issues/$pr" -F "milestone=$hito" >/dev/null || fallos+=(hito); fi
    for proyecto in "${proyectos[@]}"; do
        item=$(gh_ api graphql -f p="$proyecto" -f c="$pr_id" -q .data.addProjectV2ItemById.item.id \
            -f query='mutation($p:ID!,$c:ID!){addProjectV2ItemById(input:{projectId:$p,contentId:$c}){item{id}}}') || { fallos+=(Project); continue; }
        for campo in "${campos[@]}"; do
            IFS=$'\t' read -r a b clase valor <<< "$campo"
            [[ $a == "$proyecto" && $clase =~ ^(singleSelectOptionId|iterationId)$ ]] || continue
            gh_ api graphql -f p="$proyecto" -f i="$item" -f f="$b" -f v="$valor" >/dev/null \
                -f query="mutation(\$p:ID!,\$i:ID!,\$f:ID!,\$v:String!){updateProjectV2ItemFieldValue(input:{projectId:\$p,itemId:\$i,fieldId:\$f,value:{$clase:\$v}}){clientMutationId}}" ||
                fallos+=('campo de Project')
        done
    done
    if ((${#fallos[@]})); then avisar "PR #$pr sin ${fallos[*]} del issue #$issue (el Project pide el permiso project)."; fi
    return 0
}

publicar_pr() {
    local slug=${SLUG[$REPO]-} base=${BASE[$REPO]-} abierto pr='' autor='' borrador='' cierres='' issue responsable titulo cuerpo adicion='' url ref
    TOKEN_PR=${TOKEN_APP[$REPO]-}
    [[ -n $slug ]] || { avisar 'Remoto fuera de github.com: sin PR.'; return 0; }
    if [[ $(g rev-list --count "$REMOTO/$base..HEAD") == 0 ]]; then avisar "Sin commits frente a $base: sin PR."; return 0; fi
    responsable=$(g config --get tunning.responsible) || responsable=${slug%%/*}
    abierto=$(gh_ pr list -R "$slug" --head "$RAMA" --base "$base" --state open --json number,author,isDraft -q '.[] | "\(.number) \(.author.login) \(.isDraft)"')
    read -r pr autor borrador <<< "$abierto" || :
    if [[ -n $pr ]]; then cierres=$(cierres_pr "$slug" "$pr") || detener "No pude leer los issues que cierra el PR #$pr."; fi
    issue=$(g config --get tunning.issue) || issue=
    if [[ $REPO == "$RAIZ" && -n $ISSUE ]]; then issue=$ISSUE; fi
    if [[ -z $issue ]]; then issue=${cierres%%$'\n'*}; fi
    if [[ -z $issue ]]; then
        titulo=$MENSAJE; [[ $titulo != 'Cambios en la matrix' ]] || titulo="Sincronizar $RAMA hacia $base"
        url=$(gh_ issue create -R "$slug" --title "$titulo" --assignee "$responsable" \
            --body "Cambios de \`$RAMA\` hacia \`$base\`. Sin casillas: la fusión del PR es la aceptación.")
        issue=${url##*/}; avisar "Issue #$issue creado: $url"
    else
        asignar "$slug" "$issue" "$responsable"
    fi
    if [[ -z $pr ]]; then
        titulo=${ASUNTO[$REPO]-}
        if [[ -z $titulo ]]; then
            titulo=$MENSAJE; [[ $titulo != 'Cambios en la matrix' ]] || titulo=$(gh_ issue view "$issue" -R "$slug" --json title -q .title)
            titulo="$(firma) - $titulo"
        fi
        cuerpo="Closes #$issue"; [[ -z $DESCRIPCION ]] || cuerpo+=$'\n\n### '"$titulo"$'\n\n'"$DESCRIPCION"
        # syncPR va directo a revisión; syncPRmerge deja el PR nuevo en borrador hasta que lo marquen listo.
        if [[ $MODO == syncPR ]]; then borrador=false; else borrador=true; fi
        url=$(gh_ pr create -R "$slug" --draft="$borrador" --base "$base" --head "$RAMA" --title "$titulo" --body "$cuerpo")
        pr=${url##*/}; avisar "PR #$pr creado: $url"; encargar "$slug" "$pr" "$responsable" "${AUTOR_APP:-$YO}"
    else
        grep -qx -- "$issue" <<< "$cierres" || adicion+=$'\n\nCloses #'"$issue"
        # La descripción solo acompaña cambios confirmados en esta ejecución: repetirla no la duplica.
        if [[ -n $DESCRIPCION && -n ${ASUNTO[$REPO]-} ]]; then adicion+=$'\n\n### '"${ASUNTO[$REPO]}"$'\n\n'"$DESCRIPCION"; fi
        if [[ -n $adicion ]]; then
            gh_ api -X PATCH "repos/$slug/pulls/$pr" -f body="$(gh_ pr view "$pr" -R "$slug" --json body -q .body)$adicion" >/dev/null
        fi
        if [[ $MODO == syncPR && $borrador == true ]]; then gh_ pr ready "$pr" -R "$slug" >/dev/null || avisar "No pude marcar listo el PR #$pr."; fi
        avisar "PR #$pr actualizado (issue #$issue)."
        encargar "$slug" "$pr" "$responsable" "$autor"
    fi
    heredar_metadatos "$slug" "$pr" "$issue"
    ref=$(g config --get tunning.ref) || ref=
    if [[ ${ref,,} == "${slug,,}#"* && ${ref##*#} =~ ^[1-9][0-9]*$ && ${ref##*#} != "$issue" ]]; then heredar_metadatos "$slug" "$pr" "${ref##*#}"; fi
    PR[$REPO]=$pr INCIDENCIA[$REPO]=$issue
}

fusionar_pr() {
    local slug=${SLUG[$REPO]-} pr=${PR[$REPO]-} cabeza estado cierres cuerpo pendientes issue respuesta; local -a issues=()
    [[ -n $pr ]] || return 0
    cabeza=$(g rev-parse HEAD)
    estado=$(gh_ pr view "$pr" -R "$slug" --json isDraft,headRefOid -q '"\(.isDraft) \(.headRefOid)"')
    [[ ${estado#* } == "$cabeza" ]] || detener "El PR #$pr no apunta a ${cabeza:0:12}."
    # Los issues abiertos que cierra el PR deben tener sus casillas marcadas.
    cierres=$(cierres_pr "$slug" "$pr") || detener "No pude leer los issues que cierra el PR #$pr."
    mapfile -t issues < <(printf '%s\n' "${INCIDENCIA[$REPO]}" "$cierres" | sort -un)
    for issue in "${issues[@]}"; do
        [[ -n $issue ]] || continue
        cuerpo=$(gh_ issue view "$issue" -R "$slug" --json state,body -q 'select(.state == "OPEN") | .body')
        pendientes=$(grep -E '^[[:space:]]*[-*+] \[ \]' <<< "$cuerpo") || continue
        detener "El issue #$issue tiene casillas pendientes:"$'\n'"$pendientes"
    done
    if [[ ${estado% *} != false ]]; then
        preguntar "El PR #$pr es borrador. ¿Marcarlo listo y fusionarlo? [s/N]" respuesta && [[ ${respuesta,,} == s* ]] &&
            gh_ pr ready "$pr" -R "$slug" >/dev/null ||
            detener "El PR #$pr es borrador: márcalo listo con «gh pr ready $pr -R $slug» y repite."
    fi
    if [[ -n $(opcion_firma) ]]; then fusionar_pr_firmado "$slug" "$pr" "$cabeza" "${issues[@]}"; return; fi
    gh_ pr merge "$pr" -R "$slug" --merge --match-head-commit "$cabeza" || detener "GitHub no fusionó el PR #$pr; los padres se detienen."
    avisar "PR #$pr fusionado."
}

# Con clave, el merge del PR lo crea y firma el usuario: GitHub lo firmaría con su propia clave.
# Se construye sin tocar el checkout (merge-tree + commit-tree), con el mensaje de GitHub, y se
# envía a la base; GitHub marca el PR como fusionado al encontrar su cabeza allí. No hay respaldo
# con gh pr merge: conflictos, una firma fallida o una base que exige fusionar por PR detienen.
fusionar_pr_firmado() {
    local slug=$1 pr=$2 cabeza=$3 base titulo punta arbol merge intento estado issue; shift 3
    base=$(gh_ pr view "$pr" -R "$slug" --json baseRefName -q .baseRefName) && [[ -n $base ]] || detener "No pude leer la base del PR #$pr."
    titulo=$(gh_ pr view "$pr" -R "$slug" --json title -q .title) || titulo=''
    g fetch --quiet --no-recurse-submodules "$REMOTO" "+refs/heads/$base:refs/remotes/$REMOTO/$base" || detener "No pude traer $REMOTO/$base."
    punta=$(g rev-parse "refs/remotes/$REMOTO/$base")
    arbol=$(g merge-tree --write-tree "$punta" "$cabeza" | head -n 1) && [[ -n $arbol ]] ||
        detener "El PR #$pr tiene conflictos con $base: integra $REMOTO/$base y repite."
    merge=$(g commit-tree $(opcion_firma) -p "$punta" -p "$cabeza" -m "Merge pull request #$pr from ${slug%%/*}/$RAMA" ${titulo:+-m "$titulo"} "$arbol") ||
        detener "No se pudo firmar el merge del PR #$pr: revisa tu clave. No se publicó nada."
    g push --quiet "$REMOTO" "$merge:refs/heads/$base" ||
        detener "$REMOTO rechazó el merge firmado en $base (¿cambió la base o exige fusionar por PR?). No se fusionó el PR #$pr."
    avisar "PR #$pr fusionado con tu firma ($(g rev-parse --short "$merge"))."
    for intento in 1 2 3 4 5 6 7 8 9 10; do
        estado=$(gh_ pr view "$pr" -R "$slug" --json state -q .state) || estado=''
        [[ $estado != MERGED ]] || break
        sleep "${TUNNING_ESPERA_GITHUB:-2}"
    done
    [[ $estado == MERGED ]] || avisar "GitHub aún no marca fusionado el PR #$pr; su merge ya está en $base."
    for issue; do
        [[ -n $issue ]] || continue
        estado=$(gh_ issue view "$issue" -R "$slug" --json state -q .state) || continue
        [[ $estado != OPEN ]] || gh_ issue close "$issue" -R "$slug" --reason completed >/dev/null || avisar "No pude cerrar el issue #$issue."
    done
}

sincronizar() {
    leer_rama
    if [[ -z $RAMA ]]; then avisar 'HEAD separado sin cambios: no se publica.'; return 0; fi
    confirmar "$MENSAJE"
    integrar
    comprobar
    publicar
    [[ $MODO == sync ]] || publicar_pr
    [[ $MODO != syncPRmerge ]] || fusionar_pr
}

if es_solo_lectura "$RAIZ" && es_dependencia; then
    fallar 'Repositorio de solo lectura (.brand o __X como dependencia): no se sincroniza. Un __X se publica desde la raíz de su propio clon.'
fi
recorrer "$RAIZ"
identidad
[[ $MODO == sync ]] || autenticar_gh
preparar
for REPO in "${ORDEN[@]}"; do sincronizar; done
REPO=$RAIZ; avisar "Listo: ${#ORDEN[@]} repositorios en ${SECONDS}s."
