# src/core/version.sh - application metadata
# shellcheck shell=bash
# shellcheck disable=SC2034
# Sourced by src/main.sh, install.sh, and packaging scripts.

APP_NAME="Escape Terminal"
APP_PKG="escape-terminal"
APP_VERSION="1.0.0"
APP_TAGLINE="terminal bash escape room"

TOTAL_ROOMS=5
MAX_LEVELS_PER_ROOM=5
TOTAL_LEVELS=$((TOTAL_ROOMS * MAX_LEVELS_PER_ROOM))
