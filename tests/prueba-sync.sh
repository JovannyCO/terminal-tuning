#!/usr/bin/env bash
# shellcheck disable=SC2034  # Las aserciones usan sus variables dentro de eval.
# git sync con remotos locales temporales, sin red. Lo ejecuta: bash scripts/verify.sh --completo
set -uo pipefail
SYNC=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)/scripts/git-sync.sh
E=$(mktemp -d /tmp/tunning-prueba-sync.XXXXXX)
export GIT_CONFIG_COUNT=2 GIT_CONFIG_KEY_0=protocol.file.allow GIT_CONFIG_VALUE_0=always GIT_CONFIG_KEY_1=commit.gpgsign GIT_CONFIG_VALUE_1=false
# Configuración global aislada: tu ~/.gitconfig no entra en la prueba.
export GIT_CONFIG_GLOBAL=$E/gitconfig GIT_CONFIG_NOSYSTEM=1
# Un alias ejecutado desde una subcarpeta exporta GIT_PREFIX: no debe alcanzar a los sync de la prueba.
unset GIT_PREFIX
printf '[user]\n\tname = Persona Prueba\n\temail = prueba@example.invalid\n' > "$GIT_CONFIG_GLOBAL"
ok=0 mal=0
SECCION=''
seccion() { SECCION=$1; }
afirmar() { if eval "$2"; then ok=$((ok+1)); else printf '  FALLA [%s] %s\n' "$SECCION" "$1"; mal=$((mal+1)); fi; }
sync() { (cd "$1" && shift && bash "$SYNC" "$@" </dev/null) >"$E/salida.log" 2>&1; }
punta() { git -C "$E/$1.git" rev-parse "${2:-main}"; }
# Con pty: las respuestas llegan por la terminal, como si el usuario las escribiera.
sync_tty() { local dir=$1 respuestas=$2; shift 2; (cd "$dir" && printf '%b' "$respuestas" | script -qec "$(printf '%q ' bash "$SYNC" "$@")" /dev/null) >"$E/salida.log" 2>&1; }

cd "$E" || exit
for r in padre hijo ___kit __Marca brand; do
    git init -q --bare -b main "$r.git"; git clone -q "$r.git" "tmp-$r" 2>/dev/null
    echo "$r" > "tmp-$r/$r.txt"; git -C "tmp-$r" add -A; git -C "tmp-$r" commit -qm inicial; git -C "tmp-$r" push -q origin HEAD:main
done
git clone -q padre.git padre 2>/dev/null; cd padre || exit
git submodule add -q "$E/hijo.git" hijo; git submodule add -q "$E/___kit.git" ___kit
git submodule add -q "$E/__Marca.git" __Marca; git submodule add -q "$E/brand.git" .brand
git commit -qm submodulos; git push -q origin HEAD:main; git switch -qc trabajo
for s in hijo ___kit; do git -C "$s" switch -qc trabajo; done
marca0=$(punta __Marca); brand0=$(punta brand)

seccion '1. Publica hijos y padre; solo lectura intactos'
echo cambio >> hijo/hijo.txt; echo cambio >> ___kit/___kit.txt; echo cambio >> padre.txt
echo sucio >> __Marca/__Marca.txt; echo sucio >> .brand/brand.txt
sync "$E/padre" --tunning-mode=sync "primera"; estado=$?
afirmar 'termina bien' '[[ $estado == 0 ]]'
afirmar 'hijo publicado en trabajo' '[[ $(punta hijo trabajo) == $(git -C hijo rev-parse HEAD) ]]'
afirmar '___kit publicado' '[[ $(punta ___kit trabajo) == $(git -C ___kit rev-parse HEAD) ]]'
afirmar 'padre registra el SHA publicado del hijo' '[[ $(git -C "$E/padre.git" rev-parse trabajo:hijo) == $(punta hijo trabajo) ]]'
afirmar '__Marca y .brand sin commits ni push' '[[ $(punta __Marca) == "$marca0" && $(punta brand) == "$brand0" ]]'
afirmar '__Marca y .brand siguen sucios' '[[ -n $(git -C __Marca status --porcelain) && -n $(git -C .brand status --porcelain) ]]'
afirmar 'formato del commit' 'git -C hijo log -1 --format=%s | grep -Eq "^[^@ ]+@[^ ]+ [0-9]{1,2}[a-z]+[0-9]{2}:[0-9]{2} - primera$"'

