# Squiter's OSX dotfiles

Just clone this repo, move yourself to it and run:

```
./setup.sh
```

## cmux

The Brewfile installs cmux. Setup uses Stow to link
`home/.config/cmux/cmux.json` to `~/.config/cmux/cmux.json`.
Edit this file to keep cmux shortcuts in Git, then run `cmux reload-config`.

| Shortcut | Action |
| --- | --- |
| Ctrl+X, then Shift+Backslash | Split right |
| Ctrl+X, then - | Split down |
| Ctrl+X, then O | Run `cd $(all_projects \| fzf)` in the current terminal |

The project picker uses the existing `all_projects` shell alias and `fzf`.
It sends the command to whichever program is running in the terminal.

## OMP

The Brewfile installs OMP through the
[official Homebrew formula](https://omp.sh/docs/install), `can1357/tap/omp`.
It is managed by `brew bundle`, including through `update-dotfiles`.

Setup checks `omp --version`, applies `symbolPreset: nerd`, and restores the
shared plugins. The preset uses the configured Nerd Font for full-height
Powerline edges in both cmux and Ghostty. Provider credentials, model selection,
and other private configuration still need to be configured on each new Mac.

Setup runs `sync_omp_config` to merge the credential lookup in `omp-models.yml`
into the local OMP models file. Existing routing, model overrides, and other
providers are preserved; changes get a timestamped backup. The models file is
not a Stow link, so work-only settings stay on the work Mac. Fresh Macs get no
model or endpoint restriction.

The shared lookup reads the OpenRouter API key from local `~/.secrets.fish`,
even without an interactive shell (such as `/side` in cmux). Provision that
private file on each Mac with `OPENROUTER_API_KEY`; its contents are never
stored in this repository. Run `sync_omp_config` after changing `omp-models.yml`.

### Shared plugins

`omp-plugins/` stores the npm/Git plugin manifest, Bun lockfile (exact revisions),
and enablement/features. Setup restores them using OMP's embedded Bun with
`--frozen-lockfile`. These scripts manage the default `~/.omp/plugins` location;
XDG/profile installations, marketplace plugins, and local plugin links are not
managed by this snapshot.

After installing, upgrading, enabling, or disabling a plugin:

```sh
save_omp_plugins
```

Review and commit the changes in `omp-plugins/`, then push. On another Mac, pull
the repository and run `sync_omp_plugins`. Before the scripts have been linked
by setup, use `bash home/bin/save_omp_plugins` or
`bash home/bin/sync_omp_plugins` from this repository.

Restore replaces the local npm/Git plugin selection with the shared snapshot;
save any local changes you want to keep first. Restart OMP after restoring.
Plugin settings (which can contain secrets) remain local and are preserved.
Neither `node_modules/`, caches, nor the private `omp-plugins.lock.json` is saved.
This shares plugin versions and features, not OMP credentials or general settings.

## Additional configs that I failed to automate

### iTerm2

Open iTerm2, navigate to General->Settings and point the settings directory to: `~/iterm2`. **Do not copy current configurations after doing that, it'll erase your saved ones!**.

### Raycast

Go to settings->advanced and import the settings saved on `~/raycast`
