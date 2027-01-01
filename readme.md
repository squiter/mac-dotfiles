# Squiter's OSX dotfiles

Just clone this repo, move yourself to it and run:

```
./setup.sh
```

## OMP

The Brewfile installs OMP through the
[official Homebrew formula](https://omp.sh/docs/install), `can1357/tap/omp`.
It is managed by `brew bundle`, including through `update-dotfiles`.

Setup (and `update-dotfiles` / `update-dotfiles omp`) checks `omp --version`
and idempotently ensures all OMP pieces are configured:

1. `sync_omp_config` — merges `omp-models.yml`, `omp-config.yml`, and (on
   personal Macs) `omp-config.personal.yml` into `~/.omp/agent/`
2. `sync_omp_plugins` — restores the pinned plugins from `omp-plugins/`
3. `setup-omp-memory-dream` — when `omp-extensions` is cloned on the machine,
   ensures `omp-memory` + its skills directory are registered in `config.yml`,
   initializes `~/workspace/agent-memory` (with `commit.gpgsign=false`), and
   installs/loads the 04:00 dream + 13:00 catchup macOS LaunchAgents

Provider credentials (`~/.secrets.fish`) and private context remain local to
each Mac.

`sync_omp_config` merges two portable files into `~/.omp/agent/` without
clobbering machine-local entries (creating a timestamped backup on change):

- `omp-models.yml` -> `~/.omp/agent/models.yml` (OpenRouter credential lookup;
  existing routing, model overrides, and other providers are preserved)
- `omp-config.yml` -> `~/.omp/agent/config.yml` (portable UI/behavior defaults
  such as `symbolPreset: nerd`, `hideThinkingBlock`, `defaultThinkingLevel`,
  `memory.backend`, `dev.autoqaConsent`, and `statusLine`; machine-local
  `extensions`, `skills`, `modelRoles`, `task`, and `retry` are preserved)
- `omp-config.personal.yml` -> merged into `~/.omp/agent/config.yml` on
  personal Macs only (skipped on the Decade laptop) to default to cost-effective
  OpenRouter open-weight models (`kimi-k3.1-pro` main + `deepseek-v4.1-flash`
  for `smol`/`scout`/`sonic`)

The shared lookup reads the OpenRouter API key from local `~/.secrets.fish`,
even without an interactive shell. Provision that
private file on each Mac with `OPENROUTER_API_KEY`; its contents are never
stored in this repository. Run `sync_omp_config` after changing `omp-models.yml`.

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

On personal Macs, `./setup.sh`, `update-dotfiles` and `update-dotfiles omp`
check agent access and warn without blocking the rest of setup. The Decade
laptop skips this check. Signing in to the regular CLI is not enough: each Mac
needs its own service account token in the login Keychain.

Run `update-dotfiles op-agentes` for a standalone check. It returns a nonzero
status if the wrapper cannot authenticate or the visible vaults aren't exactly
`Agentes`. It checks vault visibility, not individual item permissions.
If the token is missing, follow the printed steps. Run the **whole pipeline**
so the token goes straight into the Keychain, then repeat the check.

The check never creates an account or replaces a token. If a token already
exists, check connectivity and the service account on 1Password.com before
rotating it. One account per Mac lets you revoke a single machine.

## Additional configs that I failed to automate

### Raycast

Go to settings->advanced and import the settings saved on `~/raycast`