seccion '2. Repetir sin cambios es idempotente'
antes=$(punta padre trabajo); sync "$E/padre" --tunning-mode=sync; estado=$?
afirmar 'sin commits nuevos' '[[ $estado == 0 && $(punta padre trabajo) == "$antes" ]]'

seccion '3. Una comprobación fallida detiene al hijo y a sus padres'
git -C hijo config tunning.test false; echo otro >> hijo/hijo.txt; echo otro >> padre.txt
h=$(punta hijo trabajo); p=$(punta padre trabajo); sync "$E/padre" --tunning-mode=sync "falla"; estado=$?
afirmar 'termina con error' '[[ $estado != 0 ]]'
afirmar 'ni hijo ni padre publicados' '[[ $(punta hijo trabajo) == "$h" && $(punta padre trabajo) == "$p" ]]'
afirmar 'mensaje explica la comprobación' 'grep -q "Falló «false»" "$E/salida.log"'

seccion '4. Una comprobación que modifica el árbol detiene el push'
git -C hijo config tunning.test 'touch generado.txt'
sync "$E/padre" --tunning-mode=sync "modifica"; estado=$?
afirmar 'termina con error y no publica' '[[ $estado != 0 && $(punta hijo trabajo) == "$h" ]]'
rm -f hijo/generado.txt

seccion '5. Las comprobaciones no leen stdin: todas se ejecutan'
git -C hijo config --unset-all tunning.test
git -C hijo config --add tunning.test 'read -r linea || true; echo "leyó:${linea:-nada}"'
git -C hijo config --add tunning.test 'echo SEGUNDA'
sync "$E/padre" --tunning-mode=sync "stdin"; estado=$?
afirmar 'publica' '[[ $estado == 0 && $(punta hijo trabajo) == $(git -C hijo rev-parse HEAD) ]]'
afirmar 'primera no recibe nada y la segunda corre' 'grep -q "leyó:nada" "$E/salida.log" && grep -q SEGUNDA "$E/salida.log"'

seccion '6. --staged confirma solo lo preparado'
echo preparado >> padre.txt; git add padre.txt; echo sin-preparar >> padre.txt; echo nuevo > suelto.txt
sync "$E/padre" --tunning-mode=sync --staged "solo preparado"; estado=$?
afirmar 'termina bien' '[[ $estado == 0 ]]'
afirmar 'commit sin lo no preparado' '[[ $(git show trabajo:padre.txt | tail -1) == preparado ]] && ! git cat-file -e trabajo:suelto.txt 2>/dev/null'
afirmar 'lo no preparado sigue en el árbol' 'git status --porcelain | grep -q "^ M padre.txt" && git status --porcelain | grep -q "^?? suelto.txt"'
git checkout -q -- padre.txt; rm -f suelto.txt

seccion '7. Integra el remoto y concilia el submódulo que avanzó'
git clone -q --recurse-submodules -b trabajo "$E/padre.git" "$E/otro" 2>/dev/null
git -C "$E/otro/hijo" switch -q trabajo; echo remoto >> "$E/otro/hijo/remoto.txt"
git -C "$E/otro/hijo" add -A; git -C "$E/otro/hijo" commit -qm remoto; git -C "$E/otro/hijo" push -q origin trabajo
git -C "$E/otro" add hijo; git -C "$E/otro" commit -qm "sube hijo"; git -C "$E/otro" push -q origin trabajo
echo local >> hijo/hijo.txt
sync "$E/padre" --tunning-mode=sync "integra"; estado=$?
afirmar 'termina bien' '[[ $estado == 0 ]]'
afirmar 'hijo contiene el commit remoto' 'git -C hijo merge-base --is-ancestor $(git -C "$E/otro/hijo" rev-parse HEAD) HEAD'
afirmar 'padre registra el hijo local publicado' '[[ $(git -C "$E/padre.git" rev-parse trabajo:hijo) == $(git -C hijo rev-parse HEAD) && $(punta hijo trabajo) == $(git -C hijo rev-parse HEAD) ]]'
afirmar 'árbol limpio' '[[ -z $(git status --porcelain --ignore-submodules=dirty) ]]'

