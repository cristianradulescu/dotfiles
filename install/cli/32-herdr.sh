#!/usr/bin/env bash

# Herdr - Terminal workspace manager for coding agents, configured to work like tmux

PACKAGE_NAME="Herdr"

herdr_installed_version() {
  is_installed herdr && herdr --version | awk '{print $2}'
}

herdr_download_install() {
  local VERSION="$1" tmp
  echo "Installing/Updating $PACKAGE_NAME to version $VERSION..."
  tmp="$(mktemp)"
  if ! curl -fsSLo "$tmp" "https://github.com/herdrdev/herdr/releases/download/v${VERSION}/herdr-linux-x86_64"; then
    rm -f "$tmp"
    echo "✗ Could not download $PACKAGE_NAME $VERSION" >&2
    return 1
  fi
  mkdir -p ~/.local/bin
  install "$tmp" ~/.local/bin/herdr
  rm -f "$tmp"

  # Link only the file: herdr keeps its sockets, logs and session state in the same directory
  mkdir -p ~/.config/herdr
  ln -sf ~/dotfiles/.config/herdr/config.toml ~/.config/herdr/
  echo "✓ $PACKAGE_NAME installed/updated successfully"
}

herdr_install() {
  local latest
  latest="$(github_latest herdrdev/herdr)" || return 1
  herdr_download_install "$latest"
}

herdr_update() {
  local installed latest
  installed="$(herdr_installed_version)"
  latest="$(github_latest herdrdev/herdr)" || return 1

  if [ -z "$installed" ]; then
    echo "$PACKAGE_NAME is not installed, skipping"
  elif [ "$installed" != "$latest" ]; then
    echo "Updating $PACKAGE_NAME: $installed → $latest"
    herdr_download_install "$latest" || return 1
    log_info "Running sessions stay on $installed until you run 'herdr server stop' (closes all panes), then 'herdr'"
  else
    log_ok "$PACKAGE_NAME is up to date ($installed)"
  fi
}

main() {
  case "${1:-install}" in
    install) herdr_install ;;
    update)  herdr_update ;;
  esac
}

main "$@"
