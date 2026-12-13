#!/usr/bin/env bash
#
# dot-pub installer
# Installs dependencies and deploys dotfiles via stow.
# Supports Debian/Ubuntu and derivatives, Arch and derivatives, and Fedora.
#
# Usage:
#   ./install.sh              interactive full install
#   ./install.sh --yes        non-interactive; skips optional downloads
#   ./install.sh --stow-only  skip packages; only (re)deploy dotfiles via stow
#   ./install.sh --remove     unlink all dotfiles from $HOME (stow -D)

set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'
[[ -t 1 ]] || { RED=''; GREEN=''; YELLOW=''; BLUE=''; NC=''; }

dotpub_dir=$(cd "$(dirname "$0")" && pwd)

msg()  { echo -e "${BLUE}[dot-pub]${NC} $*"; }
ok()   { echo -e "${GREEN}[✓]${NC}   $*"; }
warn() { echo -e "${YELLOW}[!]${NC}   $*"; }
err()  { echo -e "${RED}[✗]${NC}   $*" >&2; exit 1; }

usage() {
    sed -n '4,11p' "$0" | sed 's/^# \{0,1\}//'
}

# ───────────────────────────────────────────────────
#  Flags
# ───────────────────────────────────────────────────

ASSUME_YES=0
STOW_ONLY=0
REMOVE=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        -y|--yes)      ASSUME_YES=1 ;;
        --stow-only)   STOW_ONLY=1 ;;
        --remove)      REMOVE=1 ;;
        -h|--help)     usage; exit 0 ;;
        *)             err "Unknown option: $1 (see --help)" ;;
    esac
    shift
done

# Ask yes/no; with --yes, always answer no (safe default for automation).
confirm() {
    if [[ $ASSUME_YES -eq 1 ]]; then
        return 1
    fi
    local reply
    read -rp "$1 [y/N]: " reply || return 1
    [[ $reply =~ ^[Yy]([Ee][Ss])?$ ]]
}

# ───────────────────────────────────────────────────
#  Pre-flight
# ───────────────────────────────────────────────────

if [[ ! -f /etc/os-release ]]; then
    err "Unsupported OS."
fi

# shellcheck source=/dev/null
distro=$(. /etc/os-release && echo "$ID")
# shellcheck source=/dev/null
id_like=$(. /etc/os-release && echo "${ID_LIKE:-}")

# Root needs no sudo; non-root does.
SUDO=()
[[ $EUID -ne 0 ]] && SUDO=(sudo)

# Match on ID and ID_LIKE so derivatives (Mint, Pop!_OS, EndeavourOS, ...) work.
case " $distro $id_like " in
    *" ubuntu "*|*" debian "*)
        PKG_MGR="apt"
        PKG_INSTALL=("${SUDO[@]}" apt install -y)
        PKG_UPDATE=("${SUDO[@]}" apt update)
        ;;
    *" arch "*)
        PKG_MGR="pacman"
        PKG_INSTALL=("${SUDO[@]}" pacman -S --needed --noconfirm)
        # -Sy alone risks partial upgrades; do a full sync+upgrade instead.
        PKG_UPDATE=("${SUDO[@]}" pacman -Syu)
        ;;
    *" fedora "*)
        PKG_MGR="dnf"
        PKG_INSTALL=("${SUDO[@]}" dnf install -y)
        PKG_UPDATE=("${SUDO[@]}" dnf makecache)
        ;;
    *)
        err "Unsupported distribution: $distro (ID_LIKE: ${id_like:-none})"
        ;;
esac

msg "Detected OS: $(uname -s), Distribution: $distro, Package manager: $PKG_MGR"

if [[ ! -d "$dotpub_dir/.git" ]]; then
    err "This script must be run from inside a .dot-pub clone."
fi

# Everything below (stow in particular) assumes the repo as CWD.
cd "$dotpub_dir"

# ───────────────────────────────────────────────────
#  Uninstall mode
# ───────────────────────────────────────────────────