seccion '8. HEAD separado: sin cambios se omite; con cambios se detiene'
git -C ___kit switch -q --detach
sync "$E/padre" --tunning-mode=sync; estado=$?
afirmar 'sin cambios: se omite' '[[ $estado == 0 ]] && grep -q "HEAD separado sin cambios" "$E/salida.log"'
echo cambio >> ___kit/___kit.txt
sync "$E/padre" --tunning-mode=sync; estado=$?
afirmar 'con cambios: se detiene' '[[ $estado != 0 ]] && grep -q "HEAD separado con cambios" "$E/salida.log"'
git -C ___kit checkout -q -- . ; git -C ___kit switch -q trabajo

seccion '9. Dentro de una dependencia de solo lectura se niega'
sync "$E/padre/__Marca" --tunning-mode=sync; estado=$?
afirmar 'se niega' '[[ $estado != 0 ]] && grep -q "solo lectura" "$E/salida.log"'

seccion '10. Modo PR en la rama base se detiene antes de confirmar (sin red: remoto local)'
sync "$E/padre" --tunning-mode=syncPR --issue x; estado=$?
afirmar '--issue inválido se rechaza' '[[ $estado != 0 ]] && grep -q -- "--issue necesita" "$E/salida.log"'

seccion '11. Un refspec configurado de una rama borrada no rompe la integración'
git config --add remote.origin.fetch '+refs/heads/rama-borrada:refs/remotes/origin/rama-borrada'
echo refspec >> padre.txt
sync "$E/padre" --tunning-mode=sync "refspec"; estado=$?
afirmar 'publica pese al refspec' '[[ $estado == 0 && $(punta padre trabajo) == $(git rev-parse HEAD) ]]'

seccion '12. Sin terminal, un remoto ausente detiene sin confirmar'
git init -q -b main "$E/solo"; echo a > "$E/solo/a.txt"
sync "$E/solo" --tunning-mode=sync "sin remoto"; estado=$?
afirmar 'se detiene sin commits' '[[ $estado != 0 ]] && ! git -C "$E/solo" rev-parse -q --verify HEAD >/dev/null && grep -q "no tiene remoto (origin)" "$E/salida.log"'

seccion '13. Con terminal pide la URL del remoto y publica'
git init -q --bare -b main "$E/solo.git"
sync_tty "$E/solo" "$E/solo.git\n" --tunning-mode=sync "con remoto"; estado=$?
afirmar 'pide la URL' 'grep -q "Falta el remoto origin" "$E/salida.log"'
afirmar 'publica main' '[[ $estado == 0 && $(punta solo main) == $(git -C "$E/solo" rev-parse HEAD) ]]'

seccion '14. Con terminal, HEAD separado con cambios pide una rama'
git -C ___kit switch -q --detach; echo tty >> ___kit/___kit.txt
sync_tty "$E/padre" "77-desde-separado\n" --tunning-mode=sync "separado"; estado=$?
afirmar 'crea la rama y la publica' '[[ $estado == 0 && $(git -C ___kit branch --show-current) == 77-desde-separado && $(punta ___kit 77-desde-separado) == $(git -C ___kit rev-parse HEAD) ]]'

seccion '15. Conflictos sin resolver detienen antes de confirmar'
git -C "$E/solo" switch -qc otra; echo x > "$E/solo/a.txt"; git -C "$E/solo" commit -qam x
git -C "$E/solo" switch -q main; echo y > "$E/solo/a.txt"; git -C "$E/solo" commit -qam y
git -C "$E/solo" merge -q otra >/dev/null 2>&1; antes=$(git -C "$E/solo" rev-parse HEAD)
sync "$E/solo" --tunning-mode=sync; estado=$?
afirmar 'se detiene sin confirmar marcadores' '[[ $estado != 0 && $(git -C "$E/solo" rev-parse HEAD) == "$antes" && -n $(git -C "$E/solo" ls-files -u) ]] && grep -q "conflictos sin resolver" "$E/salida.log"'
git -C "$E/solo" merge --abort

