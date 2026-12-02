# Testcontainers on Colima, needed for Decade's integration tests.
# DOCKER_HOST points the Docker client at Colima's socket; the socket override
# is the path as seen from inside the VM (what gets mounted into containers);
# Ryuk is disabled because it can't reach the socket under Colima.
#
# Decade laptop only (same home-directory check as cosmo.fish / setup.sh).
test "$HOME" = /Users/brunno.santos; or return

set -gx DOCKER_HOST unix://$HOME/.colima/default/docker.sock
set -gx TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE /var/run/docker.sock
set -gx TESTCONTAINERS_RYUK_DISABLED true
