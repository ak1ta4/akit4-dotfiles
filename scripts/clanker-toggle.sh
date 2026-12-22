#!/usr/bin/env bash
# =============================================================================
# Toggle Quickshell Clanker IA Dropdown via IPC
# =============================================================================

set -euo pipefail

if command -v qs >/dev/null 2>&1; then
    qs ipc call clanker toggle >/dev/null 2>&1 || true
elif command -v quickshell >/dev/null 2>&1; then
    quickshell ipc call clanker toggle >/dev/null 2>&1 || true
fi