seccion '16. Identidad: sin terminal se detiene; con terminal se pide y va a ~/.gitconfig'
casa=$E/casa; mkdir -p "$casa"
git init -q -b main "$E/nuevo"; git init -q --bare -b main "$E/nuevo.git"; git -C "$E/nuevo" remote add origin "$E/nuevo.git"; echo n > "$E/nuevo/n.txt"
HOME=$casa XDG_CONFIG_HOME=$casa/.config GIT_CONFIG_GLOBAL=$casa/.gitconfig sync "$E/nuevo" --tunning-mode=sync "identidad"; estado=$?
afirmar 'sin terminal se detiene' '[[ $estado != 0 ]] && grep -q "Falta user.name" "$E/salida.log"'
HOME=$casa XDG_CONFIG_HOME=$casa/.config GIT_CONFIG_GLOBAL=$casa/.gitconfig sync_tty "$E/nuevo" 'Persona Prueba\nprueba@example.invalid\n' --tunning-mode=sync "identidad"; estado=$?
afirmar 'con terminal la guarda y publica' '[[ $estado == 0 && $(git config -f "$casa/.gitconfig" user.email) == prueba@example.invalid && $(punta nuevo main) == $(git -C "$E/nuevo" rev-parse HEAD) ]]'

seccion '17. syncPR en la base: sin terminal se niega; con terminal pide una rama (gh simulado, sin red)'
mkdir -p "$E/bin"; printf '#!/bin/sh\ncase "$1 $2" in "auth status") exit 0 ;; "repo view") echo main ;; esac\n' > "$E/bin/gh"; chmod +x "$E/bin/gh"
git init -q -b main "$E/base"; echo b > "$E/base/b.txt"; git -C "$E/base" add -A; git -C "$E/base" commit -qm inicial
git -C "$E/base" remote add origin https://github.com/prueba/base.git; echo cambio >> "$E/base/b.txt"; antes=$(git -C "$E/base" rev-parse HEAD)
PATH=$E/bin:$PATH GIT_ALLOW_PROTOCOL=file sync "$E/base" --tunning-mode=syncPR "base"; estado=$?
afirmar 'sin terminal se niega antes de confirmar' '[[ $estado != 0 && $(git -C "$E/base" rev-parse HEAD) == "$antes" ]] && grep -q "Estás en la base main" "$E/salida.log"'
PATH=$E/bin:$PATH GIT_ALLOW_PROTOCOL=file sync_tty "$E/base" '88-desde-base\n' --tunning-mode=syncPR "base"
afirmar 'con terminal confirma en la rama nueva, no en main' '[[ $(git -C "$E/base" branch --show-current) == 88-desde-base && $(git -C "$E/base" rev-parse main) == "$antes" && $(git -C "$E/base" rev-parse HEAD) != "$antes" ]]'

seccion '18. Sin terminal git no pide credenciales'
afirmar 'GIT_TERMINAL_PROMPT=0 en modo no interactivo' 'grep -q "export GIT_TERMINAL_PROMPT=0" "$SYNC"'

seccion '19. Un __X se publica desde la raíz de su propio clon, nunca como dependencia'
git clone -q "$E/__Marca.git" "$E/propio/__Marca" 2>/dev/null; git -C "$E/propio/__Marca" switch -qc trabajo
mkdir -p "$E/consumidor"; ln -s ../propio/__Marca "$E/consumidor/.brand"
echo propio >> "$E/propio/__Marca/__Marca.txt"
sync "$E/consumidor/.brand" --tunning-mode=sync "por-brand"; estado=$?
afirmar 'por .brand se niega' '[[ $estado != 0 ]] && grep -q "solo lectura" "$E/salida.log"'
GIT_PREFIX=sub/ sync "$E/propio/__Marca" --tunning-mode=sync "subcarpeta"; estado=$?
afirmar 'desde una subcarpeta (GIT_PREFIX del alias) se niega' '[[ $estado != 0 ]] && grep -q "solo lectura" "$E/salida.log"'
sync "$E/propio/__Marca" --tunning-mode=sync "propio"; estado=$?
afirmar 'desde su raíz publica' '[[ $estado == 0 && $(punta __Marca trabajo) == $(git -C "$E/propio/__Marca" rev-parse HEAD) ]]'
echo pr >> "$E/propio/__Marca/__Marca.txt"
PATH=$E/bin:$PATH sync "$E/propio/__Marca" --tunning-mode=syncPR "propio-pr"; estado=$?
afirmar 'syncPR desde su raíz pasa la compuerta y publica' '[[ $estado == 0 && $(punta __Marca trabajo) == $(git -C "$E/propio/__Marca" rev-parse HEAD) ]] && ! grep -q "solo lectura" "$E/salida.log"'

