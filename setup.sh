#!/usr/bin/env bash

set -Eeuo pipefail

readonly SCRIPT_NAME="${0##*/}"
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly AUR_BASE_URL="https://aur.archlinux.org"
readonly POSTGRES_DATA_DIR="/var/lib/postgres/data"

AUR_HELPER=""

log() {
  printf '\n\033[1;34m[%s]\033[0m %s\n' "$SCRIPT_NAME" "$*"
}

warn() {
  printf '\n\033[1;33m[%s]\033[0m %s\n' "$SCRIPT_NAME" "$*" >&2
}

die() {
  printf '\n\033[1;31m[%s]\033[0m %s\n' "$SCRIPT_NAME" "$*" >&2
  exit 1
}

on_error() {
  local exit_code=$?
  printf '\n\033[1;31m[%s]\033[0m Failed at line %s (exit code %s).\n' \
    "$SCRIPT_NAME" "$1" "$exit_code" >&2
  exit "$exit_code"
}
trap 'on_error "$LINENO"' ERR

if [[ ${EUID} -eq 0 ]]; then
  die "Run this script as your normal user, not as root."
fi

[[ -r /etc/os-release ]] || die "Cannot identify this Linux distribution."
# shellcheck disable=SC1091
source /etc/os-release

case " ${ID:-} ${ID_LIKE:-} " in
  *" arch "*)
    ;;
  *)
    die "This installer supports Arch Linux and Arch-based distributions such as CachyOS."
    ;;
esac

command -v sudo >/dev/null || die "sudo is required."
command -v pacman >/dev/null || die "pacman is required."

readonly TARGET_USER="$USER"

install_repo_packages() {
  local packages=(
    base-devel
    git
    curl
    ca-certificates
    dkms
    ghostty
    github-cli
    go
    hyprland
    plymouth
    python
    qt6-declarative
    qt6-svg
    qt6-wayland
    uv
    zed
  )

  log "Updating the system and installing core repository packages"
  sudo pacman -Syu --needed --noconfirm "${packages[@]}"

  if pacman -Si brave-bin >/dev/null 2>&1; then
    sudo pacman -S --needed --noconfirm brave-bin
  fi

  if pacman -Si quickshell >/dev/null 2>&1; then
    sudo pacman -S --needed --noconfirm quickshell
  fi
}

select_aur_helper() {
  if command -v yay >/dev/null; then
    AUR_HELPER="yay"
    log "Using the installed yay AUR helper"
    return
  fi

  if command -v paru >/dev/null; then
    AUR_HELPER="paru"
    log "Using the installed paru AUR helper"
    return
  fi

  printf '\nNo AUR helper was found. Select one to install:\n'
  printf '  1) yay\n'
  printf '  2) paru\n'

  while [[ -z "$AUR_HELPER" ]]; do
    read -r -p "Enter 1 or 2: " selection || die "Unable to read AUR helper selection."
    case "$selection" in
      1 | yay)
        AUR_HELPER="yay"
        ;;
      2 | paru)
        AUR_HELPER="paru"
        ;;
      *)
        warn "Invalid selection. Enter 1 for yay or 2 for paru."
        ;;
    esac
  done
}

install_aur_helper() {
  if command -v "$AUR_HELPER" >/dev/null; then
    return
  fi

  local build_dir
  build_dir="$(mktemp -d)"

  log "Building and installing the ${AUR_HELPER} AUR helper"
  git clone "${AUR_BASE_URL}/${AUR_HELPER}.git" "$build_dir/$AUR_HELPER"
  (
    cd "$build_dir/$AUR_HELPER"
    makepkg -si --needed --noconfirm
  )
  rm -rf "$build_dir"
}

install_aur_git_package() {
  local package_name="$1"
  if pacman -Q "$package_name" >/dev/null 2>&1; then
    log "Package ${package_name} is already installed. Skipping build."
    return
  fi

  local build_dir
  build_dir="$(mktemp -d)"

  log "Building ${package_name} from ${AUR_BASE_URL}/${package_name}.git"
  git clone "${AUR_BASE_URL}/${package_name}.git" "$build_dir/$package_name"
  (
    cd "$build_dir/$package_name"
    makepkg -si --needed --noconfirm
  )
  rm -rf "$build_dir"
}

