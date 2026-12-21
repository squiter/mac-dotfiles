# GitHub pull requests

- Always assign every new pull request created on the user's behalf to `@squiter` (Brunno dos Santos). Use `gh pr create --assignee squiter` or the equivalent API, and verify the assignment after creation.
- When adding the user as an assignee to existing pull requests, preserve any other assignees unless explicitly asked to replace them.

# Git worktrees

- Place new git worktrees for repos under `~/dev/<bucket>/<repo>` at `~/dev/worktrees/<bucket>/<repo>/<slug>` (and `~/dev/worktrees/other/<repo>/<slug>` for repos outside `~/dev/`). Never create worktrees as sibling directories under `~/dev/<bucket>/` or inside `.worktrees/` within the repository.
- Keep main checkouts under `~/dev/<bucket>/<repo>` clean so project pickers, repo sync scripts, and OMP sessions keyed by the main repo `cwd` stay uncluttered.

# Dotfiles configuration

- When configuring the user's shell, keyboard, window manager, terminal, or similar developer tools, persist the configuration in `~/dev/code/mac-dotfiles` where appropriate and run relevant checks. Wait for the user to test the behavior and explicitly approve committing and pushing; automated validation alone is not permission to publish. Do not stop at machine-local changes once publication is approved. Preserve device- and machine-specific guards, keep secrets out of Git, and leave unrelated changes out of the commit.

# Saving guidance and memories

- Classify new guidance before saving it: portable preferences belong in the shared guidance files; company-specific details, private facts, and machine-specific paths belong in local-only guidance or the appropriate private project.
- Keep generated memories, session history, credentials, and private guidance out of shared dotfiles. Promote only deliberately reviewed, sanitized lessons into portable rules; do not automatically copy memory stores or company material into Git.
- When asked to update guidance, edit the owning file rather than expanding the import-only `AGENTS.md`. Preserve the boundary between shared files and local-only files.
