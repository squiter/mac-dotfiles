# Decade laptop only, matching conf.d/cosmo.fish and setup.sh.
test "$HOME" = /Users/brunno.santos; or return

if command -q cosmo
    command cosmo completion fish | source
end
