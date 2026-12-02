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

find_refind_conf() {
  local candidates=(
    "/boot/efi/EFI/refind/refind.conf"
    "/boot/EFI/refind/refind.conf"
    "/efi/EFI/refind/refind.conf"
  )
  for path in "${candidates[@]}"; do
    if sudo test -f "$path"; then
      printf '%s\n' "$path"
      return 0
    fi
  done
  return 1
}

main() {
  local conf_path
  conf_path="$(find_refind_conf)" || die "refind.conf not found in /boot/efi, /boot, or /efi."

  log "Found rEFInd config at ${conf_path}"
  sudo cp -n "$conf_path" "${conf_path}.bak"

  local tmp_file
  tmp_file="$(mktemp)"

  sudo cat "$conf_path" | awk '
    BEGIN {
      has_showtools = 0
      has_scanfor = 0
    }
    # Remove any previous arch-dev-setup managed block
    /^# >>> arch-dev-setup refind >>>/,/^# <<< arch-dev-setup refind <<</ { next }
    # Comment out active showtools lines so our empty showtools takes precedence
    /^[[:space:]]*showtools[[:space:]]*/ {
      print "# " $0
      next
    }
    # Comment out dont_scan_dirs / dont_scan_files if they hide Windows Boot Manager
    /^[[:space:]]*dont_scan_(dirs|files).*([Mm]icrosoft|bootmgfw)/ {
      print "# " $0
      next
    }
    { print }
    END {
      print ""
      print "# >>> arch-dev-setup refind >>>"
      print "# Show only OS entries (remove extra tool buttons)"
      print "showtools"
      print "# Ensure internal EFI OSes (CachyOS + Windows) are scanned"
      print "scanfor internal,manual"
      print "# <<< arch-dev-setup refind <<<"
    }
  ' >"$tmp_file"

  sudo install -m 644 "$tmp_file" "$conf_path"
  rm -f "$tmp_file"

  log "rEFInd updated: Windows scanning enabled and extra tool buttons removed (backup: ${conf_path}.bak)."
}

main "$@"
