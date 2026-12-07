#!/usr/bin/env bash
set -euo pipefail

# Lock immediately via resident maclock Quickshell instance if running;
# otherwise launch it (which auto-locks immediately on startup).
if quickshell ipc -c maclock call lock lock >/dev/null 2>&1; then
    exit 0
fi

exec quickshell -c maclock >/tmp/maclock.log 2>&1
