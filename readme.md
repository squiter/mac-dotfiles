# Squiter's OSX dotfiles

Just clone this repo, move yourself to it and run:

```
./setup.sh
```

## Machine profiles

Each Mac has an explicit local profile, `personal` or `decade`, stored outside Git
in `~/.config/mac-dotfiles/profile`. It is never inferred from `$HOME`, username,
or hostname. When no profile is set, **nothing assumes a personal profile**:
personal Homebrew packages, `op-agentes`, Decade shell settings, and per-profile
OMP models/credential lookups all stay off until a profile is chosen.

```sh
update-dotfiles profile            # show this Mac's profile
update-dotfiles profile personal   # set or switch to personal
update-dotfiles profile decade     # set or switch to decade
```

- Setting a profile from unset or switching between profiles **always asks for
  `[y/N]` confirmation**. Only `y`/`yes` applies; Enter, `n`, or EOF cancels and
  leaves everything unchanged. Re-running with the already-active profile is
  idempotent and does not prompt.
- On a fresh `./setup.sh` with no profile yet, an interactive numbered menu asks
  `1. Personal` / `2. Decade` and confirms before saving. Non-interactive runs
  without a profile stop immediately instead of guessing.
- **Already-configured Macs:** nothing breaks while unset — `sync_omp_config`
  applies only `omp-config.yml` shared preferences and `check-op-agentes` skips.
  Run `update-dotfiles profile personal` (or `decade`) once on each existing Mac.

What the profile controls:

| Area | `personal` | `decade` |
|---|---|---|
| Extra Homebrew packages | `custom/personal/Brewfile` | `custom/decade/Brewfile` |
| Git identity | Shared `~/.gitconfig` identity (`brunno@brunno.me`, personal signing key) | Includes `~/dev/decade/.gitconfig` (work signing key, plus work email under `~/dev/decade/`) |
| OpenRouter credential | Native `omp login openrouter` (personal account); removes only the managed Fish override from `models.yml` | Fish lookup of `OPENROUTER_API_KEY` from `~/.secrets.fish` via `models.yml` (work account) |
| OMP agents/models | `omp-config.personal.yml` | `omp-config.decade.yml` |
| `op-agentes` check | Runs and guides setup | Skips |
| Fish / picker / colors | Decade-only guards off | `cosmo` env, `testcontainers` env, `cosmo` completions, and `~/dev/decade` color/picker roots enabled |

`~/.gitconfig` includes `~/.config/mac-dotfiles/gitconfig`, which `update-dotfiles`
and `dotfiles-profile` keep in sync with the active profile.

After a confirmed profile change, Git's include and OMP settings are applied
immediately. Open a new shell (and restart Herdr and Tern) for shell, picker, and
color guards. Run `update-dotfiles homebrew` to install the new profile's extra
packages. Profile changes never run Homebrew automatically.

## OMP

