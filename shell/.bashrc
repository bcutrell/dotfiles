case $- in *i*) ;; *) return ;; esac

[ -f ~/.aliases ] && . ~/.aliases

export HISTFILE=~/.bash_history
export HISTSIZE=100000
export HISTFILESIZE=100000
export HISTCONTROL=ignoreboth:erasedups
shopt -s histappend checkwinsize
PROMPT_COMMAND="${PROMPT_COMMAND:+$PROMPT_COMMAND$'\n'}history -a"

# starship/fzf init is cached and regenerated only when the binary changes.
_bcache=$HOME/.cache/bash
[ -d "$_bcache" ] || mkdir -p "$_bcache"

if command -v starship >/dev/null 2>&1; then
    _sb=$(command -v starship)
    [ "$_bcache/starship.bash" -nt "$_sb" ] \
        || starship init bash --print-full-init > "$_bcache/starship.bash"
    . "$_bcache/starship.bash"
else
    __set_ps1() {
        local g=
        _git_head
        [ -n "$_git_branch" ] && g=" ($_git_branch)"
        case "$TERM" in
            xterm-color|*-256color|screen*|tmux*|alacritty|wezterm|xterm-ghostty)
                PS1='\[\033[36m\]\w\[\033[35m\]'$g'\[\033[0m\]\$ ' ;;
            *)  PS1='\w'$g'\$ ' ;;
        esac
    }
    PROMPT_COMMAND="${PROMPT_COMMAND:+$PROMPT_COMMAND$'\n'}__set_ps1"
fi

if command -v fzf >/dev/null 2>&1; then
    _fb=$(command -v fzf)
    [ "$_bcache/fzf.bash" -nt "$_fb" ] || fzf --bash > "$_bcache/fzf.bash" 2>/dev/null
    # apt's fzf predates --bash; fall back to the key bindings it ships.
    if [ -s "$_bcache/fzf.bash" ]; then . "$_bcache/fzf.bash"
    elif [ -f /usr/share/doc/fzf/examples/key-bindings.bash ]; then
        . /usr/share/doc/fzf/examples/key-bindings.bash
    fi
    # h: pick a history entry; it is pushed onto history, press Up to recall.
    h() {
        local cmd
        cmd=$(__fzf_history__) || return
        [ -n "$cmd" ] || return
        history -s "$cmd"
        printf '%s\n' "$cmd"
    }
fi
unset _bcache _sb _fb
