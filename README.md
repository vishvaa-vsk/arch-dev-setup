# Arch Dev Setup

An idempotent development-machine installer for current Arch Linux and CachyOS
installations.

## Install

### Quick Start (Bare Arch Terminal)

Run this single command on a fresh Arch / CachyOS install (installs `git`/`curl`
if missing, clones the repo, fetches the latest release TUI binary, and launches it):

```bash
curl -fsSL https://raw.githubusercontent.com/vishvaa-vsk/arch-dev-setup/main/install.sh | bash
```

### Interactive TUI (Local)

Build and launch the lightweight Go TUI (zero external Go dependencies):

```bash
cd ~/arch-dev-setup
go build -C tui -ldflags="-s -w" -o ../arch-setup .
./arch-setup
```

Or run the full script directly as your normal user:

```bash
cd ~/arch-dev-setup
./setup.sh
```

The script performs a full system upgrade, installs repository and AUR packages,
enables Docker, PostgreSQL, and Redis, initializes PostgreSQL when necessary,
and installs the latest Node.js release through NVM. Node.js is added to Fish's
PATH through `~/.config/fish/conf.d/nvm.fish`. If neither `yay` nor `paru` is
installed, the script asks which one to use, then clones its AUR repository,
builds it with `makepkg`, and installs it before processing other AUR packages.

## Package Sources

Official repositories:

- Python, `uv`, Go, Zed IDE, Ghostty, GitHub CLI, Hyprland, `quickshell`,
  Plymouth, DKMS, and `base-devel`

AUR / CachyOS:

- [Antigravity IDE](https://aur.archlinux.org/antigravity-ide.git) + Antigravity CLI (`agy`)
- [Brave Browser](https://aur.archlinux.org/packages/brave-bin) (configured as
  default browser + global Chrome paths for Antigravity IDE)
- [ZapFast](https://aur.archlinux.org/packages/zapfast-bin) (WhatsApp client)
- Optional: [Visual Studio Code](https://aur.archlinux.org/packages/visual-studio-code-bin)

On CachyOS, packages such as Brave may come from a configured CachyOS
repository instead of being built from AUR.

## Notes

- Run this only on Arch Linux or an Arch-based distribution.
- Do not run it as root. It uses `sudo` where required.
- An installed `yay` or `paru` is reused automatically. When neither is
  installed, select one when prompted.
- The script uses actual Redis, not Valkey. Redis supplies both `redis-server`
  and `redis-cli`. If Valkey is installed, the script removes it before
  installing Redis.
- Log out and back in after installation so Docker group membership takes
  effect.
- NVM is initialized in both `~/.bashrc` and `~/.zshrc`. Fish dynamically adds
  NVM's default Node.js version to PATH through its `conf.d` directory. Use Bash
  or Zsh for NVM management commands because upstream NVM does not support Fish.
- Re-running the script upgrades the system and skips packages already
  installed.
- The TTY autologin setup starts Hyprland on tty1/tty2 (`~/.config/fish/conf.d/hyprland-autostart.fish`
  -> `~/.config/hypr/scripts/hyprland-tty.fish`), locks immediately with the Quickshell
  macOS-style lockscreen (`~/.config/quickshell/maclock/`), and enables `dms.service`.

## Backed-up Customizations

- **Bluetooth driver fix** (`system/bluetooth/`): Patched `btusb` DKMS module
  (`btusb-patched-1.0`) and `/etc/modprobe.d/bluetooth-usb.conf`. Can also be
  applied standalone anytime via `./system/bluetooth/install-btusb-fix.sh`.
- **Dux Shell (`dux-shell` / `dms`)**: Settings, monitor layout, plugins, and
  `zen.css` under `dotfiles/.config/dms/`.
- **Hyprland & Quickshell Lockscreen (`maclock`)**: `hyprland.conf`, `hyprland.lua`,
  DMS-generated binds/colors/layout/windowrules (`dotfiles/.config/hypr/dms/`),
  helper scripts (`dotfiles/.config/hypr/scripts/maclock.sh`), Quickshell lockscreen
  (`dotfiles/.config/quickshell/maclock/`), `maclock-wallpaper` CLI (`dotfiles/.local/bin/maclock-wallpaper`),
  and SF Pro fonts (`dotfiles/.local/share/fonts/SF-Pro/`).
- **Plymouth theme**: `system/plymouth/spiderman-plymouth.tar.gz` and
  `system/plymouth/plymouthd.conf`.
- **rEFInd dual-boot (`system/refind/configure-refind.sh`)**: Enables Windows
  Boot Manager scanning and sets empty `showtools` to hide extra tool buttons
  in `refind.conf`.
- **Packet Quick Share (`system/quickshare/setup-quickshare.sh`)**: Installs
  `packet` (AUR), enables `avahi-daemon`, `bluetooth`, and `ufw` (mDNS
  `5353/udp` + static port `9300/tcp`), creates `~/.config/autostart/Packet.desktop`,
  and adds `Send via Packet` (`packet %F`) to Thunar right-click actions
  (`~/.config/Thunar/uca.xml`).
- **Dux Shell installer**: Launched directly from the TUI via
  `curl -fsSL https://install.duxlabs.dev | sh`.