The Brewfile installs OMP through the
[official Homebrew formula](https://omp.sh/docs/install), `can1357/tap/omp`.
It is managed by `brew bundle`, including through `update-dotfiles`.

Setup (and `update-dotfiles` / `update-dotfiles omp`) checks `omp --version`
and idempotently ensures all OMP pieces are configured:

1. `sync_omp_config` — applies shared preferences and the current Mac's
   agent and provider settings to `~/.omp/agent/`
2. `sync_omp_plugins` — restores the pinned plugins from `omp-plugins/`
3. `setup-omp-memory-dream` — when `omp-extensions` is cloned on the machine,
   ensures `omp-memory` + its skills directory are registered in `config.yml`,
   initializes `~/workspace/agent-memory` (with `commit.gpgsign=false`), and
   installs/loads the 04:00 dream + 13:00 catchup macOS LaunchAgents

Provider credentials (`~/.secrets.fish`) and private context remain local to
each Mac.

### Shared preferences, separate accounts

`sync_omp_config` merges `omp-config.yml` (UI, status line, memory and other
shared defaults) into the local `config.yml`, then applies exactly one machine
profile. The profile wins on overlapping settings. Other local settings are
preserved and changed files get a timestamped backup.

- Personal Macs: `omp-config.personal.yml` selects the main model, fast model
  and subagents. Run `omp login openrouter` once on each Mac with your own
  account. Sync removes the old shared Fish lookup from `models.yml` only
  when it matches the dotfiles setting exactly. Custom credentials stay put.
- Decade profile: `omp-config.decade.yml` selects the work models and agents.
  `omp-models.yml` supplies the work-only OpenRouter lookup from the local
  `OPENROUTER_API_KEY` in `~/.secrets.fish`, including non-interactive shells.
  Switching profiles also clears profile-managed `modelRoles` and
  `task.agentModelOverrides` keys left by the other profile before applying the
  active profile's settings; custom local overrides are preserved.

`update-dotfiles profile <name>` runs `sync_omp_config` for you after confirmation.
Run `sync_omp_config` after editing `omp-config*.yml` and start a new OMP session.
Keep account credentials, the OMP login store and `~/.secrets.fish` off Git.

### NAS MCPs (per-Mac opt-in)

On a Mac that should have the read-only Portainer and UGOS tools, create
`~/.omp/agent/nas-mcp.local.json` with `{"portainerUrl":"https://portainer.example.net"}`
using the real Portainer HTTPS origin. Keep this file local. `update-dotfiles omp`
installs the pinned packages and updates only the `portainer` and `ugos` MCP
entries; Macs without the file skip the NAS setup.

Keep `PORTAINER_API_KEY` in `~/.secrets.fish`. Portainer reads it whenever its
MCP process starts; use `/mcp reconnect portainer` after rotating the key.
For UGOS, sign in with
`~/.local/share/omp-nas-mcp/ugos/unc auth web` using a NAS endpoint with valid
HTTPS. Then run `/mcp reload` in OMP. To opt out on a previously configured Mac,
disable both servers with `/mcp disable <name>` and remove the opt-in file.

### Shared guidance and private context

Stow installs `home/.omp/agent/AGENTS.md` and its two portable imports:
`guidance/common.md` (personal preferences and publishing rules) and
`guidance/obsidian.md` (reusable note workflows). Edit those files to share
reviewed guidance across machines.

The entry point also imports the optional `~/.omp/agent/private.local.md`.
Keep vault locations, company details, and other private instructions there;
it can import further local files such as `guidance/decade.local.md`.
Provision private guidance separately on each machine. A missing optional
import is left as text by OMP and does not prevent the shared rules loading.

Private imports load globally on that machine, including when working on
company notes outside a code checkout. This separates publication, not model
access: it does not isolate profiles, sessions, or memory stores.

Only reviewed guidance files and the portable extensions/runners
(`dir-color.ts`, `00-omp-memory-runtime.ts`, `omp-memory-dream.sh`) are
allowlisted under `home/.omp/`.
Do not copy OMP configuration, credentials, sessions, generated memories, or
company guidance into the repository or force-add ignored files. Keep new
memories private; promote only reviewed, sanitized lessons into shared rules.
Start a new OMP session after changing guidance to load the updated imports.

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

## 1Password for coding agents

`op-agentes` runs the 1Password CLI as a read-only service account that only
sees the `Agentes` vault, so agents can read those items without an approval
prompt. The regular `op` is unaffected.

The token stays in each Mac's login Keychain and is never stored in this
repository. On the `personal` profile, `./setup.sh`, `update-dotfiles` and
`update-dotfiles op-agentes` run `setup-op-agentes`, which does nothing when the
token is already there. When it is missing, it creates a read-only service
account named after the Mac and saves the token without displaying it. 1Password
asks for approval, so sign in to `op` first. The `decade` profile (and an unset
profile) skips both the setup and the check below.

They then check agent access. `update-dotfiles op-agentes` returns a nonzero
status if the wrapper cannot authenticate or the visible vaults aren't exactly
`Agentes`; the full setup only warns. `update-dotfiles omp` runs the check alone
and never creates a token. The check covers vault visibility, not individual
item permissions.

An existing token is never replaced. If the check fails with one, review
connectivity and the service account on 1Password.com before rotating it. One
account per Mac lets you revoke a single machine. After revoking it, remove the
old token and run the setup again:

```sh
security delete-generic-password -a agentes-mac -s op-agentes
update-dotfiles op-agentes
```

## Additional configs that I failed to automate

### Raycast

Go to settings->advanced and import the settings saved on `~/raycast`
