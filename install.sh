#!/usr/bin/env bash

set -Eeuo pipefail

readonly REPO_URL="https://github.com/vishvaa-vsk/arch-dev-setup"
readonly RELEASE_BIN_URL="${REPO_URL}/releases/latest/download/arch-setup-linux-amd64"
readonly TARGET_DIR="${HOME}/arch-dev-setup"

log() {
  printf '\n\033[1;34m[arch-setup]\033[0m %s\n' "$*"
}

if ! command -v git >/dev/null 2>&1 || ! command -v curl >/dev/null 2>&1; then
  log "Installing git and curl"
  sudo pacman -Sy --needed --noconfirm git curl
fi

if [[ -d "${TARGET_DIR}/.git" ]]; then
  log "Updating existing repository in ${TARGET_DIR}"
  git -C "$TARGET_DIR" pull --ff-only
else
  log "Cloning ${REPO_URL} to ${TARGET_DIR}"
  git clone "$REPO_URL" "$TARGET_DIR"
fi

cd "$TARGET_DIR"

log "Downloading latest arch-setup TUI binary"
if curl -fsSL -o "${TARGET_DIR}/arch-setup" "$RELEASE_BIN_URL"; then
  chmod +x "${TARGET_DIR}/arch-setup"
else
  log "No release binary found; building from source with Go"
  if ! command -v go >/dev/null 2>&1; then
    sudo pacman -S --needed --noconfirm go
  fi
  go build -C tui -ldflags="-s -w" -o "${TARGET_DIR}/arch-setup" .
fi

exec "${TARGET_DIR}/arch-setup" </dev/tty >/dev/tty 2>&1