if [[ $REMOVE -eq 1 ]]; then
    stow -D .
    ok "Dotfiles unlinked from \$HOME"
    msg "Manual cleanup if desired:"
    msg "  rm -rf $dotpub_dir          # remove this clone"
    msg "  rm -f \$HOME/.local/bin/oh-my-posh"
    exit 0
fi

mkdir -p "$HOME/.local/bin"

# ───────────────────────────────────────────────────
#  Helper: Install package if missing
# ───────────────────────────────────────────────────

pkg_install_if_missing() {
    local command="$1"
    local package="$2"

    if command -v "$command" &>/dev/null; then
        ok "$command is already installed"
        return 0
    fi

    msg "Installing $package..."
    "${PKG_INSTALL[@]}" "$package" || { warn "Failed to install $package"; return 1; }
    ok "$package installed"
}

# ───────────────────────────────────────────────────
#  Phases 1–3: packages, fonts, oh-my-posh
# ───────────────────────────────────────────────────

install_packages() {
    msg "Updating package repositories..."
    "${PKG_UPDATE[@]}" || warn "Package metadata update failed; continuing"

    msg ""
    msg "───────────────────────────────────────────────────"
    msg "PHASE 1: Required packages"
    msg "───────────────────────────────────────────────────"

    pkg_install_if_missing stow stow
    pkg_install_if_missing tmux tmux
    pkg_install_if_missing zsh zsh
    pkg_install_if_missing eza eza
    pkg_install_if_missing git git
    pkg_install_if_missing curl curl
    pkg_install_if_missing rg ripgrep
    pkg_install_if_missing unzip unzip

    # fd ships as 'fdfind' on Debian/Ubuntu/Fedora; provide an 'fd' shim.
    case "$PKG_MGR" in
        apt|dnf) pkg_install_if_missing fdfind fd-find ;;
        pacman)  pkg_install_if_missing fd fd ;;
    esac
    if ! command -v fd &>/dev/null && command -v fdfind &>/dev/null; then
        ln -sf "$(command -v fdfind)" "$HOME/.local/bin/fd"
        ok "fd shim created (fdfind → fd)"
    fi

    pkg_install_if_missing luarocks luarocks

    if command -v snap &>/dev/null; then
        if ! command -v nvim &>/dev/null; then
            msg "Installing neovim via Snap..."
            "${SUDO[@]}" snap install nvim || warn "Snap neovim install failed"
        else
            ok "nvim is already installed"
        fi
    else
        pkg_install_if_missing nvim neovim
    fi

    # jsregexp (Lua regex module used by some Neovim plugins)
    if ! grep -q jsregexp <<<"$(luarocks list 2>/dev/null)"; then
        msg "Installing jsregexp via LuaRocks..."
        "${SUDO[@]}" luarocks install jsregexp \
            || warn "jsregexp install failed; install it manually if a plugin needs it"
    else
        ok "jsregexp is already installed"
    fi

    # ───────────────────────────────────────────────
    msg ""
    msg "───────────────────────────────────────────────────"
    msg "PHASE 2: FiraCode Nerd Font (required by kitty/tmux configs)"
    msg "───────────────────────────────────────────────────"

    if command -v fc-list &>/dev/null && grep -Eiq 'fira ?code.*(nerd|nf)' <<<"$(fc-list 2>/dev/null)"; then
        ok "FiraCode Nerd Font is already installed"
    else
        msg "Downloading FiraCode Nerd Font..."
        local tmp
        tmp=$(mktemp -d)
        if curl -fsSL -o "$tmp/FiraCode.zip" \
            https://github.com/ryanoasis/nerd-fonts/releases/latest/download/FiraCode.zip; then
            mkdir -p "$HOME/.local/share/fonts/FiraCode"
            unzip -q -o "$tmp/FiraCode.zip" -d "$HOME/.local/share/fonts/FiraCode"
            if command -v fc-cache &>/dev/null; then
                fc-cache -f "$HOME/.local/share/fonts" >/dev/null 2>&1 || true
            fi
            ok "FiraCode Nerd Font installed to ~/.local/share/fonts"
        else
            warn "Font download failed; icons may not render until installed manually"
        fi
        rm -rf "$tmp"
    fi

    # ───────────────────────────────────────────────
    msg ""
    msg "───────────────────────────────────────────────────"
    msg "PHASE 3: oh-my-posh"
    msg "───────────────────────────────────────────────────"

    if command -v oh-my-posh &>/dev/null; then
        ok "oh-my-posh is already installed"
    else
        msg "Installing oh-my-posh via official installer..."
        curl -fsSL https://ohmyposh.dev/install.sh | bash -s -- -d "$HOME/.local/bin" \
            || warn "oh-my-posh install failed; see https://ohmyposh.dev/docs/installation"
    fi
}

