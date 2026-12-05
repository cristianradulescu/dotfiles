#!/usr/bin/env bash

# mdview (Markdown viewer for GNOME: GTK 4, libadwaita, WebKitGTK)
# No GitHub releases: tracks the main branch, installed via `make install` to ~/.local

PACKAGE_NAME="mdview"
MDVIEW_DIR=~/Apps/mdview

mdview_supported() {
  # Needs libadwaita >= 1.8, i.e. Ubuntu 25.10 or newer (24.04 ships 1.5)
  local version
  # shellcheck source=/dev/null
  version="$(. /etc/os-release && echo "$VERSION_ID")"
  if dpkg --compare-versions "$version" lt 25.10; then
    log_info "$PACKAGE_NAME needs Ubuntu 25.10+ (libadwaita 1.8), skipping on $version"
    return 1
  fi
}

mdview_build_install() {
  sudo apt install -y python3-gi gir1.2-gtk-4.0 gir1.2-adw-1 gir1.2-webkit-6.0 \
    python3-markdown-it python3-mdit-py-plugins python3-linkify-it python3-pygments

  make -C "$MDVIEW_DIR" install

  # Optional Mermaid diagram support (needs the NodeJS stack)
  if is_installed npm; then
    npm install --prefix ~/.local/share/mdview mermaid
  else
    log_info "npm not found, skipping Mermaid support for $PACKAGE_NAME"
  fi

  echo "✓ $PACKAGE_NAME installed successfully ($(git -C "$MDVIEW_DIR" rev-parse --short HEAD))"
}

mdview_install() {
  mdview_supported || return 0
  echo "Installing $PACKAGE_NAME..."
  mkdir -p ~/Apps

  if [ -d "$MDVIEW_DIR" ]; then
    git -C "$MDVIEW_DIR" pull --ff-only
  else
    git clone https://github.com/cristianradulescu/mdview.git "$MDVIEW_DIR"
  fi

  mdview_build_install

  xdg-mime default io.github.cristianradulescu.MdView.desktop text/markdown
  log_ok "$PACKAGE_NAME set as default app for Markdown files"
}

mdview_update() {
  if [ ! -d "$MDVIEW_DIR" ] || ! is_installed mdview; then
    echo "$PACKAGE_NAME is not installed, skipping"
    return
  fi

  git -C "$MDVIEW_DIR" fetch
  local installed latest
  installed="$(git -C "$MDVIEW_DIR" rev-parse --short HEAD)"
  latest="$(git -C "$MDVIEW_DIR" rev-parse --short '@{u}')"

  if [ "$installed" != "$latest" ]; then
    echo "Updating $PACKAGE_NAME: $installed → $latest"
    git -C "$MDVIEW_DIR" pull --ff-only
    mdview_build_install
  else
    log_ok "$PACKAGE_NAME is up to date ($installed)"
  fi
}

main() {
  case "${1:-install}" in
    install) mdview_install ;;
    update)  mdview_update ;;
  esac
}

main "$@"
