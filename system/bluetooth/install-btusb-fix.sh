#!/usr/bin/env bash

set -Eeuo pipefail

readonly SCRIPT_NAME="${0##*/}"
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly SRC_DIR="${SCRIPT_DIR}/btusb-patched-1.0"
readonly MODPROBE_SRC="${SCRIPT_DIR}/bluetooth-usb.conf"
readonly DKMS_NAME="btusb-patched"
readonly DKMS_VERSION="1.0"
readonly DKMS_DEST="/usr/src/${DKMS_NAME}-${DKMS_VERSION}"
readonly MODPROBE_DEST="/etc/modprobe.d/bluetooth-usb.conf"

log() {
  printf '\n\033[1;34m[%s]\033[0m %s\n' "$SCRIPT_NAME" "$*"
}

die() {
  printf '\n\033[1;31m[%s]\033[0m %s\n' "$SCRIPT_NAME" "$*" >&2
  exit 1
}

[[ -d "$SRC_DIR" ]] || die "Patched btusb source not found at ${SRC_DIR}."
[[ -f "$MODPROBE_SRC" ]] || die "Modprobe config not found at ${MODPROBE_SRC}."
command -v sudo >/dev/null || die "sudo is required."
command -v pacman >/dev/null || die "pacman is required."

ensure_dkms_and_headers() {
  local kver
  kver="$(uname -r)"

  if ! command -v dkms >/dev/null; then
    log "Installing dkms"
    sudo pacman -S --needed --noconfirm dkms
  fi

  if [[ ! -d "/lib/modules/${kver}/build" ]]; then
    local pkg_name=""
    if pkg_name="$(pacman -Qoq "/lib/modules/${kver}/kernel" 2>/dev/null | head -n1)" && [[ -n "$pkg_name" ]]; then
      log "Installing kernel headers for ${pkg_name}"
      sudo pacman -S --needed --noconfirm "${pkg_name}-headers"
    else
      die "Kernel headers missing at /lib/modules/${kver}/build. Install matching *-headers package and re-run."
    fi
  fi
}

install_dkms_module() {
  local kver
  kver="$(uname -r)"

  if dkms status -m "$DKMS_NAME" -v "$DKMS_VERSION" 2>/dev/null | grep -q "${DKMS_NAME}/${DKMS_VERSION}"; then
    log "Removing existing ${DKMS_NAME}/${DKMS_VERSION} DKMS registration before reinstall"
    sudo dkms remove "${DKMS_NAME}/${DKMS_VERSION}" --all || true
  fi

  log "Copying ${DKMS_NAME}-${DKMS_VERSION} source to ${DKMS_DEST}"
  sudo rm -rf "$DKMS_DEST"
  sudo cp -a "$SRC_DIR" "$DKMS_DEST"
  sudo chown -R root:root "$DKMS_DEST"

  log "Building and installing ${DKMS_NAME}/${DKMS_VERSION} for kernel ${kver}"
  sudo dkms add -m "$DKMS_NAME" -v "$DKMS_VERSION"
  sudo dkms build -m "$DKMS_NAME" -v "$DKMS_VERSION" -k "$kver"
  sudo dkms install -m "$DKMS_NAME" -v "$DKMS_VERSION" -k "$kver" --force
}

install_modprobe_conf() {
  log "Installing modprobe options to ${MODPROBE_DEST}"
  sudo install -Dm644 "$MODPROBE_SRC" "$MODPROBE_DEST"
}

reload_btusb() {
  if lsmod | grep -q '^btusb'; then
    log "Reloading btusb kernel module"
    sudo modprobe -r btusb || true
    sudo modprobe btusb
  fi
}

main() {
  ensure_dkms_and_headers
  install_dkms_module
  install_modprobe_conf
  reload_btusb
  log "Bluetooth driver fix installed (${DKMS_NAME}/${DKMS_VERSION} + ${MODPROBE_DEST})."
}

main "$@"