remove_valkey() {
  if pacman -Q valkey >/dev/null 2>&1; then
    log "Removing Valkey so actual Redis can be installed"
    sudo pacman -R --noconfirm valkey
  fi
}

install_aur_packages() {
  local packages=(
    zapfast-bin
  )

  if ! pacman -Q brave-bin >/dev/null 2>&1; then
    packages+=(brave-bin)
  fi

  if ! pacman -Q quickshell >/dev/null 2>&1; then
    packages+=(quickshell)
  fi

  log "Installing AUR packages through ${AUR_HELPER}"
  "$AUR_HELPER" -S --needed --noconfirm "${packages[@]}"
}

install_agy_cli() {
  if command -v agy >/dev/null 2>&1 || [[ -x "$HOME/.local/bin/agy" ]]; then
    log "Antigravity CLI (agy) is already installed."
    return
  fi

  log "Installing Antigravity CLI (agy)"
  if ! curl -fsSL https://antigravity.google/install.sh | bash; then
    warn "Could not install Antigravity CLI automatically; install agy manually."
  fi
}

install_vscode() {
  log "Installing optional Microsoft Visual Studio Code"
  "$AUR_HELPER" -S --needed --noconfirm visual-studio-code-bin
}

configure_browser_and_terminal() {
  log "Configuring Brave as default browser (with global Chrome paths) and Ghostty as default terminal"

  local env_dir="${HOME}/.config/environment.d"
  mkdir -p "$env_dir"
  cat >"${env_dir}/95-browser-terminal.conf" <<'EOF'
BROWSER=/usr/bin/brave
CHROME_EXECUTABLE=/usr/bin/brave
PUPPETEER_EXECUTABLE_PATH=/usr/bin/brave
TERMINAL=ghostty
EOF

  for key in BROWSER CHROME_EXECUTABLE PUPPETEER_EXECUTABLE_PATH; do
    if ! grep -q "^${key}=" /etc/environment 2>/dev/null; then
      printf '%s=/usr/bin/brave\n' "$key" | sudo tee -a /etc/environment >/dev/null
    fi
  done

  if [[ ! -e /usr/local/bin/google-chrome || -L /usr/local/bin/google-chrome ]]; then
    sudo ln -sf /usr/bin/brave /usr/local/bin/google-chrome
  fi

  if command -v xdg-settings >/dev/null 2>&1 && [[ -f /usr/share/applications/brave-browser.desktop ]]; then
    xdg-settings set default-web-browser brave-browser.desktop 2>/dev/null || true
  fi

  printf '%s\n' 'com.mitchellh.ghostty.desktop' >"${HOME}/.config/xdg-terminals.list"
}

configure_docker() {
  log "Enabling Docker and granting ${TARGET_USER} access to its socket"
  sudo systemctl enable --now docker.service
  sudo usermod -aG docker "$TARGET_USER"
}

configure_postgresql() {
  log "Initializing and enabling PostgreSQL"
  
  local needs_init=false
  # Run the directory check inside sudo sh so subshell expansion of 'ls -A' runs as root with full permissions
  if sudo sh -c "[ ! -d '$POSTGRES_DATA_DIR' ] || [ -z \"\$(ls -A '$POSTGRES_DATA_DIR')\" ]"; then
    needs_init=true
  fi

  if [[ "$needs_init" == "true" ]]; then
    sudo install -d -o postgres -g postgres -m 700 "$POSTGRES_DATA_DIR"
    sudo -u postgres initdb --locale=C.UTF-8 -E UTF8 -D "$POSTGRES_DATA_DIR"
  else
    log "PostgreSQL data directory is not empty. Skipping initialization."
  fi
  sudo systemctl enable --now postgresql.service
}

configure_redis() {
  log "Enabling Redis"
  if systemctl list-unit-files redis.service --no-legend 2>/dev/null | grep -q '^redis.service'; then
    sudo systemctl enable --now redis.service
    return
  fi

  warn "redis.service was not found. Redis was installed, but its service must be started manually."
}