# ───────────────────────────────────────────────────
#  Phase 4: Optional tools
# ───────────────────────────────────────────────────

install_optional_tools() {
    msg ""
    msg "───────────────────────────────────────────────────"
    msg "PHASE 4: Optional tools"
    msg "───────────────────────────────────────────────────"

    if confirm "Download 'repo' (Android/AOSP repo tool) to ~/.local/bin?"; then
        if curl -fsSL https://storage.googleapis.com/git-repo-downloads/repo \
            -o "$HOME/.local/bin/repo"; then
            chmod +x "$HOME/.local/bin/repo"
            ok "repo downloaded"
        else
            warn "repo download failed"
        fi
    else
        warn "Skipping repo."
    fi

    # Define optional repositories here
    local -a ALL_REPOS=(
        # "https://github.com/some/project.git"
    )

    if [[ ${#ALL_REPOS[@]} -gt 0 ]]; then
        if confirm "Clone ${#ALL_REPOS[@]} repo(s) into ~/.local/bin?"; then
            local repo name
            for repo in "${ALL_REPOS[@]}"; do
                name=$(basename "$repo" .git)

                if [[ -e "$HOME/.local/bin/$name" ]]; then
                    warn "$name already exists"
                    continue
                fi

                msg "Cloning $repo..."
                git clone --depth=1 "$repo" "$HOME/.local/bin/$name" \
                    || warn "Clone failed for $name"
            done
        else
            warn "Skipping extra repos."
        fi
    else
        warn "No extra repos defined."
    fi
}

# ───────────────────────────────────────────────────
#  Phase 5: Symlink dotfiles with stow
# ───────────────────────────────────────────────────

stow_dotfiles() {
    msg ""
    msg "───────────────────────────────────────────────────"
    msg "PHASE 5: Symlinking dotfiles with stow"
    msg "───────────────────────────────────────────────────"

    # Dry run first: on conflicts stow exits non-zero and lists the
    # offending files, which `stow .` would then abort on mid-install.
    # (On success stow 2.4.x prints a harmless "simulation mode" notice,
    # so only the failure output is shown.)
    local dry_run
    if ! dry_run=$(stow -n . 2>&1); then
        err "Stow dry run reports conflicts:\n$dry_run\nMove or remove the conflicting files and re-run."
    fi

    stow .
    ok "Dotfiles symlinked"
}

# Recursively verify a repo-relative path is deployed under the stow
# target. A path counts as deployed when it is a symlink, or — when the
# target exists as a real directory (e.g. ~/.config on Fedora, full of
# system app configs) — when stow linked the repo's contents inside it.
check_deployed() {
    local rel="$1"
    local target="$deploy_dir/$rel"

    if [[ -L "$target" ]]; then
        ok "$rel is deployed"
        return 0
    fi

    if [[ -d "$dotpub_dir/$rel" && -d "$target" ]]; then
        local child bad=0
        for child in "$dotpub_dir/$rel"/*; do
            [[ -e "$child" ]] || continue
            check_deployed "$rel/${child##*/}" || bad=1
        done
        return $bad
    fi

    warn "$rel is not deployed under $deploy_dir — stow may have skipped it"
    return 1
}

verify_stow() {
    deploy_dir=$(dirname "$dotpub_dir")
    local missing=0
    local entry base

    # Mirror .stow-local-ignore: everything in the repo except these is
    # expected to be deployed into $HOME by stow.
    shopt -s nullglob dotglob
    for entry in "$dotpub_dir"/*; do
        base=${entry##*/}
        case "$base" in
            .git | .github | .gitignore | .stow-local-ignore | .gitmodules) continue ;;
            README* | AGENTS* | LICENSE* | COPYING) continue ;;
            install.sh | check.sh | stylua.toml) continue ;;
        esac
        check_deployed "$base" || missing=1
    done
    shopt -u nullglob dotglob

    case ":$PATH:" in
        *":$HOME/.local/bin:"*) ;;
        *) warn "\$HOME/.local/bin is not on PATH in this shell (a new zsh login will fix it)" ;;
    esac
    return $missing
}

