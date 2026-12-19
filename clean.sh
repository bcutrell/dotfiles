#!/bin/sh
# Usage: sh clean.sh <cache|unlink|doctor|all>
set -eu

REPO=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
cd "$REPO"
. "$REPO/lib.sh"

OS=$(os)

usage() {
    cat <<'EOF'
Usage: sh clean.sh <command>

  cache    Show sizes and remove build/tool caches (per-item confirm).
  unlink   Remove every symlink this repo created, restore newest backup.
  doctor   Same report as `setup.sh --check`.
  all      cache, then unlink.
EOF
}

size_of() {
    [ -e "$1" ] || return 1
    _s=$(du -sh "$1" 2>/dev/null) || return 1
    _s=${_s%%	*}
    while :; do case $_s in ' '*) _s=${_s# } ;; *) break ;; esac; done
    printf '%s' "$_s"
}

size_line() { printf '  %-38s %6s   ' "$1" "$2"; }

# offer <path> <label>
offer() {
    _sz=$(size_of "$1") || return 0
    size_line "$2" "$_sz"
    if confirm 'remove?' n; then
        rm -rf "$1"
        log "removed $1"
    fi
}

cmd_cache() {
    step "Caches"
    offer "$HOME/.cache/pip"                  "pip cache"
    offer "$HOME/.npm/_cacache"               "npm cache"
    offer "$HOME/.cache/Homebrew"             "Homebrew cache"
    offer "$HOME/.cache/go-build"             "Go build cache"
    offer "$HOME/.local/share/nvim/lazy"      "nvim plugins (lazy.nvim)"
    offer "$HOME/.local/share/nvim/mason"     "nvim LSP servers (mason)"
    offer "$HOME/.cache/nvim"                 "nvim cache"
    offer "$HOME/.vim/plugged"                "old vim plugins (vim-plug)"
    offer "$HOME/.cache/zsh"                  "zsh init cache"
    offer "$HOME/.cache/bash"                 "bash init cache"

    if [ "$OS" = debian ]; then
        size_line "apt cache" "$(size_of /var/cache/apt || echo '?')"
        confirm 'clean?' n && { sudo apt-get clean; sudo apt-get autoremove -y -qq; log "apt cleaned"; }
    fi

    _b=$BACKUP_ROOT
    if [ -d "$_b" ]; then
        step "Old dotfiles backups"
        set -- "$_b"/*
        [ -e "$1" ] || set --
        log "$# backup(s), $(size_of "$_b" || echo 0) total -- keeping the newest"
        while [ $# -gt 1 ]; do
            offer "$1" "backup $(basename "$1")"
            shift
        done
    fi
}

cmd_unlink() {
    step "Unlinking"
    manifest | while read -r src dst; do
        if is_our_link "$dst" "$src"; then
            rm "$HOME/$dst"; log "removed ~/$dst"
        fi
    done

    _b=$BACKUP_ROOT
    set -- "$_b"/*
    if [ -e "$1" ]; then eval "_latest=\${$#}"; _latest=$(basename "$_latest"); else _latest=''; fi
    if [ -n "$_latest" ] && confirm "Restore the most recent backup ($_latest)?" y; then
        step "Restoring $_b/$_latest"
        (cd "$_b/$_latest" && find . -mindepth 1 -maxdepth 2 \( -type f -o -type d \) -print) \
        | sed 's|^\./||' | while read -r f; do
            [ -e "$_b/$_latest/$f" ] || continue
            [ -d "$_b/$_latest/$f" ] && [ ! -e "$HOME/$f" ] && continue
            if [ -e "$HOME/$f" ]; then
                warn "~/$f exists, not overwriting"
            else
                mkdir -p "$(dirname "$HOME/$f")"
                cp -a "$_b/$_latest/$f" "$HOME/$f"
                log "restored ~/$f"
            fi
        done
    fi

    step "Dangling symlinks in \$HOME"
    find "$HOME" -maxdepth 2 -type l ! -exec test -e {} \; -print 2>/dev/null || true
}

case "${1:-}" in
    cache)  cmd_cache ;;
    unlink) cmd_unlink ;;
    doctor) sh "$REPO/setup.sh" --check ;;
    all)    cmd_cache; cmd_unlink ;;
    ''|--help|-h) usage; [ -z "${1:-}" ] && exit 2 || exit 0 ;;
    *) printf 'Unknown command: %s\n\n' "$1" >&2; usage >&2; exit 2 ;;
esac
