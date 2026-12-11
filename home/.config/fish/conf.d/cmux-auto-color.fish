# Auto-color cmux workspaces by directory bucket + project/worktree segment.
# Palette is derived from the Shades of Purple theme (Ghostty + Neovim).
#
# Buckets:
#   - ~/Documents/PKM         -> Signature violet (#B362FF)
#   - ~/dev/decade/<dir>      -> Warm gold / orange / pink / magenta (Decade machine only)
#   - ~/dev/code/<dir>        -> Cool cyan / teal / emerald
#   - everywhere else         -> Indigo / lavender (keyed by first two path segments)
#
# Manual override in the current shell:
#   cmux-color                Show resolved bucket, key, and color
#   cmux-color <name|#hex>    Lock workspace to a specific color
#   cmux-color auto           Unlock and re-apply automatic color
#   cmux-color clear          Clear workspace color and pause auto-coloring

function __cmux_color_hash_pick --argument-names key
    set -l palette $argv[2..-1]
    set -l count (count $palette)
    if test $count -le 1
        printf '%s\n' "$palette[1]"
        return 0
    end
    set -l crc (printf '%s' "$key" | cksum | string split -f1 ' ')
    set -l idx (math "($crc % $count) + 1")
    printf '%s\n' "$palette[$idx]"
end

function __cmux_resolve_dir_color --argument-names dir
    test -n "$dir"; or set dir "$PWD"
    set -l rel (string replace -- "$HOME/" '' "$dir")

    # 1. PKM vault -> signature Shades of Purple violet
    if test "$dir" = "$HOME/Documents/PKM"; or string match -q -- "$HOME/Documents/PKM/*" "$dir"
        printf 'pkm\tPKM\t#B362FF\n'
        return 0
    end

    # 2. Decade work repos -> warm spectrum (gold / orange / pink / magenta)
    #    Decade laptop only (same HOME guard as setup.sh and cosmo.fish).
    if test "$HOME" = /Users/brunno.santos
        and begin
            test "$dir" = "$HOME/dev/decade"
            or string match -q -- "$HOME/dev/decade/*" "$dir"
        end
        set -l rest (string replace -- "$HOME/dev/decade" '' "$dir" | string trim -l -c '/')
        set -l seg (string split -m 1 '/' -- "$rest")[1]
        test -n "$seg"; or set seg decade
        set -l color (__cmux_color_hash_pick "$seg" \
            '#FAD000' '#FF9D00' '#FF628C' '#FF2C70' \
            '#FF77FF' '#F1D000' '#FF7300' '#EC3A37')
        printf 'decade\t%s\t%s\n' "$seg" "$color"
        return 0
    end

    # 3. Personal code repos -> cool spectrum (cyan / teal / emerald)
    if test "$dir" = "$HOME/dev/code"; or string match -q -- "$HOME/dev/code/*" "$dir"
        set -l rest (string replace -- "$HOME/dev/code" '' "$dir" | string trim -l -c '/')
        set -l seg (string split -m 1 '/' -- "$rest")[1]
        test -n "$seg"; or set seg code
        set -l color (__cmux_color_hash_pick "$seg" \
            '#00C5C7' '#79E8FB' '#3AD900' '#A5FF90' '#43D426' '#9EFFFF')
        printf 'code\t%s\t%s\n' "$seg" "$color"
        return 0
    end

    # 4. Everywhere else -> indigo / lavender spectrum, keyed by up to 2 path segments
    if test "$dir" = "$HOME"
        printf 'other\t~\t#6943FF\n'
        return 0
    end

    set -l segs (string split '/' -- (string trim -c '/' -- "$rel"))
    set -l key "$segs[1]"
    if test (count $segs) -ge 2
        set key "$segs[1]/$segs[2]"
    end
    set -l color (__cmux_color_hash_pick "$key" '#6943FF' '#6871FF' '#7E46DF' '#A599E9')
    printf 'other\t%s\t%s\n' "$key" "$color"
end

function __cmux_cli_bin
    if set -q CMUX_BUNDLED_CLI_PATH; and test -x "$CMUX_BUNDLED_CLI_PATH"
        printf '%s\n' "$CMUX_BUNDLED_CLI_PATH"
        return 0
    end
    command -s cmux
end

