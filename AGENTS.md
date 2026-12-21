[![Reglas para cambiar la terminal: conserva identidad y preferencias y verifica en local](assets/brand/agentes-terminal-tuning-jovanny-co-header.png)](#antes-de-cambiar-una-terminal)

[Leer las reglas →](#antes-de-cambiar-una-terminal)

# Trabajar en Terminal Tuning

Terminal Tuning prepara una terminal nueva y muestra el trabajo de **Jovanny Medina
Cifuentes**, **Analista de Sistemas** y **Desarrollador de Software**. Conserva
ambos propósitos, la atribución MIT y los dos roles al modificar la portada.

Marca: **Jovanny.CO**. Para crear o actualizar imágenes de Markdown, aplica
`.brand/README.md` y `.brand/marcas/jovanny-co.md` leyendo las referencias ya
disponibles. `.brand` es un enlace simbólico relativo, guardado en el repo, al clon
de `JovannyCO/__Brands`, cuyo acceso administra el usuario: sin ese clon, el enlace
queda roto. La instalación y las comprobaciones normales del consumidor no
requieren esas referencias.
Limita la aplicación de la marca a las imágenes y documentos solicitados;
los Markdown existentes conservan su alcance. Excluye submódulos, dependencias
y archivos generados. Conserva intactos los originales de referencia de `.brand`
y guarda los nuevos resultados en `assets/brand/`.

`.brand` y los repositorios `__X` (como `__Brands`; no los kits `___X`) son
dependencias siempre de solo lectura. No los inicialices ni cambies su checkout, rama o
configuración; no ejecutes commit, merge, fetch, push ni PR en ellos.
`git sync`, `git syncPR` y `git syncPRmerge` procesan el padre conservando el
SHA ya seleccionado por el usuario, que puede registrarse como gitlink.
Si se invocan dentro de uno de ellos como dependencia (por `.brand`, desde una
subcarpeta o como submódulo), deben negarse; un `__X` se publica solo desde la
raíz de su propio clon.

## Antes de cambiar una terminal

- Lee [README.md](README.md), [docs/USO.md](docs/USO.md) y la
  [matriz de compatibilidad](docs/COMPATIBILIDAD.md). Comprueba el entorno real.
- La implementación del instalador está en `scripts/install.sh`; los wrappers
  llaman a esa implementación. Los cuatro alias son `scripts/git-sync.sh`, que
  delega en git y gh. Cambiar el checkout requiere reinstalar las copias.
- Conserva identidad, autenticación, firmas, preferencias, zona horaria y los
  bloques ajenos de Bash. Usa el instalador; no reemplaces
  archivos completos con ejemplos. No guardes secretos en este repositorio.
- `--profile` con otro entorno sirve únicamente para fixtures con
  `--target-dir` y `--no-packages`. No falsees la detección en una instalación real.
- En Cloud Shell conserva la inicialización de Google y las herramientas de
  usuario en HOME. Evita iconos Nerd Font, igual que en Debian (Linux de ChromeOS); ambos
  conservan solo las puntas powerline de las cápsulas, que dibujan sus terminales. El navegador y Cloud Shell Editor
  tienen ajustes propios; no prometas instalar extensiones ni fuentes propias
  allí. [promptTMP.md](promptTMP.md) guía la validación en una sesión real.

## Verificar los cambios

```bash
bash scripts/verify.sh --completo
revision_tunning=$(mktemp -d /tmp/tunning-revision.XXXXXX)
bash setup.sh --no-packages --target-dir "$revision_tunning" --dry-run
bash setup.sh --no-packages --target-dir "$revision_tunning"
```

Ejecuta y corrige las comprobaciones en local antes de publicar. El verificador
comprueba sintaxis Bash/JSON/TOML, enlaces locales, cabeceras y dimensiones PNG y,
si está instalado, `shellcheck`; `--completo` ejecuta las pruebas de `tests/`.
Si cambias el diseño del prompt a propósito, actualiza su huella en
`tests/prueba-prompt.sh`.
Terminal Tuning mantiene las comprobaciones en la terminal, sin configuración `.github`
ni publicación de estados de pruebas o
criterios en GitHub.

Usa destinos temporales únicos para pruebas; no ejecutes actualizadores o sync
en proyectos del usuario como fixtures. No desactives firmas para eludir
errores. Comprueba la reinstalación y la conservación de preferencias si
cambias el instalador. Para comprobar flujos de Git emplea remotos locales temporales.

La única firma es la del usuario: su `user.name` y `user.email` de `.gitconfig` y, si
la tiene, su clave. Las coautorías (`Co-Authored-By`) y las marcas de herramientas o
agentes en commits, issues, PR o archivos se consideran Token Waste: no las agregues.

Publica únicamente si forma parte de la petición del usuario. Conserva la rama
activa, comprueba el árbol y los remotos antes de `git sync`, y asocia los PR
a su issue cuando proceda. Crea los issues con su etiqueta (`bug`, `enhancement`,
`documentation`): el PR la hereda. `main` es la principal pública de Terminal Tuning; otros
proyectos pueden usar `production`. No impongas una rama a los submódulos ni
fusiones PR automáticamente.

Al publicar con `git syncPR` o `git syncPRmerge`, pasa `--descripcion` con un
resumen breve de lo que cambiaste y verificaste, como responderías en consola y
sin relleno: queda en el PR como memoria para la persona que lo revisa.

`git sync`, `git syncPR` y `git syncPRmerge` comprueban el resultado local
antes del push. Para otros proyectos configura sus comprobaciones mediante
`tunning.test`; no supongas que las comprobaciones de Terminal Tuning validan sus
submódulos. `git syncPRmerge` fusiona solo PR listos cuyo issue no tenga
casillas pendientes. Marca en el issue las casillas de los criterios que cumpliste
y verificaste; deja sin marcar las que dependen de una revisión que no hiciste
(como el equipo real). Consulta [docs/GIT-PR.md](docs/GIT-PR.md).

Comunica qué se verificó y qué queda pendiente. Una prueba local del perfil
Cloud Shell no certifica su navegador, sus fuentes ni la persistencia real.

[![Verifica antes de publicar cambios: pruebas locales y evidencia del resultado real](assets/brand/agentes-terminal-tuning-jovanny-co-footer.png)](#verificar-los-cambios)

[Revisar las comprobaciones →](#verificar-los-cambios)
