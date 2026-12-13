# AGENTS.md

## Repo
Public dotfiles managed with GNU Stow. Remote: `git@github.com:nils-trubkin/dot-pub.git`

## Commands
- `stow .` — deploy all dotfiles to `$HOME` (run from repo root)
- `stow -D .` — remove deployed symlinks
- `stow -n .` — dry run; prints conflicts/warnings without changing anything
- Every top-level path in the repo is stowed into `$HOME` as-is (`.zshrc` → `~/.zshrc`).
- `.stow-local-ignore` excludes `README*`, `AGENTS*`, `install.sh`, `check.sh`, `stylua.toml`, `LICENSE*`, `.github` from stowing — their absence in `~` is expected, not a bug.
- `install.sh` bootstraps fresh machines (packages, Nerd Font, oh-my-posh, TPM, lazy.nvim sync, stow); flags: `--yes` (non-interactive), `--stow-only` (redeploy only), `--remove` (stow -D). Idempotent; not needed for editing dotfiles.
- `./check.sh` — lint: shellcheck on `install.sh`/`check.sh`, `stylua --check .config`. Run before committing; the same script runs in CI (`.github/workflows/lint.yml`) on pushes to `main` and PRs.

## Structure
- `.zshrc` — shell config; **zinit** (not oh-my-zsh) for plugins, self-installs on first load
- `.zsh/` — custom catppuccin syntax-highlighting theme sourced by `.zshrc`
- `.tmux.conf` — tmux config; TPM manages plugins
- `.config/nvim/` — Neovim; **lazy.nvim**, one plugin per file under `lua/plugins/`
- `.config/ohmyposh/` — Oh My Posh themes
- `.config/kitty/` — kitty terminal config (`kitty.conf` includes `mocha.conf`)
- `.config/hypr/hyprland.lua` — Hyprland config in **Lua** (not the classic `hyprland.conf` format); uses the `hl.*` API per https://wiki.hypr.land

## Neovim
- `require("lazy").setup("plugins")` imports `lua/plugins/*.lua`; each file **returns a lazy.nvim spec table** (`return { "repo/name", ... }`), not a module with `M.setup()`.
- `init.lua` disables netrw (nvim-tree replaces it) and all language providers (node/perl/python3/ruby) — avoid plugins that require a provider. Leader is `<Space>`.
- `lazy-lock.json` is gitignored (per-machine); don't commit it. Manage plugins with `:Lazy` / `:Lazy sync`.
- Lua files are formatted with StyLua (`stylua.toml`: 4-space indent, 120 cols); run `stylua .config` after editing Lua.

## Tmux
- Prefix is `C-s` (not `C-b`). Reload config: `prefix + r`. TPM plugins: `prefix + I` (TPM itself is cloned by `install.sh`).
- Status bar reads options (`@opencode-state`, `@*_text` metrics) fed by `~/.config/tmux/metrics-sampler.sh`, which is **machine-local and not in this repo**; segments self-hide when the options are empty, so don't "fix" missing scripts by adding them here.

## Zsh
- `.zshrc` sources `~/.zshrc.local` (untracked) for secrets — never commit secrets into this repo.
- Plugins: syntax-highlighting, autosuggestions, completions, vi-mode. Prompt: `oh-my-posh init zsh --config ~/.config/ohmyposh/pure.omp.json` (that's the active theme; `base.toml` is unused).