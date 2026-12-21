# Terminal-agnostic git worktree workflow helper (`wt`).
# Keeps main checkouts clean under ~/dev/<bucket>/<repo> and places all
# worktrees under ~/dev/worktrees/<bucket>/<repo>/<slug>.
#
# Usage:
#   wt                         Fuzzy-pick a worktree of the current repo and cd into it
#   wt main                    Jump back to the main checkout of the current repo
#   wt new <slug> [branch] [base]
#                              Create ~/dev/worktrees/<bucket>/<repo>/<slug> and cd into it
#   wt ls [--all]              List worktrees for current repo (or all under ~/dev)
#   wt rm [-d] [slug|path]     Remove a worktree (fzf picker if omitted; -d deletes branch)
#   wt clean [-n|--dry-run]    Prune stale entries & remove clean merged worktrees

function __wt_main_root
    set -l line (git worktree list --porcelain 2>/dev/null | head -n 1)
    test -n "$line"; or return 1
    string replace -r '^worktree ' '' -- "$line"
end

function __wt_target_base --argument-names main_root
    set -l rel (string replace -- "$HOME/dev/" '' "$main_root")
    if test "$rel" != "$main_root"
        set -l parts (string split '/' -- "$rel")
        if test (count $parts) -ge 2
            printf '%s/dev/worktrees/%s/%s\n' "$HOME" "$parts[1]" "$parts[2]"
            return 0
        end
    end
    printf '%s/dev/worktrees/other/%s\n' "$HOME" (basename "$main_root")
end

function __wt_default_ref --argument-names main_root
    set -l ref (git -C "$main_root" symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null)
    if test -n "$ref"
        printf '%s\n' "$ref"
        return 0
    end
    for candidate in origin/main main origin/master master
        if git -C "$main_root" rev-parse --verify -q "$candidate" >/dev/null 2>&1
            printf '%s\n' "$candidate"
            return 0
        end
    end
    return 1
end

