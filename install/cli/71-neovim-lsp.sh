#!/usr/bin/env bash

# Neovim LSP servers and tools

PACKAGE_NAME="Neovim LSP Servers"

lsp_clone_or_pull() {
  local repo="$1" dir="$2"
  if [ ! -d "$dir" ]; then
    git clone "$repo" "$dir"
  fi
  cd "$dir" && git pull
}

# Link the Node-based servers' binaries into ~/lsp/bin (on $PATH). Called on
# install and update, so servers added here get linked on existing machines.
lsp_link_node_servers() {
  local bin
  for bin in \
    intelephense \
    bash-language-server \
    twiggy-language-server \
    vscode-json-language-server \
    vscode-html-language-server \
    vscode-css-language-server \
    vscode-eslint-language-server \
    sql-language-server \
    tsgo; do
    ln -sf ~/lsp/node_modules/.bin/"$bin" ~/lsp/bin/
  done
}

# Symfony language server, built from source. Called on install and update, so
# existing machines get it on their next update. The parser extension is rebuilt
# every time: it only loads in the PHP version it was built with.
lsp_symfony() {
  if ! php -r 'exit(PHP_VERSION_ID >= 80401 ? 0 : 1);' 2>/dev/null; then
    log_info "Symfony Language Server needs PHP 8.4.1+, skipping"
    return 0
  fi

  # phpize, for the tree-sitter extension
  is_installed phpize || sudo apt install -y php-dev

  lsp_clone_or_pull https://github.com/symfony/language-tools ~/lsp/language-tools \
    && composer install --no-dev --optimize-autoloader \
    && composer tree-sitter:build \
    && ln -sf ~/lsp/language-tools/bin/symfony-lsp ~/lsp/bin/
  cd ~
}

lsp_install() {
  mkdir -p ~/lsp/bin

  # [LSP] Phpactor
  section "Installing Phpactor..."
  lsp_clone_or_pull https://github.com/phpactor/phpactor ~/lsp/phpactor
  composer install --no-dev --optimize-autoloader
  ln -sf ~/lsp/phpactor/bin/phpactor ~/lsp/bin/
  cd ~

  # [LSP] Symfony
  section "Installing Symfony Language Server..."
  lsp_symfony

  # [LSP] LuaLS
  section "Installing Lua Language Server..."
  local LUALS_VERSION
  if LUALS_VERSION=$(github_latest LuaLS/lua-language-server); then
    curl -sLo /tmp/luals.tar.gz "https://github.com/LuaLS/lua-language-server/releases/download/${LUALS_VERSION}/lua-language-server-${LUALS_VERSION}-linux-x64.tar.gz"
    mkdir -p ~/lsp/lua-language-server
    tar xfp /tmp/luals.tar.gz -C ~/lsp/lua-language-server
    ln -sf ~/lsp/lua-language-server/bin/lua-language-server ~/lsp/bin/
    rm -f /tmp/luals.tar.gz
  fi

  # [LSP] Node-based language servers
  section "Installing Node-based language servers..."
  cd ~/lsp
  npm i intelephense \
    bash-language-server \
    twiggy-language-server \
    vscode-langservers-extracted \
    sql-language-server \
    @typescript/native-preview
  lsp_link_node_servers
  cd ~

  # [LSP] DockerLS
  section "Installing Docker Language Server..."
  go install github.com/docker/docker-language-server/cmd/docker-language-server@latest

  # [LSP] YAMLLS
  section "Installing YAML Language Server..."
  lsp_clone_or_pull https://github.com/redhat-developer/yaml-language-server ~/lsp/yaml-language-server
  npm install && npm run build
  ln -sf ~/lsp/yaml-language-server/bin/yaml-language-server ~/lsp/bin/
  cd ~

  # [LSP] lemminx (XML)
  section "Installing XML Language Server..."
  local LEMMINX_VERSION
  if LEMMINX_VERSION=$(github_latest redhat-developer/vscode-xml); then
    curl -sLo /tmp/lemminx.zip "https://github.com/redhat-developer/vscode-xml/releases/download/${LEMMINX_VERSION}/lemminx-linux-x86_64.zip"
    mkdir -p ~/lsp/lemminx && unzip -o /tmp/lemminx.zip -d ~/lsp/lemminx
    rm -f /tmp/lemminx.zip
    ln -sf ~/lsp/lemminx/lemminx-linux-x86_64 ~/lsp/bin/lemminx
  fi

  # [LSP] php-diagls
  section "Installing PHP Diagnostics Language Server..."
  lsp_clone_or_pull https://github.com/cristianradulescu/php-diagls ~/lsp/php-diagls
  make build
  ln -sf ~/lsp/php-diagls/php-diagls ~/lsp/bin/
  cd ~

  # [LSP] phpantom
  section "Installing phpantom Language Server..."
  local PHPANTOM_VERSION
  if PHPANTOM_VERSION=$(github_latest PHPantom-dev/phpantom_lsp); then
    curl -sLo /tmp/phpantom.tar.gz "https://github.com/PHPantom-dev/phpantom_lsp/releases/download/${PHPANTOM_VERSION}/phpantom_lsp-x86_64-unknown-linux-gnu.tar.gz"
    mkdir -p ~/lsp/phpantom
    tar xfp /tmp/phpantom.tar.gz -C ~/lsp/phpantom
    ln -sf ~/lsp/phpantom/phpantom_lsp ~/lsp/bin/
    rm -f /tmp/phpantom.tar.gz
  fi


  # [LSP] Python: basedpyright (types) + ruff (lint, format, imports)
  section "Installing Python language servers (basedpyright, ruff)..."
  pipx install --force basedpyright
  pipx install --force ruff

  # [FORMATTER] djlint, sqlfluff, lsp-devtools
  section "Installing Python formatters (djlint, sqlfluff, lsp-devtools)..."
  pipx install --force djlint
  # pipx install --force sqlfluff
  pipx install --force git+https://github.com/cristianradulescu/sqlfluff.git
  pipx install --force lsp-devtools

  # [FORMATTER] Stylua
  section "Installing Stylua..."
  cargo install stylua

  # [TREESITTER]
  section "Installing tree-sitter-cli..."
  cargo install --locked tree-sitter-cli

  log_ok "$PACKAGE_NAME installed successfully"
}

