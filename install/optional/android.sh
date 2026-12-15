#!/usr/bin/env bash

# Android development (no Android Studio): JDK, Android SDK command-line tools,
# the emulator (managed with bin/avm), HTTP Toolkit, scrcpy and the Kotlin LSP for Neovim
# Environment (JAVA_HOME, ANDROID_HOME, PATH) is set in .zshrc

PACKAGE_NAME="Android SDK"

ANDROID_SDK="${ANDROID_HOME:-$HOME/Android/Sdk}"
ANDROID_REPO="https://dl.google.com/android/repository"

android_sdkmanager() {
  "$ANDROID_SDK/cmdline-tools/latest/bin/sdkmanager" --sdk_root="$ANDROID_SDK" "$@"
}

# The cmdline-tools zip is versioned by build number; take the newest from Google's repository index
android_cmdline_tools_url() {
  local build
  build="$(curl -s "$ANDROID_REPO/repository2-3.xml" \
    | grep -oP 'commandlinetools-linux-\K[0-9]+(?=_latest\.zip)' | sort -n | tail -1)"
  [ -n "$build" ] && echo "$ANDROID_REPO/commandlinetools-linux-${build}_latest.zip"
}

# cmdline-tools only update through sdkmanager when sdkmanager itself installed them,
# so a downloaded (or hand-unpacked) copy is used once to install "cmdline-tools;latest"
android_bootstrap_cmdline_tools() {
  local tmp url
  tmp="$(mktemp -d)"

  if [ -d "$ANDROID_SDK/cmdline-tools/latest" ]; then
    log_info "Re-registering existing cmdline-tools with sdkmanager..."
    mv "$ANDROID_SDK/cmdline-tools/latest" "$tmp/cmdline-tools"
  else
    url="$(android_cmdline_tools_url)"
    if [ -z "$url" ]; then
      echo "Could not determine the cmdline-tools download URL" >&2
      rm -rf "$tmp"
      return 1
    fi
    log_info "Downloading $url"
    curl -sLo "$tmp/cmdline-tools.zip" "$url"
    unzip -q "$tmp/cmdline-tools.zip" -d "$tmp"
  fi

  mkdir -p "$ANDROID_SDK"
  yes | "$tmp/cmdline-tools/bin/sdkmanager" --sdk_root="$ANDROID_SDK" --licenses >/dev/null
  if ! "$tmp/cmdline-tools/bin/sdkmanager" --sdk_root="$ANDROID_SDK" "cmdline-tools;latest"; then
    # Put a moved copy back rather than leave the SDK without tools
    [ -d "$ANDROID_SDK/cmdline-tools/latest" ] || mv "$tmp/cmdline-tools" "$ANDROID_SDK/cmdline-tools/latest"
    rm -rf "$tmp"
    return 1
  fi
  rm -rf "$tmp"
}

android_cmdline_tools_managed() {
  android_sdkmanager --list_installed 2>/dev/null | grep -q '^ *cmdline-tools;latest '
}

# HTTP Toolkit - HTTP(S) interception/debugging proxy for app traffic.
# No apt repository: the .deb comes from the GitHub release.
httptoolkit_installed_version() {
  dpkg-query -W -f='${Status} ${Version}\n' httptoolkit 2>/dev/null \
    | awk '/install ok installed/ {print $4}'
}

httptoolkit_download_install() {
  local version="$1" arch tmp
  case "$(dpkg --print-architecture)" in
    amd64) arch="x64" ;;
    arm64) arch="arm64" ;;
    *) echo "HTTP Toolkit: unsupported architecture" >&2; return 1 ;;
  esac
  tmp="$(mktemp -d)"
  curl -sLo "$tmp/httptoolkit.deb" \
    "https://github.com/httptoolkit/httptoolkit-desktop/releases/download/v${version}/HttpToolkit-${version}-${arch}.deb"
  sudo apt install -y "$tmp/httptoolkit.deb"
  rm -rf "$tmp"
}

httptoolkit_install() {
  local latest
  latest="$(github_latest httptoolkit/httptoolkit-desktop)"
  echo "Installing HTTP Toolkit $latest..."
  httptoolkit_download_install "$latest"
}

httptoolkit_update() {
  local installed latest
  installed="$(httptoolkit_installed_version)"
  if [ -z "$installed" ]; then
    echo "HTTP Toolkit is not installed, skipping"
    return
  fi
  latest="$(github_latest httptoolkit/httptoolkit-desktop)"
  if [ -z "$latest" ]; then
    echo "HTTP Toolkit: could not fetch the latest version" >&2
  elif [ "$installed" != "$latest" ]; then
    echo "Updating HTTP Toolkit: $installed → $latest"
    httptoolkit_download_install "$latest"
  else
    log_ok "HTTP Toolkit is up to date ($installed)"
  fi
}

# scrcpy - mirror and control the phone's screen over adb (USB or wireless).
# The release is a self-contained build; it runs from ~/.local/share/scrcpy and
# finds scrcpy-server/adb next to its real path, so a symlink on $PATH is enough.
SCRCPY_DIR="$HOME/.local/share/scrcpy"

scrcpy_installed_version() {
  cat "$SCRCPY_DIR/.version" 2>/dev/null
}

