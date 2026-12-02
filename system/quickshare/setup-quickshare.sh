#!/usr/bin/env bash

set -Eeuo pipefail

readonly SCRIPT_NAME="${0##*/}"

log() {
  printf '\n\033[1;34m[%s]\033[0m %s\n' "$SCRIPT_NAME" "$*"
}

die() {
  printf '\n\033[1;31m[%s]\033[0m %s\n' "$SCRIPT_NAME" "$*" >&2
  exit 1
}

install_packages() {
  log "Installing Avahi, mDNS, Bluetooth, UFW, Thunar, and D-Bus Python bindings"
  sudo pacman -S --needed --noconfirm avahi nss-mdns bluez bluez-utils ufw thunar python-dbus python-gobject

  if pacman -Si packet >/dev/null 2>&1; then
    sudo pacman -S --needed --noconfirm packet
  elif command -v paru >/dev/null; then
    paru -S --needed --noconfirm packet
  elif command -v yay >/dev/null; then
    yay -S --needed --noconfirm packet
  else
    die "packet not in pacman repos and no AUR helper (paru/yay) found."
  fi
}

configure_services_and_firewall() {
  log "Enabling avahi-daemon and bluetooth for AirDrop-like discovery"
  sudo systemctl enable --now avahi-daemon.service
  sudo systemctl enable --now bluetooth.service

  log "Configuring UFW for Packet (mDNS 5353/udp + static port 9300/tcp)"
  sudo systemctl enable --now ufw.service
  sudo ufw allow 5353/udp comment "mDNS / Avahi for Packet"
  sudo ufw allow 9300/tcp comment "Packet static Quick Share port"
  sudo ufw --force enable
}

configure_autostart_and_defaults() {
  local autostart_dir="${HOME}/.config/autostart"
  local desktop_file="${autostart_dir}/Packet.desktop"
  local systemd_dir="${HOME}/.config/systemd/user"
  local service_file="${systemd_dir}/packet.service"
  local download_dir="${HOME}/Downloads/QuickShare"

  mkdir -p "$autostart_dir" "$systemd_dir" "$download_dir"
  rm -f "${autostart_dir}/RQuickShare.desktop"

  cat >"$desktop_file" <<'EOF'
[Desktop Entry]
Type=Application
Version=1.0
Name=Packet
Comment=Quick Share background receiver
Exec=/usr/bin/packet --background
StartupNotify=false
Terminal=false
EOF

  cat >"$service_file" <<'EOF'
[Unit]
Description=Packet Quick Share background receiver
After=graphical-session.target network-online.target bluetooth.target
PartOf=graphical-session.target

[Service]
Type=simple
ExecStart=/usr/bin/packet --background
Restart=always
RestartSec=2

[Install]
WantedBy=graphical-session.target
EOF

  if command -v gsettings >/dev/null; then
    gsettings set io.github.nozwock.Packet auto-start true 2>/dev/null || true
    gsettings set io.github.nozwock.Packet enable-static-port true 2>/dev/null || true
    gsettings set io.github.nozwock.Packet static-port-number 9300 2>/dev/null || true
    gsettings set io.github.nozwock.Packet enable-tray-icon true 2>/dev/null || true
    gsettings set io.github.nozwock.Packet run-in-background true 2>/dev/null || true
    gsettings set io.github.nozwock.Packet device-visibility true 2>/dev/null || true
    gsettings set io.github.nozwock.Packet download-folder "$download_dir" 2>/dev/null || true
  fi

  if command -v systemctl >/dev/null; then
    systemctl --user daemon-reload 2>/dev/null || true
    systemctl --user enable --now packet.service 2>/dev/null || true
  fi
}

configure_thunar_action() {
  local bin_dir="${HOME}/.local/bin"
  local helper="${bin_dir}/packet-send"
  local thunar_dir="${HOME}/.config/Thunar"
  local uca_file="${thunar_dir}/uca.xml"

  mkdir -p "$bin_dir" "$thunar_dir"

  cat >"$helper" <<'EOF'
#!/usr/bin/env python3
import os
import subprocess
import sys
import time
import dbus
from gi.repository import GLib

APP_ID = "io.github.nozwock.Packet"
files = [os.path.abspath(arg) for arg in sys.argv[1:] if os.path.isfile(arg)]
if not files:
    sys.exit(0)

bus = dbus.SessionBus()
if not bus.name_has_owner(APP_ID):
    subprocess.Popen(["/usr/bin/packet", "--background"], start_new_session=True)
    for _ in range(30):
        if bus.name_has_owner(APP_ID):
            break
        time.sleep(0.1)

obj = bus.get_object(APP_ID, "/io/github/nozwock/Packet/Share")
iface = dbus.Interface(obj, "org.gtk.Actions")
iface.Activate("send-files", GLib.Variant("av", [GLib.Variant("as", files)]), {})
EOF
  chmod +x "$helper"

  if [[ ! -f "$uca_file" ]]; then
    cat >"$uca_file" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<actions>
</actions>
EOF
  fi

  local tmp_file
  tmp_file="$(mktemp)"

  # Remove any old RQuickShare or Packet action before writing the clean one
  awk -v cmd="${helper} %F" '
    /<action>/ { block = $0 "\n"; in_action = 1; next }
    in_action {
      block = block $0 "\n"
      if (/<\/action>/) {
        if (block !~ /rquickshare|Send via Packet/) {
          printf "%s", block
        }
        in_action = 0
        block = ""
      }
      next
    }
    /<\/actions>/ {
      print "<action>"
      print "\t<icon>io.github.nozwock.Packet</icon>"
      print "\t<name>Send via Packet</name>"
      print "\t<submenu></submenu>"
      print "\t<unique-id>1781331332959999-2</unique-id>"
      print "\t<command>" cmd "</command>"
      print "\t<description>Send selected files via Quick Share (Packet)</description>"
      print "\t<range>*</range>"
      print "\t<patterns>*</patterns>"
      print "\t<audio-files/>"
      print "\t<image-files/>"
      print "\t<other-files/>"
      print "\t<text-files/>"
      print "\t<video-files/>"
      print "</action>"
    }
    { print }
  ' "$uca_file" >"$tmp_file"

  mv "$tmp_file" "$uca_file"
  log "Configured 'Send via Packet' (${helper} %F) in Thunar right-click menu"
}

main() {
  install_packages
  configure_services_and_firewall
  configure_autostart_and_defaults
  configure_thunar_action
  log "Packet AirDrop-like Quick Share setup complete."
}

main "$@"