configure_nvm_and_node() {
  local nvm_init="/usr/share/nvm/init-nvm.sh"
  local init_line='[ -s /usr/share/nvm/init-nvm.sh ] && source /usr/share/nvm/init-nvm.sh'
  local fish_config_dir="${XDG_CONFIG_HOME:-$HOME/.config}/fish/conf.d"
  local fish_nvm_config="$fish_config_dir/nvm.fish"
  [[ -r "$nvm_init" ]] || die "NVM initialization script was not found at ${nvm_init}."

  for shell_config in "$HOME/.bashrc" "$HOME/.zshrc"; do
    touch "$shell_config"
    if ! grep -Fqx "$init_line" "$shell_config"; then
      printf '\n%s\n' "$init_line" >>"$shell_config"
    fi
  done

  log "Installing the latest Node.js release through NVM"
  bash -c "source '$nvm_init'; nvm install node; nvm alias default node"

  log "Configuring Fish to use NVM's default Node.js version"
  mkdir -p "$fish_config_dir"
  printf '%s\n' \
    '# Resolve the default Node.js version installed by NVM.' \
    'if test -r /usr/share/nvm/init-nvm.sh' \
    "    set -l nvm_node (bash -c 'source /usr/share/nvm/init-nvm.sh >/dev/null 2>&1; nvm which default' 2>/dev/null)" \
    '    if test -x "$nvm_node"' \
    '        set -l nvm_bin (dirname "$nvm_node")' \
    '        if not contains -- "$nvm_bin" $PATH' \
    '            set -gx PATH "$nvm_bin" $PATH' \
    '        end' \
    '    end' \
    'end' >"$fish_nvm_config"
}

