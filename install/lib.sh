#!/usr/bin/env bash

# Shared helpers for all install/update scripts
# Usage: source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

# ---------------------------------------------------------------------------
# Output helpers
# ---------------------------------------------------------------------------

section() {
  echo ""
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  echo "$1"
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
}

log_ok()   { echo "✓ $1"; }
log_skip() { echo "  $1 — already installed, skipping"; }
log_info() { echo "  $1"; }

# ---------------------------------------------------------------------------
# Tool detection
# ---------------------------------------------------------------------------

is_installed() {
  command -v "$1" &>/dev/null
}

# ---------------------------------------------------------------------------
# GitHub release helpers
# ---------------------------------------------------------------------------

# github_latest <owner/repo>
# Prints the latest release tag (without leading 'v'). On failure, prints an
# error and returns 1, so callers can stop: latest="$(github_latest ...)" || return 1
github_latest() {
  local version
  if ! version="$(curl -s "https://api.github.com/repos/$1/releases/latest" \
    | grep -Po '"tag_name":\s*"v?\K[^"]*')"; then
    echo "✗ Could not fetch the latest version of $1 (network problem or GitHub API rate limit?)" >&2
    return 1
  fi
  echo "$version"
}

# ---------------------------------------------------------------------------
# npm global package helper
# manage_npm_tool <install|update> <display_name> <binary> <package>
# npm 12+ blocks install scripts by default; the package's own scripts are
# allowed (not its dependencies'), since CLIs often fetch their binary there.
# ---------------------------------------------------------------------------

manage_npm_tool() {
  local action="$1"
  local name="$2"
  local bin="$3"
  local package="$4"

  if [ "$action" = "install" ]; then
    if is_installed "$bin"; then
      log_skip "$name"
    else
      log_info "Installing $name..."
      sudo npm i -g --allow-scripts="$package" "$package"
    fi
  elif [ "$action" = "update" ]; then
    if is_installed "$bin"; then
      log_info "Updating $name..."
      sudo npm update -g --allow-scripts="$package" "$package"
    else
      log_info "$name is not installed, skipping"
    fi
  fi
}
