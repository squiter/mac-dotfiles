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

When OMP is installed, setup applies `symbolPreset: nerd` using
`omp config set symbolPreset nerd`, preserving other OMP settings.
This uses the configured Nerd Font for full-height Powerline edges in both
cmux and Ghostty. OMP itself and its private configuration are not managed here.
If you install OMP after running setup, run the command above once.

## Additional configs that I failed to automate

### iTerm2

Open iTerm2, navigate to General->Settings and point the settings directory to: `~/iterm2`. **Do not copy current configurations after doing that, it'll erase your saved ones!**.

### Raycast

Go to settings->advanced and import the settings saved on `~/raycast`