seccion '20. Con clave configurada firma commits y merges aunque falte commit.gpgsign; si falla, no publica'
# Clave GPG temporal sin frase en un GNUPGHOME aislado; GIT_CONFIG_COUNT=1 quita el commit.gpgsign=false de la prueba.
export GNUPGHOME=$E/gnupg; mkdir -m 700 "$GNUPGHOME"
gpg --batch --quiet --passphrase '' --quick-gen-key 'Persona Prueba <prueba@example.invalid>' ed25519 sign never 2>/dev/null
firmado() { [[ $(git -C "$1" log -1 --format=%G? "${2:-HEAD}") == G ]]; }
git init -q --bare -b main "$E/firma.git"; git clone -q "$E/firma.git" "$E/firma" 2>/dev/null; git clone -q "$E/firma.git" "$E/firma-otro" 2>/dev/null
echo base > "$E/firma/a.txt"; git -C "$E/firma" add -A; git -C "$E/firma" commit -qm base; git -C "$E/firma" push -q origin HEAD:main
git -C "$E/firma" switch -qc trabajo
echo uno >> "$E/firma/a.txt"; GIT_CONFIG_COUNT=1 sync "$E/firma" --tunning-mode=sync "firmado"; estado=$?
afirmar 'sin commit.gpgsign: commit firmado con la clave GPG del correo' '[[ $estado == 0 ]] && firmado "$E/firma.git" trabajo'
git -C "$E/firma-otro" fetch -q origin; git -C "$E/firma-otro" switch -q trabajo; echo remoto > "$E/firma-otro/b.txt"
git -C "$E/firma-otro" add -A; git -C "$E/firma-otro" commit -qm remoto; git -C "$E/firma-otro" push -q origin trabajo
echo dos >> "$E/firma/a.txt"; GIT_CONFIG_COUNT=1 sync "$E/firma" --tunning-mode=sync "integra"; estado=$?
afirmar 'la integración del remoto también queda firmada' '[[ $estado == 0 && $(git -C "$E/firma" rev-list --count --merges -1 HEAD) == 1 ]] && firmado "$E/firma" HEAD && firmado "$E/firma" HEAD^1'
antes=$(punta firma trabajo); git -C "$E/firma" config user.signingkey 0000000000000000
echo tres >> "$E/firma/a.txt"; GIT_CONFIG_COUNT=1 sync "$E/firma" --tunning-mode=sync "falla firma"; estado=$?
afirmar 'si la firma falla se detiene sin commit ni push' '[[ $estado != 0 && $(punta firma trabajo) == "$antes" && $(git -C "$E/firma" rev-parse HEAD) == "$antes" ]] && grep -q "No se pudo crear el commit firmado" "$E/salida.log"'
git -C "$E/firma" config --unset user.signingkey; git -C "$E/firma" checkout -q -- a.txt
rm -rf "$GNUPGHOME"; mkdir -m 700 "$GNUPGHOME"
echo cuatro >> "$E/firma/a.txt"; GIT_CONFIG_COUNT=1 sync "$E/firma" --tunning-mode=sync "sin clave"; estado=$?
afirmar 'sin clave publica sin firma, como antes' '[[ $estado == 0 && $(git -C "$E/firma.git" log -1 --format=%G? trabajo) == N ]]'
unset GNUPGHOME

if ((mal)); then printf '%s: %s OK, %s fallos. Fixture: %s\n' "${0##*/}" "$ok" "$mal" "$E"; exit 1; fi
rm -rf -- "$E"; printf '%s: %s OK.\n' "${0##*/}" "$ok"