lsp_update() {
  # Git-based servers: pull + rebuild
  section "Updating Phpactor..."
  cd ~/lsp/phpactor && git pull && composer install --no-dev --optimize-autoloader && cd ~

  section "Updating Symfony Language Server..."
  lsp_symfony

  section "Updating YAML Language Server..."
  cd ~/lsp/yaml-language-server && git pull && npm install && npm run build && cd ~

  section "Updating PHP Diagnostics Language Server..."
  cd ~/lsp/php-diagls && git pull && make build && cd ~

  # LuaLS: re-download latest
  section "Updating Lua Language Server..."
  local LUALS_VERSION
  if LUALS_VERSION=$(github_latest LuaLS/lua-language-server); then
    curl -sLo /tmp/luals.tar.gz "https://github.com/LuaLS/lua-language-server/releases/download/${LUALS_VERSION}/lua-language-server-${LUALS_VERSION}-linux-x64.tar.gz"
    mkdir -p ~/lsp/lua-language-server
    tar xfp /tmp/luals.tar.gz -C ~/lsp/lua-language-server
    rm -f /tmp/luals.tar.gz
  fi

  # lemminx: re-download latest
  section "Updating XML Language Server..."
  local LEMMINX_VERSION
  if LEMMINX_VERSION=$(github_latest redhat-developer/vscode-xml); then
    curl -sLo /tmp/lemminx.zip "https://github.com/redhat-developer/vscode-xml/releases/download/${LEMMINX_VERSION}/lemminx-linux-x86_64.zip"
    mkdir -p ~/lsp/lemminx
    unzip -o /tmp/lemminx.zip -d ~/lsp/lemminx/
    rm -f /tmp/lemminx.zip
  fi

  # [LSP] phpantom
  section "Updating phpantom Language Server..."
  local PHPANTOM_VERSION
  if PHPANTOM_VERSION=$(github_latest PHPantom-dev/phpantom_lsp); then
    curl -sLo /tmp/phpantom.tar.gz "https://github.com/PHPantom-dev/phpantom_lsp/releases/download/${PHPANTOM_VERSION}/phpantom_lsp-x86_64-unknown-linux-gnu.tar.gz"
    tar xfp /tmp/phpantom.tar.gz -C ~/lsp/phpantom
    rm -f /tmp/phpantom.tar.gz
  fi

  # Node-based servers: npm update
  section "Updating Node-based language servers..."
  cd ~/lsp && npm update --ignore-scripts && cd ~
  lsp_link_node_servers

  # DockerLS: re-install via Go
  section "Updating Docker Language Server..."
  go install github.com/docker/docker-language-server/cmd/docker-language-server@latest

  # Python language servers (installed on first update if missing)
  section "Updating Python language servers (basedpyright, ruff)..."
  pipx upgrade basedpyright || pipx install basedpyright
  pipx upgrade ruff || pipx install ruff

  # Python formatters
  section "Updating Python formatters (djlint, sqlfluff, lsp-devtools)..."
  pipx upgrade djlint
  echo "Updating sqlfluff..."
  #pipx upgrade sqlfluff
  pipx reinstall sqlfluff
  echo "Updating lsp-devtool..."
  pipx upgrade lsp-devtools

  # Stylua
  section "Updating Stylua..."
  cargo install stylua

  # [TREESITTER]
  section "Updating tree-sitter-cli..."
  cargo install --locked tree-sitter-cli

  log_ok "$PACKAGE_NAME updated successfully"
}

main() {
  case "${1:-install}" in
    install) lsp_install ;;
    update)  lsp_update ;;
  esac
}

main "$@"