scrcpy_download_install() {
  local version="$1" tmp
  if [ "$(uname -m)" != "x86_64" ]; then
    echo "scrcpy: no Linux release build for $(uname -m)" >&2
    return 1
  fi
  tmp="$(mktemp -d)"
  curl -sLo "$tmp/scrcpy.tar.gz" \
    "https://github.com/Genymobile/scrcpy/releases/download/v${version}/scrcpy-linux-x86_64-v${version}.tar.gz"
  mkdir "$tmp/scrcpy"
  if ! tar xzf "$tmp/scrcpy.tar.gz" -C "$tmp/scrcpy" --strip-components=1; then
    echo "scrcpy: download or unpack failed" >&2
    rm -rf "$tmp"
    return 1
  fi
  # Use the SDK's adb: two different adb versions kill each other's server,
  # which drops wireless debugging connections
  ln -sf "$ANDROID_SDK/platform-tools/adb" "$tmp/scrcpy/adb"
  echo "$version" >"$tmp/scrcpy/.version"

  rm -rf "$SCRCPY_DIR"
  mkdir -p "$(dirname "$SCRCPY_DIR")" ~/.local/bin
  mv "$tmp/scrcpy" "$SCRCPY_DIR"
  ln -sf "$SCRCPY_DIR/scrcpy" ~/.local/bin/scrcpy
  rm -rf "$tmp"
}

scrcpy_install() {
  local latest
  latest="$(github_latest Genymobile/scrcpy)"
  echo "Installing scrcpy $latest..."
  scrcpy_download_install "$latest"
}

scrcpy_update() {
  local installed latest
  installed="$(scrcpy_installed_version)"
  if [ -z "$installed" ]; then
    echo "scrcpy is not installed, skipping"
    return
  fi
  latest="$(github_latest Genymobile/scrcpy)"
  if [ -z "$latest" ]; then
    echo "scrcpy: could not fetch the latest version" >&2
  elif [ "$installed" != "$latest" ]; then
    echo "Updating scrcpy: $installed → $latest"
    scrcpy_download_install "$latest"
  else
    log_ok "scrcpy is up to date ($installed)"
  fi
}

# Kotlin LSP (JetBrains) for Neovim - see .config/nvim/lsp/kotlin_lsp.lua.
# Lives here rather than in 71-neovim-lsp.sh: it is ~375 MB (bundles a JDK)
# and only useful on machines doing Android/Kotlin work.
KOTLIN_LSP_DIR="$HOME/lsp/kotlin-lsp"

kotlin_lsp_installed_version() {
  # build.txt holds e.g. "ILS-271.3588.0"
  sed 's/^[A-Z]*-//' "$KOTLIN_LSP_DIR/build.txt" 2>/dev/null
}

kotlin_lsp_latest() {
  # Release tags look like "kotlin-lsp/v271.3588.0"
  local tag
  tag="$(github_latest Kotlin/kotlin-lsp)"
  echo "${tag##*/v}"
}

kotlin_lsp_download_install() {
  local version="$1" suffix="" tmp
  [ "$(uname -m)" = "aarch64" ] && suffix="-aarch64"
  mkdir -p ~/lsp
  # Unpack beside the target (not /tmp, often a small tmpfs) and swap it in
  # whole, so old jars never mix with new ones
  tmp="$(mktemp -d ~/lsp/.kotlin-lsp.XXXXXX)"
  curl -sLo "$tmp/kotlin-lsp.tar.gz" \
    "https://download.jetbrains.com/language-server/kotlin-server/${version}/kotlin-server-${version}${suffix}.tar.gz"
  mkdir "$tmp/kotlin-lsp"
  if ! tar xzf "$tmp/kotlin-lsp.tar.gz" -C "$tmp/kotlin-lsp" --strip-components=1; then
    echo "Kotlin LSP: download or unpack failed" >&2
    rm -rf "$tmp"
    return 1
  fi
  rm -rf "$KOTLIN_LSP_DIR"
  mv "$tmp/kotlin-lsp" "$KOTLIN_LSP_DIR"
  rm -rf "$tmp"
}

kotlin_lsp_install() {
  local latest
  latest="$(kotlin_lsp_latest)"
  echo "Installing Kotlin LSP $latest..."
  kotlin_lsp_download_install "$latest"
}

kotlin_lsp_update() {
  local installed latest
  installed="$(kotlin_lsp_installed_version)"
  if [ -z "$installed" ]; then
    echo "Kotlin LSP is not installed, skipping"
    return
  fi
  latest="$(kotlin_lsp_latest)"
  if [ -z "$latest" ]; then
    echo "Kotlin LSP: could not fetch the latest version" >&2
  elif [ "$installed" != "$latest" ]; then
    echo "Updating Kotlin LSP: $installed → $latest"
    kotlin_lsp_download_install "$latest"
  else
    log_ok "Kotlin LSP is up to date ($installed)"
  fi
}

android_install() {
  echo "Installing $PACKAGE_NAME..."
  sudo apt install -y openjdk-21-jdk unzip

  android_cmdline_tools_managed || android_bootstrap_cmdline_tools || return 1
  # Gradle downloads the matching platform and build tools on the first build;
  # system images for the emulator are downloaded by `avm create`
  android_sdkmanager "platform-tools" "emulator"

  httptoolkit_install
  scrcpy_install
  kotlin_lsp_install

  echo "✓ $PACKAGE_NAME installed successfully"
}

android_sdk_update() {
  if [ ! -x "$ANDROID_SDK/cmdline-tools/latest/bin/sdkmanager" ]; then
    echo "$PACKAGE_NAME is not installed, skipping"
    return
  fi

  echo "OpenJDK is managed by Ubuntu's apt"
  android_cmdline_tools_managed || android_bootstrap_cmdline_tools || return 1
  yes | android_sdkmanager --licenses >/dev/null
  android_sdkmanager --update
  log_ok "$PACKAGE_NAME packages are up to date"
}

android_update() {
  android_sdk_update
  httptoolkit_update
  scrcpy_update
  kotlin_lsp_update
}

main() {
  case "${1:-install}" in
    install) android_install ;;
    update)  android_update ;;
  esac
}

main "$@"