deploy_dotfiles() {
  log "Deploying dotfiles and user configurations"

  local src_dir="${SCRIPT_DIR}/dotfiles"
  [[ -d "$src_dir" ]] || die "dotfiles directory not found at ${src_dir}."

  # Create necessary home subdirectories
  mkdir -p "$HOME/.config"
  mkdir -p "$HOME/Pictures/Wallpapers"

  # Copy home level files
  for file in "$src_dir"/.bashrc "$src_dir"/.bash_profile "$src_dir"/.profile "$src_dir"/.gitconfig "$src_dir"/.zshrc "$src_dir"/.zshenv "$src_dir"/.face "$src_dir"/.face.icon "$src_dir"/autologin.conf; do
    if [[ -f "$file" ]]; then
      cp -f "$file" "$HOME/$(basename "$file")"
    fi
  done

  # Copy Pictures files
  if [[ -f "$src_dir/Pictures/memoji.png" ]]; then
    cp -f "$src_dir/Pictures/memoji.png" "$HOME/Pictures/memoji.png"
  fi
  if [[ -f "$src_dir/Pictures/Wallpapers/marvels-spider-man-miles-morales-playstation-4-playstation-5-3840x2160-4090.jpg" ]]; then
    cp -f "$src_dir/Pictures/Wallpapers/marvels-spider-man-miles-morales-playstation-4-playstation-5-3840x2160-4090.jpg" \
          "$HOME/Pictures/Wallpapers/marvels-spider-man-miles-morales-playstation-4-playstation-5-3840x2160-4090.jpg"
  fi

  # Copy all .config subfolders
  for config_item in "$src_dir"/.config/*; do
    if [[ -d "$config_item" ]]; then
      local folder_name
      folder_name="$(basename "$config_item")"
      log "Deploying config folder: $folder_name"
      mkdir -p "$HOME/.config/$folder_name"
      
      if [[ "$folder_name" == "Code" ]]; then
        mkdir -p "$HOME/.config/Code/User"
        if [[ -f "$config_item/User/settings.json" ]]; then
          cp -f "$config_item/User/settings.json" "$HOME/.config/Code/User/settings.json"
        fi
        if [[ -f "$config_item/User/keybindings.json" ]]; then
          cp -f "$config_item/User/keybindings.json" "$HOME/.config/Code/User/keybindings.json"
        fi
      elif [[ "$folder_name" == "Antigravity IDE" ]]; then
        mkdir -p "$HOME/.config/Antigravity IDE/User"
        if [[ -f "$config_item/User/settings.json" ]]; then
          cp -f "$config_item/User/settings.json" "$HOME/.config/Antigravity IDE/User/settings.json"
        fi
      elif [[ "$folder_name" == "Antigravity" ]]; then
        mkdir -p "$HOME/.config/Antigravity"
        if [[ -f "$config_item/app_storage.json" ]]; then
          cp -f "$config_item/app_storage.json" "$HOME/.config/Antigravity/app_storage.json"
        fi
      elif [[ "$folder_name" == "hypr" || "$folder_name" == "hypr-login" || "$folder_name" == "quickshell" ]]; then
        # Skip copying hypr/hypr-login/quickshell folders here; they are handled in configure_hypr_login
        continue
      else
        rm -rf "$HOME/.config/$folder_name"
        cp -rP "$config_item" "$HOME/.config/$folder_name"
      fi
    fi
  done

  # Clean up legacy Niri autostart if present from an older install
  rm -f "$HOME/.config/fish/conf.d/niri-autostart.fish"

  if [[ -d "$HOME/.config/dms" ]]; then
    ln -sfn "$HOME/.config/dms" "$HOME/.config/DankMaterialShell"
  fi

  deploy_maclock_assets

  # Replace hardcoded home paths /home/vishvaa with current $HOME in the copied configs and shell scripts
  log "Updating hardcoded path references to current user's home"
  find "$HOME/.config" -type f -not -path '*/.*' -exec sed -i "s|/home/vishvaa|$HOME|g" {} + 2>/dev/null || true
  if [[ -f "$HOME/.config/fish/fish_variables" ]]; then
    sed -i "s|/home/vishvaa|$HOME|g" "$HOME/.config/fish/fish_variables"
  fi
  for file in "$HOME"/.bashrc "$HOME"/.bash_profile "$HOME"/.profile "$HOME"/.zshrc "$HOME"/.zshenv; do
    if [[ -f "$file" ]]; then
      sed -i "s|/home/vishvaa|$HOME|g" "$file"
    fi
  done
}

deploy_maclock_assets() {
  local src_dir="${SCRIPT_DIR}/dotfiles"

  if [[ -d "$src_dir/.config/quickshell/maclock" ]]; then
    log "Deploying Quickshell maclock lockscreen..."
    mkdir -p "$HOME/.config/quickshell"
    rm -rf "$HOME/.config/quickshell/maclock"
    cp -rP "$src_dir/.config/quickshell/maclock" "$HOME/.config/quickshell/maclock"
  fi

  if [[ -f "$src_dir/.local/bin/maclock-wallpaper" ]]; then
    mkdir -p "$HOME/.local/bin"
    cp -f "$src_dir/.local/bin/maclock-wallpaper" "$HOME/.local/bin/maclock-wallpaper"
    chmod +x "$HOME/.local/bin/maclock-wallpaper"
  fi

  if [[ -d "$src_dir/.local/share/fonts/SF-Pro" ]]; then
    log "Installing SF Pro fonts for maclock..."
    mkdir -p "$HOME/.local/share/fonts/SF-Pro"
    cp -f "$src_dir/.local/share/fonts/SF-Pro/"*.otf "$HOME/.local/share/fonts/SF-Pro/"
    if command -v fc-cache >/dev/null 2>&1; then
      fc-cache -f "$HOME/.local/share/fonts/SF-Pro" >/dev/null 2>&1 || true
    fi
  fi
}

remove_display_managers() {
  log "Checking for and removing conflicting display managers"
  
  local dms=(
    sddm
    greetd
    gdm
    lightdm
    ly
  )

  for dm in "${dms[@]}"; do
    if pacman -Q "$dm" >/dev/null 2>&1; then
      log "Disabling service for conflicting display manager: $dm"
      sudo systemctl disable "${dm}.service" || true
      
      log "Removing display manager package: $dm"
      if ! sudo pacman -R --noconfirm "$dm" 2>/dev/null; then
        warn "Package $dm has active dependencies. Removing with nodepeps (-Rdd)..."
        sudo pacman -Rdd --noconfirm "$dm"
      fi
    fi
  done
}

