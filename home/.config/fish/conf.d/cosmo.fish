# Fish replacement for `eval "$(cosmo --env staging env)"`.
# The heavy lifting is in ~/bin/cosmo-env, which translates cosmo's POSIX
# exports into fish `set -gx` lines. Absolute path because conf.d runs before
# config.fish adds ~/bin to PATH.
#
# Decade profile only (~/.config/mac-dotfiles/profile, set via update-dotfiles profile).
set -l __dotfiles_profile ""
if test -r "$HOME/.config/mac-dotfiles/profile"
    read __dotfiles_profile < "$HOME/.config/mac-dotfiles/profile"
end
test "$__dotfiles_profile" = decade; or return

set -l __cosmo_env $HOME/bin/cosmo-env

if status is-interactive; and test -x $__cosmo_env
    $__cosmo_env 2>/dev/null | source
end

function good-morning --description 'cosmo good-morning, then load cosmo env into this shell'
    $HOME/bin/cosmo-env good-morning $argv | source
end

function cosmo-reload --description 'Reload cosmo env vars into this shell'
    $HOME/bin/cosmo-env $argv | source
end
