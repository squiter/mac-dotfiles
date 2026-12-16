# Navi interactive cheatsheet integration and cheat-repo helpers.
if not status is-interactive; or not command -q navi
    return
end

# Shell widget: replaces the current command line with a navi snippet.
# Bound to Ctrl-G in Fish (note: FZF_DEFAULT_OPTS keeps ctrl-g:abort inside fzf).
navi widget fish | source

# Quick query abbreviations (ported from legacy Bash config)
abbr -a n 'navi --best-match --query'
abbr -a np 'navi --print --best-match --query'

function _navi_cheat_repos
    echo $HOME/dev/code/cheats
    echo $HOME/dev/code/private-cheats
end

function navi-edit --description 'Pick a .cheat file from cheats/private-cheats and open in $EDITOR'
    set -l files
    for repo in (_navi_cheat_repos)
        if test -d "$repo"
            set -a files (find "$repo" -type f -name '*.cheat' | sort)
        end
    end

    if test (count $files) -eq 0
        echo "No .cheat files found in ~/dev/code/{cheats,private-cheats}" >&2
        return 1
    end

    set -l selected (printf '%s\n' $files | fzf --prompt='Edit cheat> ' --preview 'bat --style=plain --color=always {} 2>/dev/null || cat {}')
    if test -n "$selected"
        eval $EDITOR (string escape -- "$selected")
    end
end

function navi-new --description 'Create or open a .cheat file: navi-new [public|private] <relative-path>'
    if test (count $argv) -lt 1
        echo "Usage: navi-new [public|private] <path-without-ext>" >&2
        echo "Examples:" >&2
        echo "  navi-new private work         # ~/dev/code/private-cheats/work.cheat" >&2
        echo "  navi-new public git           # ~/dev/code/cheats/common/git.cheat" >&2
        return 2
    end

    set -l scope private
    set -l relpath $argv[1]
    if test (count $argv) -ge 2
        set scope $argv[1]
        set relpath $argv[2]
    end

    set -l base
    switch $scope
        case public pub
            set base $HOME/dev/code/cheats/common
        case private priv
            set base $HOME/dev/code/private-cheats
        case '*'
            echo "Unknown scope '$scope' (use 'public' or 'private')" >&2
            return 2
    end

    if not string match -q '*.cheat' -- "$relpath"
        set relpath "$relpath.cheat"
    end

    set -l target "$base/$relpath"
    mkdir -p (dirname "$target")

    if not test -f "$target"
        set -l tag (basename "$target" .cheat)
        printf '%% %s\n\n# Description\ncommand <arg>\n' "$tag" > "$target"
    end

    eval $EDITOR (string escape -- "$target")
end

function navi-rm --description 'Delete a .cheat file from cheats/private-cheats after confirmation'
    set -l files
    for repo in (_navi_cheat_repos)
        if test -d "$repo"
            set -a files (find "$repo" -type f -name '*.cheat' | sort)
        end
    end

    if test (count $files) -eq 0
        echo "No .cheat files found in ~/dev/code/{cheats,private-cheats}" >&2
        return 1
    end

    set -l selected (printf '%s\n' $files | fzf --prompt='Remove cheat> ' --preview 'bat --style=plain --color=always {} 2>/dev/null || cat {}')
    if test -z "$selected"
        return 0
    end

    read -l -P "Remove $selected? [y/N] " confirm
    if string match -qi 'y' -- "$confirm"
        rm -- "$selected"
        echo "Removed $selected (run navi-sync to commit & push)"
    end
end

function navi-sync --description 'Pull/commit/push changes in ~/dev/code/{cheats,private-cheats}'
    set -l message $argv[1]
    if test -z "$message"
        set message "chore: update cheats"
    end

    for repo in (_navi_cheat_repos)
        if not test -d "$repo/.git"
            echo "==> Skipping $repo (not cloned)"
            continue
        end

        echo "==> Syncing "(basename "$repo")"..."
        if test -n "$(git -C "$repo" status --porcelain)"
            git -C "$repo" add -A
            git -C "$repo" commit -m "$message"
        end
        git -C "$repo" pull --rebase
        git -C "$repo" push
    end
end
