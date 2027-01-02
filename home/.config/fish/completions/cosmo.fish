# Decade profile only, matching conf.d/cosmo.fish and setup.sh.
set -l __dotfiles_profile ""
if test -r "$HOME/.config/mac-dotfiles/profile"
    read __dotfiles_profile < "$HOME/.config/mac-dotfiles/profile"
end
test "$__dotfiles_profile" = decade; or return

if command -q cosmo
    command cosmo completion fish | source
end