function __wt_list_entries --argument-names main_root
    # Emits: <path>\t<branch_or_detached>\t<role>
    git -C "$main_root" worktree list --porcelain 2>/dev/null | awk -v main="$main_root" '
        /^worktree / { path = substr($0, 10); branch = "(detached)"; next }
        /^branch /   { b = substr($0, 8); sub(/^refs\/heads\//, "", b); branch = b; next }
        /^detached$/ { branch = "(detached)"; next }
        /^prunable/  { branch = branch " [prunable]"; next }
        /^$/ {
            if (path != "") {
                role = (path == main) ? "main" : "wt"
                printf "%s\t%s\t%s\n", path, branch, role
                path = ""
            }
        }
        END {
            if (path != "") {
                role = (path == main) ? "main" : "wt"
                printf "%s\t%s\t%s\n", path, branch, role
            }
        }
    '
end

function wt --description 'Manage and jump between git worktrees under ~/dev/worktrees'
    set -l cmd "$argv[1]"

    switch "$cmd"
        case -h --help help
            echo "usage: wt [subcommand]"
            echo ""
            echo "  wt                              Fuzzy-pick a worktree in this repo and cd into it"
            echo "  wt main                         cd to the main checkout of this repo"
            echo "  wt new <slug> [branch] [base]   Create ~/dev/worktrees/<bucket>/<repo>/<slug> and cd"
            echo "  wt ls [--all]                   List worktrees for this repo (or all repos)"
            echo "  wt rm [-d] [slug|path]          Remove a worktree (-d also deletes its branch)"
            echo "  wt clean [-n|--dry-run]         Prune stale entries & remove clean merged worktrees"
            return 0

        case ls
            if test "$argv[2]" = --all; or test "$argv[2]" = -a
                for base in "$HOME/dev"/*
                    test -d "$base"; or continue
                    test (basename "$base") = worktrees; and continue
                    for d in "$base"/*
                        test -d "$d/.git"; or continue
                        set -l lines (git -C "$d" worktree list 2>/dev/null)
                        if test (count $lines) -gt 1
                            echo (string join '' -- (set_color cyan) (string replace -- "$HOME" '~' "$d") (set_color normal))
                            for l in $lines
                                echo "  $l"
                            end
                        end
                    end
                end
                return 0
            end
            git worktree list
            return $status

        case main root
            set -l main_root (__wt_main_root); or begin
                echo "wt: not inside a git repository" >&2
                return 1
            end
            cd "$main_root"
            return $status

        case new add
            set -l main_root (__wt_main_root); or begin
                echo "wt: not inside a git repository" >&2
                return 1
            end
            set -l raw_slug "$argv[2]"
            if test -z "$raw_slug"
                echo "usage: wt new <slug> [branch] [base]" >&2
                return 1
            end
            set -l branch "$argv[3]"
            test -n "$branch"; or set branch "$raw_slug"
            set -l base "$argv[4]"
            set -l slug (string replace -a '/' '-' -- "$raw_slug")

            set -l target_dir (string join '/' -- (__wt_target_base "$main_root") "$slug")
            if test -d "$target_dir"
                echo "wt: already exists, entering $target_dir"
                cd "$target_dir"
                return $status
            end

            mkdir -p (dirname "$target_dir")

            if git -C "$main_root" show-ref --verify --quiet "refs/heads/$branch"
                git -C "$main_root" worktree add "$target_dir" "$branch"; or return $status
            else if test -n "$base"
                git -C "$main_root" worktree add -b "$branch" "$target_dir" "$base"; or return $status
            else if git -C "$main_root" show-ref --verify --quiet "refs/remotes/origin/$branch"
                git -C "$main_root" worktree add --track -b "$branch" "$target_dir" "origin/$branch"; or return $status
            else
                git -C "$main_root" worktree add -b "$branch" "$target_dir"; or return $status
            end

            cd "$target_dir"
            return $status

        case rm remove
            set -l main_root (__wt_main_root); or begin
                echo "wt: not inside a git repository" >&2
                return 1
            end
            set -l delete_branch 0
            set -l arg ""
            for a in $argv[2..-1]
                if test "$a" = -d; or test "$a" = --delete-branch
                    set delete_branch 1
                else if test -z "$arg"
                    set arg "$a"
                end
            end

            set -l target_path ""
            set -l target_branch ""
            if test -n "$arg"
                for line in (__wt_list_entries "$main_root")
                    set -l cols (string split \t -- "$line")
                    test "$cols[3]" = wt; or continue
                    if test "$cols[1]" = "$arg"; or test (basename "$cols[1]") = "$arg"; or test "$cols[2]" = "$arg"
                        set target_path "$cols[1]"
                        set target_branch "$cols[2]"
                        break
                    end
                end
                if test -z "$target_path"
                    echo "wt: worktree not found: $arg" >&2
                    return 1
                end
            else
                set -l choices
                for line in (__wt_list_entries "$main_root")
                    set -l cols (string split \t -- "$line")
                    test "$cols[3]" = wt; or continue
                    set -l disp (string replace -- "$HOME" '~' "$cols[1]")
                    set -a choices (printf '%s\t%s\t%-32s  %s' "$cols[1]" "$cols[2]" "[$cols[2]]" "$disp")
                end
                if test (count $choices) -eq 0
                    echo "wt: no linked worktrees to remove"
                    return 0
                end
                set -l picked (printf '%s\n' $choices | fzf --height=40% --layout=reverse --border --delimiter=\t --with-nth=3 --prompt='Remove worktree > ')
                test -n "$picked"; or return 0
                set -l cols (string split \t -- "$picked")
                set target_path "$cols[1]"
                set target_branch "$cols[2]"
            end

            # Leave the directory before removing it if we are inside it
            if string match -q -- "$target_path*" "$PWD"
                cd "$main_root"
            end

            git -C "$main_root" worktree remove "$target_path"; or return $status
            rmdir (dirname "$target_path") 2>/dev/null

            if test $delete_branch -eq 1; and test -n "$target_branch"; and test "$target_branch" != "(detached)"
                git -C "$main_root" branch -d "$target_branch"
            end
            return 0

        case clean
            set -l main_root (__wt_main_root); or begin
                echo "wt: not inside a git repository" >&2
                return 1
            end
            set -l dry_run 0
            if test "$argv[2]" = -n; or test "$argv[2]" = --dry-run
                set dry_run 1
            end

            if test $dry_run -eq 1
                git -C "$main_root" worktree prune --dry-run -v
            else
                git -C "$main_root" worktree prune -v
            end

            set -l default_ref (__wt_default_ref "$main_root"); or begin
                echo "wt: could not determine default branch to check merged worktrees" >&2
                return 1
            end

            set -l removed 0
            for line in (__wt_list_entries "$main_root")
                set -l cols (string split \t -- "$line")
                test "$cols[3]" = wt; or continue
                set -l wt_path "$cols[1]"
                set -l wt_branch "$cols[2]"
                test -d "$wt_path"; or continue

                set -l dirty (git -C "$wt_path" status --porcelain 2>/dev/null)
                if test -n "$dirty"
                    continue
                end

                set -l head (git -C "$wt_path" rev-parse HEAD 2>/dev/null)
                if git -C "$main_root" merge-base --is-ancestor "$head" "$default_ref" 2>/dev/null
                    set removed (math $removed + 1)
                    if test $dry_run -eq 1
                        echo "[dry-run] would remove $wt_path ($wt_branch)"
                    else
                        if string match -q -- "$wt_path*" "$PWD"
                            cd "$main_root"
                        end
                        git -C "$main_root" worktree remove "$wt_path"; and begin
                            echo "removed $wt_path ($wt_branch)"
                            rmdir (dirname "$wt_path") 2>/dev/null
                            if test -n "$wt_branch"; and test "$wt_branch" != "(detached)"
                                git -C "$main_root" branch -d "$wt_branch" 2>/dev/null
                            end
                        end
                    end
                end
            end

            if test $removed -eq 0
                echo "wt: no clean merged worktrees to remove (checked against $default_ref)"
            end
            return 0

        case ''
            set -l main_root (__wt_main_root); or begin
                echo "wt: not inside a git repository" >&2
                return 1
            end
            set -l choices
            for line in (__wt_list_entries "$main_root")
                set -l cols (string split \t -- "$line")
                set -l disp (string replace -- "$HOME" '~' "$cols[1]")
                set -l marker " "
                if test "$cols[1]" = "$PWD"; or string match -q -- "$cols[1]/*" "$PWD"
                    set marker "●"
                end
                set -a choices (printf '%s\t%s %-30s  %s' "$cols[1]" "$marker" "[$cols[2]]" "$disp")
            end

            if test (count $choices) -le 1
                echo "wt: only one worktree exists (use 'wt new <slug>' to create one)"
                return 0
            end

            set -l picked (printf '%s\n' $choices | fzf --height=40% --layout=reverse --border --delimiter=\t --with-nth=2 --prompt='Worktree > ')
            test -n "$picked"; or return 0
            set -l target (string split \t -- "$picked")[1]
            cd "$target"
            return $status

        case '*'
            echo "wt: unknown subcommand '$cmd' (run 'wt --help')" >&2
            return 1
    end
end

complete -c wt -f -n __fish_use_subcommand -a 'main new ls rm clean help'
