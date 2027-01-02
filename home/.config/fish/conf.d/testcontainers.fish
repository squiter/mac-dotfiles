# Testcontainers on Colima, needed for Decade's integration tests.
# DOCKER_HOST points the Docker client at Colima's socket; the socket override
# is the path as seen from inside the VM (what gets mounted into containers);
# Ryuk is disabled because it can't reach the socket under Colima.
#
# Decade profile only (same profile check as cosmo.fish / setup.sh).
set -l __dotfiles_profile ""
if test -r "$HOME/.config/mac-dotfiles/profile"
    read __dotfiles_profile < "$HOME/.config/mac-dotfiles/profile"
end
test "$__dotfiles_profile" = decade; or return

set -gx DOCKER_HOST unix://$HOME/.colima/default/docker.sock
set -gx TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE /var/run/docker.sock
set -gx TESTCONTAINERS_RYUK_DISABLED true