function __cmux_color_to_fish_hex --argument-names color
    if string match -qr '^#[0-9A-Fa-f]{6}$' -- "$color"
        string sub -s 2 -- "$color"
        return 0
    end
    switch (string lower -- "$color")
        case red;      echo E53935
        case crimson;  echo C0392B
        case orange;   echo FB8C00
        case amber;    echo FFB300
        case olive;    echo 827717
        case green;    echo 43A047
        case teal;     echo 00897B
        case aqua;     echo 00ACC1
        case blue;     echo 1E88E5
        case navy;     echo 283593
        case indigo;   echo 5E35B1
        case purple;   echo 8E24AA
        case magenta;  echo D81B60
        case rose;     echo F06292
        case brown;    echo 6D4C41
        case charcoal; echo 546E7A
        case '*'
            return 1
    end
end

function __cmux_set_prompt_hint --argument-names color
    if test "$color" = clear; or test -z "$color"
        set -e __CMUX_PROMPT_DOT
        return 0
    end
    set -l hex (__cmux_color_to_fish_hex "$color"); or begin
        set -e __CMUX_PROMPT_DOT
        return 0
    end
    set -g __CMUX_PROMPT_DOT (string join '' -- (set_color "$hex") '●' (set_color normal) ' ')
end

function __cmux_apply_workspace_color --argument-names color
    __cmux_set_prompt_hint "$color"
    set -q CMUX_WORKSPACE_ID; and test -n "$CMUX_WORKSPACE_ID"; or return 0
    set -l cli (__cmux_cli_bin); or return 0
    if test "$color" = clear
        "$cli" workspace-action --workspace "$CMUX_WORKSPACE_ID" --action clear-color >/dev/null 2>&1 &
    else
        "$cli" workspace-action --workspace "$CMUX_WORKSPACE_ID" --action set-color --color "$color" >/dev/null 2>&1 &
    end
    disown 2>/dev/null
end

function __cmux_auto_color_update --on-variable PWD
    status is-interactive; or return 0
    set -q CMUX_WORKSPACE_ID; and test -n "$CMUX_WORKSPACE_ID"; or return 0
    set -q __CMUX_COLOR_LOCKED; and test "$__CMUX_COLOR_LOCKED" = 1; and return 0

    set -l resolved (string split \t -- (__cmux_resolve_dir_color "$PWD"))
    set -l color "$resolved[3]"
    test -n "$color"; or return 0
    test "$color" = "$__CMUX_LAST_AUTO_COLOR"; and return 0

    set -g __CMUX_LAST_AUTO_COLOR "$color"
    __cmux_apply_workspace_color "$color"
end

function cmux-color --description 'Show or override automatic cmux workspace color'
    switch "$argv[1]"
        case ''
            set -l resolved (string split \t -- (__cmux_resolve_dir_color "$PWD"))
            if set -q __CMUX_COLOR_LOCKED; and test "$__CMUX_COLOR_LOCKED" = 1
                set -l active "$__CMUX_LAST_AUTO_COLOR"
                test -n "$active"; or set active clear
                printf 'bucket=%s key=%s color=%s (locked; auto=%s)\n' "$resolved[1]" "$resolved[2]" "$active" "$resolved[3]"
            else
                printf 'bucket=%s key=%s color=%s (auto)\n' "$resolved[1]" "$resolved[2]" "$resolved[3]"
            end
        case auto
            set -e __CMUX_COLOR_LOCKED
            set -e __CMUX_LAST_AUTO_COLOR
            __cmux_auto_color_update
        case clear
            set -g __CMUX_COLOR_LOCKED 1
            set -e __CMUX_LAST_AUTO_COLOR
            __cmux_apply_workspace_color clear
        case -h --help
            echo "usage: cmux-color [auto | clear | <color-name|#RRGGBB>]"
        case '*'
            set -g __CMUX_COLOR_LOCKED 1
            set -g __CMUX_LAST_AUTO_COLOR "$argv[1]"
            __cmux_apply_workspace_color "$argv[1]"
    end
end

complete -c cmux-color -f -n __fish_use_subcommand -a 'auto clear Red Crimson Orange Amber Olive Green Teal Aqua Blue Navy Indigo Purple Magenta Rose Brown Charcoal'

if status is-interactive; and set -q CMUX_WORKSPACE_ID; and test -n "$CMUX_WORKSPACE_ID"
    __cmux_auto_color_update
end
