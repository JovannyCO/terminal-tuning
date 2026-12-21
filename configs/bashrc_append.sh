# ── PATH ─────────────────────────────────────────────────────────────────
# Debe ir primero: starship/eza/fastfetch viven en ~/.local/bin, y los
# bloques de abajo (alias de eza, etc.) hacen `command -v` sobre ellos.
# Si esto se exporta después (como antes, junto a "Starship prompt"),
# `command -v eza` falla en una shell nueva y el alias cae al `ls` plano.
[[ $- == *i* ]] || return 0
DIRECTORIO_CONFIG_TUNNING="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
if [[ -f $DIRECTORIO_CONFIG_TUNNING/settings.sh ]]; then
    . "$DIRECTORIO_CONFIG_TUNNING/settings.sh"
fi
case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) export PATH="$HOME/.local/bin:$PATH" ;; esac

# ── Historia ────────────────────────────────────────────────────────────
HISTCONTROL=ignoreboth
HISTSIZE=10000
HISTFILESIZE=20000
HISTTIMEFORMAT="%F %T  "
shopt -s histappend
shopt -s checkwinsize
shopt -s globstar
shopt -s cdspell
bind '"\e[A": history-search-backward'
bind '"\e[B": history-search-forward'
bind 'TAB: menu-complete'
bind '"\e[Z": menu-complete-backward'

# ── Completado ──────────────────────────────────────────────────────────
[ -x /usr/bin/lesspipe ] && eval "$(SHELL=/bin/sh lesspipe)"

if ! shopt -oq posix; then
  if [ -f /usr/share/bash-completion/bash_completion ]; then
    . /usr/share/bash-completion/bash_completion
  elif [ -f /etc/bash_completion ]; then
    . /etc/bash_completion
  fi
fi

# ── Colores ─────────────────────────────────────────────────────────────
if [ -x /usr/bin/dircolors ]; then
    test -r ~/.dircolors && eval "$(dircolors -b ~/.dircolors)" || eval "$(dircolors -b)"
fi

export GREP_COLORS='ms=01;38;5;214:mc=01;38;5;214:sl=:cx=:fn=38;5;39:ln=38;5;82:bn=38;5;82:se=38;5;245'
alias grep='grep --color=auto'
alias fgrep='fgrep --color=auto'
alias egrep='egrep --color=auto'

# ── Paginador con colores ────────────────────────────────────────────────
export LESS='-R --use-color -Dd+r$Du+b'
export MANPAGER="less -R --use-color -Dd+r -Du+b"

# ── Aliases: navegación ──────────────────────────────────────────────────
alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'
alias ~='cd ~'
alias -- -='cd -'

# ── Aliases: listado de archivos (eza) ───────────────────────────────────
# Cloud Shell y la Terminal de ChromeOS (perfil debian) eligen la fuente de
# una lista propia, sin Nerd Font: con --icons=always todo se vería con
# rectángulos. Ahí, y con TUNNING_ICONOS=emoji, se desactivan los íconos.
if [[ ${TUNNING_ICONOS:-} == emoji || ${TUNNING_PROFILE:-} == @(cloudshell|debian) || -n ${CLOUD_SHELL:-} ]]; then
    ICONOS_EZA='never'
else
    ICONOS_EZA='always'
fi

# shellcheck disable=SC2139  # Los íconos se fijan al definir el alias: el perfil no cambia en la sesión.
if [[ ${TUNNING_EXTRAS:-false} == true ]] && command -v eza &>/dev/null; then
    alias ls="eza --icons=$ICONOS_EZA --group-directories-first --color=auto"
    alias ll="eza -la --icons=$ICONOS_EZA --group-directories-first --color=auto --git --header"
    alias la="eza -a --icons=$ICONOS_EZA --group-directories-first --color=auto"
    alias lt="eza -T --icons=$ICONOS_EZA --color=auto --level=3"
    alias l="eza -1 --icons=$ICONOS_EZA --color=auto"
    alias lg="eza -la --icons=$ICONOS_EZA --git --git-ignore --color=auto"
else
    alias ls='ls --color=auto'
    alias ll='ls -alF --color=auto'
    alias la='ls -A --color=auto'
    alias l='ls -CF --color=auto'
fi

