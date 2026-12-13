
#!/usr/bin/env bash
#
# dot-pub installer
# Installs required dependencies, optional tools, and sets up dotfiles via stow.
# Supports Debian/Ubuntu, Arch, Fedora and macOS (future support).
#

set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

dotpub_dir=$(cd "$(dirname "$0")" && pwd)

msg()  { echo -e "${BLUE}[dot-pub]${NC} $*"; }
ok()   { echo -e "${GREEN}[✓]${NC}   $*"; }
warn() { echo -e "${YELLOW}[!]${NC}   $*"; }
err()  { echo -e "${RED}[✗]${NC}   $*"; exit 1; }

# ───────────────────────────────────────────────────
#  0. Pre-flight
# ───────────────────────────────────────────────────

if [[ ! -f /etc/os-release ]]; then
    err "Unsupported OS."
fi

distro=$(. /etc/os-release && echo "$ID")

case "$distro" in
    ubuntu|debian|linuxmint|pop)
        PKG_MGR="apt"
        PKG_INSTALL=(sudo apt install -y)
        PKG_UPDATE=(sudo apt update)
        ;;
    arch|endeavouros|manjaro)
        PKG_MGR="pacman"
        PKG_INSTALL=(sudo pacman -S --needed --noconfirm)
        PKG_UPDATE=(sudo pacman -Sy)
        ;;
    fedora)
        PKG_MGR="dnf"
        PKG_INSTALL=(sudo dnf install -y)
        PKG_UPDATE=(sudo dnf makecache)
        ;;
    *)
        err "Unsupported distribution: $distro"
        ;;
esac

msg "Detected OS: $(uname -s), Distribution: $distro, Package manager: $PKG_MGR"

if [[ ! -d "$dotpub_dir/.git" ]]; then
    err "This script must be run from inside a .dot-pub clone."
fi

mkdir -p "$HOME/.local/bin"

# Update package metadata once
msg "Updating package repositories..."
"${PKG_UPDATE[@]}"
ok "Package repositories updated"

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
    "${PKG_INSTALL[@]}" "$package"
    ok "$package installed"
}

snap_install_if_missing() {
    local pkg="$1"

    if command -v "$pkg" &>/dev/null; then
        ok "$pkg is already installed"
        return 0
    fi

    if ! command -v snap &>/dev/null; then
        warn "Snap is unavailable. Skipping $pkg."
        return 0
    fi

    msg "Installing $pkg via Snap..."
    sudo snap install "$pkg"
    ok "$pkg installed"
}

# ───────────────────────────────────────────────────
#  1. Required packages
# ───────────────────────────────────────────────────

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

# fd has different executable names on Debian and Fedora
case "$PKG_MGR" in
    apt)
        pkg_install_if_missing fdfind fd-find
        ;;
    pacman)
        pkg_install_if_missing fd fd
        ;;
    dnf)
        pkg_install_if_missing fdfind fd-find
        ;;
esac

pkg_install_if_missing luarocks luarocks

if command -v snap &>/dev/null; then
    snap_install_if_missing nvim
else
    pkg_install_if_missing nvim neovim
fi

# LuaRocks
if ! luarocks list 2>/dev/null | grep -q jsregexp; then
    msg "Installing jsregexp via LuaRocks..."
    sudo luarocks install jsregexp
    ok "jsregexp installed"
else
    ok "jsregexp is already installed"
fi

# oh-my-posh
if ! command -v oh-my-posh &>/dev/null; then
    msg "Installing oh-my-posh via official installer..."
    curl -fsSL https://ohmyposh.dev/install.sh | bash -s
    ok "oh-my-posh installed"
else
    ok "oh-my-posh is already installed"
fi

# ───────────────────────────────────────────────────
#  2. Node.js
# ───────────────────────────────────────────────────

msg ""
msg "───────────────────────────────────────────────────"
msg "PHASE 2: Node.js"
msg "───────────────────────────────────────────────────"