# ───────────────────────────────────────────────────
#  Phase 6: TPM + tmux plugins
# ───────────────────────────────────────────────────

install_tpm() {
    msg ""
    msg "───────────────────────────────────────────────────"
    msg "PHASE 6: Installing TPM (Tmux Plugin Manager)"
    msg "───────────────────────────────────────────────────"

    if [[ -d "$HOME/.tmux/plugins/tpm" ]]; then
        ok "TPM is already installed"
    else
        msg "Cloning TPM..."
        git clone --depth=1 https://github.com/tmux-plugins/tpm "$HOME/.tmux/plugins/tpm" \
            || { warn "TPM clone failed"; return 0; }
        ok "TPM installed"
    fi

    # TPM ships a CLI installer, so plugins don't need interactive prefix + I.
    if [[ -x "$HOME/.tmux/plugins/tpm/bin/install_plugins" ]]; then
        msg "Installing tmux plugins..."
        "$HOME/.tmux/plugins/tpm/bin/install_plugins" \
            || warn "tmux plugin install failed; run prefix + I inside tmux"
    fi
}

# ───────────────────────────────────────────────────
#  Phase 7: Neovim plugins
# ───────────────────────────────────────────────────

install_nvim_plugins() {
    msg ""
    msg "───────────────────────────────────────────────────"
    msg "PHASE 7: Syncing Neovim plugins (lazy.nvim)"
    msg "───────────────────────────────────────────────────"

    if nvim --headless "+Lazy! sync" +qa; then
        ok "Neovim plugins synced"
    else
        warn "Neovim plugin sync failed; run :Lazy sync inside nvim"
    fi
}

# ───────────────────────────────────────────────────
#  Run
# ───────────────────────────────────────────────────

if [[ $STOW_ONLY -eq 0 ]]; then
    install_packages
    install_optional_tools
fi

stow_dotfiles
verify_stow || true

if [[ $STOW_ONLY -eq 0 ]]; then
    install_tpm
    install_nvim_plugins
fi

msg ""
msg "══════════════════════════════════════════════════════="
msg "Setup complete!"
msg "══════════════════════════════════════════════════════="
msg ""
if [[ $STOW_ONLY -eq 0 ]]; then
    msg "📦 Installed by this script:"
    msg "  stow, tmux, zsh, git, curl, ripgrep, fd, eza, unzip,"
    msg "  luarocks (+jsregexp), neovim, oh-my-posh,"
    msg "  FiraCode Nerd Font, TPM (+ tmux plugins), lazy.nvim plugins"
    msg ""
fi
msg "🏠 Dotfiles managed by stow from $dotpub_dir"
msg ""
if [[ $STOW_ONLY -eq 0 ]]; then
    msg "⚙️ NEXT STEPS:"
    if [[ "${SHELL:-}" != *zsh ]]; then
        msg "  - Switch shell: chsh -s \"$(command -v zsh)\""
    fi
    msg "  - Open a new terminal (or: exec zsh) to pick up .zshrc and PATH"
    msg "  - Set 'FiraCode Nerd Font' as your terminal font (kitty already does)"
    msg ""
fi
msg "🧪 Repo checks: ./check.sh (shellcheck + stylua)"