# ── Aliases: git ─────────────────────────────────────────────────────────
alias g='git'
alias gs='git status -sb'
alias ga='git add'
alias gc='git commit -m'
alias gp='git push'
alias gl='git log --oneline --graph --decorate --color'
alias gd='git diff --color'
alias gco='git checkout'
alias gb='git branch -a'

# ── Aliases: utilidades ──────────────────────────────────────────────────
alias cls='clear'
alias h='history | grep'
alias ports='ss -tulnp'
alias myip='curl -s https://api.ipify.org && echo'
alias df='df -h'
alias du='du -h'
alias free='free -h'
alias top='htop 2>/dev/null || top'

# ── Aliases: editores ────────────────────────────────────────────────────
alias v='vim'
alias c='code .'

# ── Funciones útiles ─────────────────────────────────────────────────────
crear_y_entrar() { mkdir -p "$1" && cd "$1" || return; }
extraer() {
    case "$1" in
        *.tar.bz2) tar xjf "$1" ;;
        *.tar.gz)  tar xzf "$1" ;;
        *.tar.xz)  tar xJf "$1" ;;
        *.zip)     unzip "$1" ;;
        *.gz)      gunzip "$1" ;;
        *.7z)      7z x "$1" ;;
        *) echo "No sé cómo extraer '$1'" ;;
    esac
}

# ── Variables de entorno ─────────────────────────────────────────────────
export EDITOR='vim'
export VISUAL='vim'
export LANG='C.UTF-8'
export LC_ALL='C.UTF-8'
export COLORTERM=truecolor

# Nombre corto del equipo en el prompt. Cloud Shell usa CSE (sus nombres son
# IDs largos) y conserva la preferencia Colombia; los demás conservan su zona.
export TUNNING_EQUIPO=${HOSTNAME%%.*}
if [[ ${TUNNING_PROFILE:-} == cloudshell || -n ${CLOUD_SHELL:-} ]]; then
    TUNNING_EQUIPO=CSE
    export TZ="${TZ:-America/Bogota}"
fi

# ── NVM ──────────────────────────────────────────────────────────────────
export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
if ! declare -F nvm >/dev/null; then
    [ ! -s "$NVM_DIR/nvm.sh" ] || \. "$NVM_DIR/nvm.sh"
    [ ! -s "$NVM_DIR/bash_completion" ] || \. "$NVM_DIR/bash_completion"
fi

# Firma de commits desde terminales interactivas.
if [[ -t 0 ]]; then
    GPG_TTY=$(tty)
    export GPG_TTY
fi

# El fallo de una actualización no interrumpe la carga del prompt.
if [[ ${TUNNING_DEVUP_BOOT:-1} != 0 ]] && command -v devup &>/dev/null; then
    devup --boot || true
fi

# ── Bienvenida (fastfetch al abrir terminal) ─────────────────────────────
if [[ ${TUNNING_EXTRAS:-false} == true ]] && command -v fastfetch &>/dev/null && [[ -z ${FASTFETCH_MOSTRADO:-} ]]; then
    export FASTFETCH_MOSTRADO=1
    fastfetch
fi

# ── Indicador (Starship o Bash) ──────────────────────────────────────────
# Recargar .bashrc parte de los ganchos anteriores a Terminal Tuning: no duplica
# PS0 ni history -a, ni deja activo el indicador previo al cambiar de prompt.
if [[ -v __tunning_ganchos_originales ]]; then
    PROMPT_COMMAND=${__tunning_ganchos_originales[0]} PS0=${__tunning_ganchos_originales[1]} PS2=${__tunning_ganchos_originales[2]}
    unset STARSHIP_PROMPT_COMMAND
else
    __tunning_ganchos_originales=("${PROMPT_COMMAND-}" "${PS0-}" "${PS2-}")
fi
if [[ ${TUNNING_PROMPT:-bash} == starship ]] && command -v starship &>/dev/null; then
    eval "$(starship init bash)"
else
    . "$DIRECTORIO_CONFIG_TUNNING/prompt-bash.sh"
fi

# ── Historia compartida (estilo DOSKEY) ──────────────────────────────────
# Guarda cada comando al volver al prompt: ↑ lo encuentra también en las
# terminales que se abran después. Va detrás del indicador, que lee el código
# de salida del último comando.
[[ ${PROMPT_COMMAND:-} == *'history -a'* ]] || PROMPT_COMMAND="${PROMPT_COMMAND:+$PROMPT_COMMAND$'\n'}history -a"