if ! command -v node &>/dev/null; then
    msg "Node.js not found — installing..."

    case "$PKG_MGR" in
        apt)
            curl -fsSL https://deb.nodesource.com/setup_26.x | sudo -E bash -
            sudo apt install -y nodejs
            ;;
        pacman)
            sudo pacman -S --needed --noconfirm nodejs npm
            ;;
        dnf)
            sudo dnf install -y nodejs npm
            ;;
    esac

    if command -v node &>/dev/null; then
        ok "Node.js installed $(node --version)"
    else
        warn "Node.js installation may have failed."
    fi
else
    ok "Node.js already installed: $(node --version)"
fi

# ───────────────────────────────────────────────────
#  3. Optional: repo tool
# ───────────────────────────────────────────────────

read -rp "Download 'repo'? [y/N]: " -n 1 -r
echo

if [[ $REPLY =~ ^[Yy]$ ]]; then
    curl -fsSL https://storage.googleapis.com/git-repo-downloads/repo \
        -o "$HOME/.local/bin/repo"
    chmod +x "$HOME/.local/bin/repo"
    ok "repo downloaded"
else
    warn "Skipping repo."
fi

# Define optional repositories here
ALL_REPOS=(
    # "https://github.com/some/project.git"
)

# ───────────────────────────────────────────────────
#  4. Extra repos/binaries
# ───────────────────────────────────────────────────

msg ""
msg "───────────────────────────────────────────────────"
msg "PHASE 3: Extra repos/binaries (optional)"
msg "───────────────────────────────────────────────────"

if [[ ${#ALL_REPOS[@]} -gt 0 ]]; then
    read -rp "Download ${#ALL_REPOS[@]} repo(s) to ~/.local/bin? [y/N]: " -n 1 -r
    echo

    if [[ $REPLY =~ ^[Yy]$ ]]; then
        for repo in "${ALL_REPOS[@]}"; do
            name=$(basename "$repo" .git)

            if [[ -d "$HOME/.local/bin/$name" ]]; then
                warn "$name already exists"
                continue
            fi

            msg "Cloning $repo..."
            git clone --depth=1 "$repo" "$HOME/.local/bin/$name"
            ok "$name downloaded"
        done
    else
        warn "Skipping extra repos."
    fi
else
    warn "No extra repos defined."
fi

# ───────────────────────────────────────────────────
#  5. Symlink dotfiles with stow
# ───────────────────────────────────────────────────

msg ""
msg "───────────────────────────────────────────────────"
msg "PHASE 4: Symlinking dotfiles with stow"
msg "───────────────────────────────────────────────────"

stow -n . 2>&1 | grep -i warn || true
stow .
ok "Dotfiles symlinked"

# ───────────────────────────────────────────────────
#  6. TPM (Tmux Plugin Manager)
# ───────────────────────────────────────────────────

msg ""
msg "───────────────────────────────────────────────────"
msg "PHASE 5: Installing TPM (Tmux Plugin Manager)"
msg "───────────────────────────────────────────────────"

if [[ -d "$HOME/.tmux/plugins/tpm" ]]; then
    ok "TPM is already installed"
else
    msg "Cloning TPM..."
    git clone https://github.com/tmux-plugins/tpm "$HOME/.tmux/plugins/tpm"
    ok "TPM installed"
fi

# ───────────────────────────────────────────────────
#  7. Complete
# ───────────────────────────────────────────────────

msg ""
msg "══════════════════════════════════════════════════════="
msg "Setup complete!"
msg "══════════════════════════════════════════════════════="
msg ""
msg "📦 Installed:"
msg "  Required: zsh, neovim, eza, stow, tmux, git, ripgrep"
msg "  Node.js: $(node --version 2>/dev/null || echo 'skipped')"
msg ""
msg "🏠 Dotfiles managed by stow."
msg ""
msg "⚙️ NEXT STEPS:"
msg "  - Switch shell: chsh -s $(command -v zsh)"
msg "  - Start nvim:   nvim"
msg "  - Install plugins: nvim +LazySync"
msg "  - tmux plugins: start tmux, then Prefix + I (C-s I)"
msg ""
msg "📁 PATH: ~/.local/bin"

