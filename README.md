# dot-pub
publicly available dotfiles for my personal use

[![lint](https://github.com/nils-trubkin/dot-pub/actions/workflows/lint.yml/badge.svg)](https://github.com/nils-trubkin/dot-pub/actions/workflows/lint.yml)

## Requirements
Installed automatically by `./install.sh` on Debian/Ubuntu, Arch, and Fedora (and derivatives):
- [GNU Stow](https://www.gnu.org/software/stow/)
- [Tmux](https://tmux.github.io/) (+ [TPM](https://github.com/tmux-plugins/tpm), installed by the script)
- [Git](https://git-scm.com/)
- [Curl](https://curl.se/)
- [Zsh](https://www.zsh.org/)
- [Oh My Posh](https://ohmyposh.dev/)
- [Neovim](https://neovim.io/) (+ [lazy.nvim](https://github.com/folke/lazy.nvim), synced by the script)
- [LuaRocks](https://luarocks.org/) (+ `jsregexp`)
- [ripgrep](https://github.com/BurntSushi/ripgrep), [fd](https://github.com/sharkdp/fd), [eza](https://github.com/eza-community/eza)
- [unzip](https://infozip.sourceforge.net/UnZip.html)
- [FiraCode Nerd Font](https://www.nerdfonts.com/) (installed to `~/.local/share/fonts` by the script; kitty config requires it)

## Automated Installation
```bash
git clone git@github.com:nils-trubkin/dot-pub.git ~/.dot-pub
cd ~/.dot-pub
./install.sh
```

Flags:
| Flag | Effect |
| --- | --- |
| `--yes`, `-y` | non-interactive; skips optional downloads (repo tool, extra clones) |
| `--stow-only` | skip packages; only (re)deploy dotfiles via stow |
| `--remove` | unlink all dotfiles from `$HOME` (`stow -D`) |
| `--help`, `-h` | show usage |

The script is idempotent — re-run it any time to update plugins or redeploy dotfiles.

## Manual Installation
### Install requirements (example for Ubuntu)
```bash
sudo apt install stow tmux git curl zsh neovim ripgrep fd-find eza unzip luarocks
```
On Debian/Ubuntu/Fedora `fd` ships as `fdfind`; symlink it if needed:
```bash
ln -sf "$(command -v fdfind)" ~/.local/bin/fd
```

### Install Oh My Posh
```bash
curl -s https://ohmyposh.dev/install.sh | bash -s -- -d ~/.local/bin
```

### Install a Nerd Font
```bash
mkdir -p ~/.local/share/fonts
curl -fsSL -o /tmp/FiraCode.zip https://github.com/ryanoasis/nerd-fonts/releases/latest/download/FiraCode.zip
unzip -o /tmp/FiraCode.zip -d ~/.local/share/fonts/FiraCode
fc-cache -f ~/.local/share/fonts
```

### Install TPM (tmux plugins)
```bash
git clone --depth=1 https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm
~/.tmux/plugins/tpm/bin/install_plugins
```

### Clone and install dotfiles
```bash
git clone git@github.com:nils-trubkin/dot-pub.git ~/.dot-pub
cd ~/.dot-pub
stow .
```

## Uninstallation
```bash
cd ~/.dot-pub
./install.sh --remove    # or: stow -D .
rm -rf ~/.dot-pub
```
Remove Oh My Posh:
```bash
rm -f ~/.local/bin/oh-my-posh
```

## Development
Lint shell and Lua files before committing:
```bash
./check.sh    # shellcheck on *.sh, stylua --check on .config/
```
Lua formatting is governed by `stylua.toml` (4-space indent); run `stylua .config` to reformat.

The same checks run in CI (GitHub Actions `lint` workflow) on pushes to `main` and pull requests.

## License
Feel free to use and modify these dotfiles as you see fit. No warranty is provided.

## Author
Nils Trubkin