configure_hypr_login() {
  log "Configuring TTY1 autologin for Hyprland with Quickshell maclock"

  log "Copying Hyprland configurations..."
  local hypr_src_dir="${SCRIPT_DIR}/dotfiles/.config/hypr"
  local hypr_dest_dir="$HOME/.config/hypr"
  mkdir -p "$hypr_dest_dir"
  for hypr_file in hyprland.conf hyprland.lua; do
    if [[ -f "$hypr_src_dir/$hypr_file" ]]; then
      cp -f "$hypr_src_dir/$hypr_file" "$hypr_dest_dir/$hypr_file"
    fi
  done
  rm -f "$hypr_dest_dir/hyprlock.conf" "$hypr_dest_dir/lock_avatar_square.png"
  for hypr_subdir in dms scripts; do
    if [[ -d "$hypr_src_dir/$hypr_subdir" ]]; then
      rm -rf "$hypr_dest_dir/$hypr_subdir"
      cp -rP "$hypr_src_dir/$hypr_subdir" "$hypr_dest_dir/$hypr_subdir"
    fi
  done
  if [[ -d "$hypr_dest_dir/scripts" ]]; then
    chmod +x "$hypr_dest_dir"/scripts/*
  fi
  find "$hypr_dest_dir" -type f -exec sed -i "s|/home/vishvaa|$HOME|g" {} + 2>/dev/null || true

  deploy_maclock_assets

  if [[ -f "${SCRIPT_DIR}/dotfiles/.config/fish/conf.d/hyprland-autostart.fish" ]]; then
    mkdir -p "$HOME/.config/fish/conf.d"
    rm -f "$HOME/.config/fish/conf.d/niri-autostart.fish"
    cp -f "${SCRIPT_DIR}/dotfiles/.config/fish/conf.d/hyprland-autostart.fish" "$HOME/.config/fish/conf.d/hyprland-autostart.fish"
  fi

  log "Creating lock screen avatar and wallpaper symlinks..."
  rm -f "$hypr_dest_dir/lock_avatar.png"
  ln -sf "$HOME/Pictures/memoji.png" "$hypr_dest_dir/lock_avatar.png"

  rm -f "$hypr_dest_dir/lock_wallpaper.png"
  ln -sf "$HOME/Pictures/Wallpapers/marvels-spider-man-miles-morales-playstation-4-playstation-5-3840x2160-4090.jpg" "$hypr_dest_dir/lock_wallpaper.png"

  log "Copying hyprlogin configuration..."
  local hypr_login_src_dir="${SCRIPT_DIR}/dotfiles/.config/hypr-login"
  local hypr_login_dest_dir="$HOME/.config/hypr-login"
  mkdir -p "$hypr_login_dest_dir"
  if [[ -f "$hypr_login_src_dir/install.conf" ]]; then
    cp -f "$hypr_login_src_dir/install.conf" "$hypr_login_dest_dir/install.conf"
  fi

  if systemctl --user list-unit-files dms.service >/dev/null 2>&1; then
    log "Enabling dms.service (Dux Shell) for graphical-session.target..."
    systemctl --user enable dms.service || true
  fi

  log "Configuring getty autologin on tty1..."
  sudo mkdir -p /etc/systemd/system/getty@tty1.service.d

  # Create autologin.conf with the current username dynamically
  sudo tee /etc/systemd/system/getty@tty1.service.d/autologin.conf >/dev/null <<EOF
[Service]
ExecStart=
ExecStart=-/usr/bin/agetty -o "-p -f -- \u" --noclear --autologin $TARGET_USER %I \$TERM
EOF

  log "Reloading systemd daemon..."
  sudo systemctl daemon-reload

  log "Disabling display managers (SDDM, Greetd)..."
  sudo systemctl disable sddm.service || true
  sudo systemctl disable greetd.service || true
}

configure_bluetooth_fix() {
  local bt_installer="${SCRIPT_DIR}/system/bluetooth/install-btusb-fix.sh"
  if [[ -x "$bt_installer" ]]; then
    log "Installing patched btusb DKMS driver and modprobe options"
    "$bt_installer"
  fi
}

configure_plymouth() {
  local theme="${1:-spiderman}"
  local plymouth_tar="${SCRIPT_DIR}/system/plymouth/${theme}-plymouth.tar.gz"
  local plymouth_alt_tar="${SCRIPT_DIR}/system/plymouth/${theme}.tar.gz"
  local plymouth_conf="${SCRIPT_DIR}/system/plymouth/plymouthd.conf"
  local themes_dir="/usr/share/plymouth/themes"

  if [[ -f "$plymouth_tar" ]]; then
    log "Installing ${theme} Plymouth theme from archive"
    sudo mkdir -p "$themes_dir"
    sudo tar -xzf "$plymouth_tar" -C "$themes_dir"
  elif [[ -f "$plymouth_alt_tar" ]]; then
    log "Installing ${theme} Plymouth theme from archive"
    sudo mkdir -p "$themes_dir"
    sudo tar -xzf "$plymouth_alt_tar" -C "$themes_dir"
  fi

  if [[ "$theme" == "spiderman" && -f "$plymouth_conf" ]]; then
    sudo install -Dm644 "$plymouth_conf" /etc/plymouth/plymouthd.conf
  fi

  if command -v plymouth-set-default-theme >/dev/null && [[ -d "${themes_dir}/${theme}" ]]; then
    log "Setting ${theme} as default Plymouth theme and rebuilding initramfs"
    sudo plymouth-set-default-theme -R "$theme" || warn "plymouth-set-default-theme failed; verify initramfs manually."
  else
    warn "Plymouth theme '${theme}' not found in ${themes_dir}."
  fi
}

print_summary() {
  cat <<EOF

Setup complete.

Installed:
  - Python, uv, and Go
  - Zed IDE, Antigravity IDE, and Antigravity CLI (agy)
  - Brave Browser (default browser + global Chrome paths)
  - Ghostty (default terminal)
  - ZapFast (WhatsApp client)
  - Hyprland, Quickshell (maclock), Plymouth, DKMS, and GitHub CLI

Configured:
  - User configuration dotfiles deployed (including Hyprland, Quickshell maclock, SF Pro fonts, and dms)
  - Brave set as default browser and Chrome executable (/usr/local/bin/google-chrome)
  - Ghostty set as default terminal (TERMINAL=ghostty + xdg-terminals.list)
  - Conflicting display managers removed (if present)
  - Hyprland TTY1 autologin + Quickshell maclock + dms.service setup completed

Authenticate GitHub CLI with: gh auth login
EOF
}

main() {
  if [[ "${1:-}" == "--only" ]]; then
    local target="${2:-}"
    case "$target" in
      dotfiles)
        deploy_dotfiles
        ;;
      maclock | hyprlock)
        remove_display_managers
        configure_hypr_login
        ;;
      plymouth)
        configure_plymouth "${3:-spiderman}"
        ;;
      core | devstack)
        select_aur_helper
        sudo -v
        install_repo_packages
        install_aur_helper
        install_aur_git_package antigravity-ide
        install_aur_packages
        install_agy_cli
        configure_browser_and_terminal
        ;;
      vscode)
        select_aur_helper
        sudo -v
        install_aur_helper
        install_vscode
        ;;
      *)
        die "Unknown --only target: ${target}"
        ;;
    esac
    return
  fi

  select_aur_helper
  sudo -v
  install_repo_packages
  install_aur_helper
  install_aur_git_package antigravity-ide
  install_aur_packages
  install_agy_cli
  deploy_dotfiles
  configure_browser_and_terminal
  remove_display_managers
  configure_hypr_login
  configure_bluetooth_fix
  configure_plymouth
  print_summary
}

main "$@"
