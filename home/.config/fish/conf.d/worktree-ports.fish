# Fish shims for decade-eng/web's scripts/dev-tools/worktree-ports.zsh.
# Each command runs the repo's zsh implementation in a zsh subprocess, so this
# never drifts from upstream. Prefers the copy in the current worktree (always
# matches the checked-out branch), falling back to the installed copy.
#
# `wslot` is fish-only: it wraps the WT_SLOT / .worktree-slot overrides so you
# don't have to remember that a plain `set WT_SLOT` is invisible to zsh.

set -q WT_CANONICAL_ROOT; or set -gx WT_CANONICAL_ROOT $HOME/dev/decade/web

function __wt_script
    set -l root (git rev-parse --show-toplevel 2>/dev/null)
    for candidate in $root/scripts/dev-tools/worktree-ports.zsh \
            $WT_CANONICAL_ROOT/scripts/dev-tools/worktree-ports.zsh \
            $HOME/.config/worktree-ports/worktree-ports.zsh
        if test -f $candidate
            echo $candidate
            return 0
        end
    end
    echo "worktree-ports.zsh not found (set WT_CANONICAL_ROOT)" >&2
    return 1
end

function __wt_zsh --description 'Run a worktree-ports.zsh function via zsh'
    set -l script (__wt_script); or return 1
    if set -q WT_SLOT; and not set -qx WT_SLOT
        echo "warning: WT_SLOT=$WT_SLOT is set but not exported, so it's ignored." >&2
        echo "         use 'wslot $WT_SLOT' (or 'set -gx WT_SLOT $WT_SLOT') instead." >&2
    end
    # -i: an interactive zsh survives Ctrl+C and returns the server's exit status,
    # matching what zsh users get. Non-interactive zsh would die → status 130.
    zsh -fic 'source "$1"; shift; "$@"' __wt_zsh $script $argv
end

for cmd in wports wdev-url killdev killport setup-worktree
    function $cmd --inherit-variable cmd
        __wt_zsh $cmd $argv
    end
end

function wdev
    __wt_zsh wdev $argv
    set -l s $status
    # Ctrl+C is how you stop wdev, so don't flag it as a failure. Storybook 9
    # exits 7 on SIGINT (in plain zsh too); 130 is a process killed by SIGINT.
    # Real wdev failures (port in use, missing binary) return 1 and pass through.
    contains -- $s 7 130; and return 0
    return $s
end

function __wt_valid_slot -a n
    string match -qr '^[0-9]+$' -- $n; and test $n -ge 1 -a $n -le 97
end

function __wslot_usage
    echo "usage:"
    echo "  wslot              show this worktree's slot and every worktree's slot"
    echo "  wslot <1-97>       use that slot in THIS terminal only (exports WT_SLOT)"
    echo "  wslot clear        stop overriding in this terminal"
    echo "  wslot pin <1-97>   pin this worktree durably (writes .worktree-slot)"
    echo "  wslot unpin        remove the pin"
    echo
    echo "precedence: terminal override > pin file > path hash. The main checkout"
    echo "($WT_CANONICAL_ROOT) is always slot 0 and ignores both."
end

function __wslot_table
    set -l script (__wt_script); or return 1
    set -l here (git rev-parse --show-toplevel 2>/dev/null)
    set -l paths (git worktree list --porcelain 2>/dev/null | string replace -rf '^worktree ' '')
    test -n "$here"; or set paths
    set -l slots
    for p in $paths
        if test "$p" = "$here"
            set -a slots (zsh -fc 'source "$1"; _wt_slot "$2"' _ $script $p 2>/dev/null)
        else
            set -a slots (env -u WT_SLOT zsh -fc 'source "$1"; _wt_slot "$2"' _ $script $p 2>/dev/null)
        end
    end
    echo
    echo "worktrees:"
    for i in (seq (count $paths))
        set -l s $slots[$i]
        set -l notes
        test "$paths[$i]" = "$here"; and set -a notes "← you are here"
        test (count (string match -- $s $slots)) -gt 1; and set -a notes "COLLISION"
        printf "  slot %-3s web %-5s sb %-5s %s %s\n" $s (math 3000 + $s \* 10) (math 6006 + $s \* 10) $paths[$i] "$notes"
    end
end

function wslot --description 'Show or override the worktree-ports slot'
    set -l root (git rev-parse --show-toplevel 2>/dev/null)
    switch "$argv[1]"
        case ''
            if test -n "$root"
                __wt_zsh wports; or return 1
                __wslot_table
            else
                echo "not in a git repo"
            end
            echo
            __wslot_usage
        case clear
            set -e WT_SLOT
            echo "WT_SLOT cleared in this terminal"
        case pin
            if test -z "$root"
                echo "not in a git repo" >&2; return 1
            end
            if not __wt_valid_slot "$argv[2]"
                echo "usage: wslot pin <1-97>" >&2; return 1
            end
            echo $argv[2] >$root/.worktree-slot
            echo "pinned $root to slot $argv[2] (.worktree-slot)"
            set -q WT_SLOT; and echo "note: WT_SLOT=$WT_SLOT in this terminal still wins; run 'wslot clear'"
        case unpin
            if test -n "$root"; and test -f $root/.worktree-slot
                rm $root/.worktree-slot
                echo "removed $root/.worktree-slot"
            else
                echo "no .worktree-slot to remove"
            end
        case help -h --help
            __wslot_usage
        case '*'
            if not __wt_valid_slot "$argv[1]"
                echo "invalid slot '$argv[1]'" >&2
                __wslot_usage >&2
                return 1
            end
            set -gx WT_SLOT $argv[1]
            if test "$root" = "$WT_CANONICAL_ROOT"
                echo "WT_SLOT=$argv[1] set for this terminal, but this is the main checkout: it stays on slot 0"
            else
                echo "WT_SLOT=$argv[1] for this terminal (web "(math 3000 + $argv[1] \* 10)", storybook "(math 6006 + $argv[1] \* 10)")"
            end
    end
end

complete -c wdev -f -a 'web storybook' -d app
complete -c wdev-url -f -a 'web storybook'
complete -c wslot -f -n __fish_use_subcommand -a 'clear pin unpin help'
