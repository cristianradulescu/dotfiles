-- lsp.lua — LSP server enablement and global LSP behaviour
--
-- Server configuration files live in lsp/*.lua and use the Neovim 0.11+
-- native vim.lsp.config() / vim.lsp.enable() API. This file calls
-- vim.lsp.enable() for each server that should be active.
--
-- PHP LSP servers are controlled separately by the vim.g.php_lsp feature flag
-- (set in options.lua) so they can be swapped without editing this file.
-- Options: "intelephense", "phpactor" (or both simultaneously).
--
-- Servers without a hand-written lsp/*.lua config file (bashls, gopls, tsgo,
-- etc.) inherit their default cmd / root_markers / filetypes from nvim-lspconfig's
-- built-in catalogue (see plugins/nvim-lspconfig.lua).
--
-- LspAttach autocmds
-- Two separate augroups handle different concerns on attach:
--
--   lsp_on_attach
--     - Registers the :PhpactorReindex command when phpactor attaches, which
--       triggers a full workspace reindex (useful after composer updates).
--
--   lsp_document_highlight
--     - When the attached server supports documentHighlight, sets up
--       CursorHold/CursorHoldI to highlight all references to the symbol
--       under the cursor, and CursorMoved to clear them (in a per-buffer
--       augroup, so re-attaching doesn't duplicate them).
--       CursorHold fires after vim.opt.updatetime ms of inactivity (250 ms).
--
-- Inlay hints are enabled globally for every server that supports them.
--
-- Diagnostics display
--   virtual_text   enabled — show the message inline at the end of the line
--   virtual_lines  disabled — don't use the multi-line virtual-lines style
--   float          when multiple diagnostics share a line, prefix each with
--                  "i/total:" so they are individually identifiable

-- ============================================================================
-- Server enablement
-- ============================================================================

vim.lsp.enable({
  "bashls",
  "lua_ls",
  "twiggy_language_server",
  "docker_language_server",  -- Dockerfile, Compose (yaml.docker-compose) and Bake files
  -- "sqlls",  -- disabled: sqlfluff (via conform) is used for SQL files instead
  "tsc",
  "eslint",  -- only attaches where an ESLint config file exists
  "html",
  "cssls",
  "yamlls",
  "jsonls",
  "lemminx",  -- XML
  "gopls",
  "rust_analyzer",
  "php-diagls",
  "basedpyright",  -- Python: types, hover, navigation
  "ruff",       -- Python: lint, format, imports
  "symfony_lsp",  -- Symfony: services, routes, Twig templates; next to a PHP server
})

-- Kotlin: only on machines with the Android setup (install/optional/android.sh)
if vim.fn.executable(vim.fn.expand("~/lsp/kotlin-lsp/bin/intellij-server")) == 1 then
  vim.lsp.enable("kotlin_lsp")
end

-- Enable PHP LSP server(s) selected via the feature flag in options.lua
for _, server in ipairs(vim.g.php_lsp) do
  vim.lsp.enable(server)
end

-- ============================================================================
-- LspAttach — per-client setup
-- ============================================================================

vim.api.nvim_create_autocmd("LspAttach", {
  group    = vim.api.nvim_create_augroup("lsp_on_attach", {}),
  callback = function(args)
    local client = vim.lsp.get_client_by_id(args.data.client_id)
    if not client then
      return
    end

    -- Phpactor-specific: expose a command to trigger a full workspace reindex.
    -- Useful after running composer install/update in a PHP project.
    if client.name == "phpactor" then
      vim.api.nvim_buf_create_user_command(args.buf, "PhpactorReindex", function(_)
        vim.notify("LSP: Starting Phpactor reindexing")
        vim.lsp.buf_notify(args.buf, "phpactor/indexer/reindex", {})
      end, { desc = "Phpactor: reindex workspace" })
    end

    -- Signature help: use the built-in insert-mode <C-s> (Neovim 0.11+).
    -- A normal-mode <C-k> map here would shadow the global <C-k>
    -- "go to upper window" mapping from keymaps.lua in every LSP buffer.
  end,
})

-- Inlay hints (parameter names, inferred types) for every server that
-- supports them. Toggle at runtime with
-- :lua vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled())
vim.lsp.inlay_hint.enable(true)

-- Linked editing (Neovim 0.12+): while renaming one side of a linked range,
-- e.g. an opening HTML/XML tag, the other side (the closing tag) is edited
-- with it. Only active for servers that support
-- textDocument/linkedEditingRange.
vim.lsp.linked_editing_range.enable(true)

-- On-type formatting (Neovim 0.12+): after typing a server-defined trigger
-- character (usually <CR>), the server may adjust the text just typed:
--   lua_ls  reformats the line just finished ({a=1} -> { a = 1 })
--   yamlls  indents the new line after a `key:` line
-- Only active for servers that support textDocument/onTypeFormatting.
vim.lsp.on_type_formatting.enable(true)

-- ============================================================================
-- LspAttach — document highlight
-- Highlights all occurrences of the symbol under the cursor after the cursor
-- has been idle for updatetime ms. Cleared as soon as the cursor moves.
-- Only registered when the server advertises the documentHighlight capability.
-- ============================================================================

vim.api.nvim_create_autocmd("LspAttach", {
  group    = vim.api.nvim_create_augroup("lsp_document_highlight", {}),
  callback = function(args)
    local client = vim.lsp.get_client_by_id(args.data.client_id)
    if not client or not client.server_capabilities.documentHighlightProvider then
      return
    end

    -- One augroup per buffer, cleared on every attach, so a second
    -- highlight-capable server or an :lsp restart doesn't stack duplicates.
    local group = vim.api.nvim_create_augroup("lsp_document_highlight_" .. args.buf, { clear = true })

    vim.api.nvim_create_autocmd({ "CursorHold", "CursorHoldI" }, {
      group    = group,
      buf      = args.buf,
      desc     = "Highlight references to symbol under cursor",
      callback = function(ev)
        -- The server may have detached since this autocmd was created
        if #vim.lsp.get_clients({ bufnr = ev.buf, method = "textDocument/documentHighlight" }) > 0 then
          vim.lsp.buf.document_highlight()
        end
      end,
    })

    vim.api.nvim_create_autocmd("CursorMoved", {
      group    = group,
      buf      = args.buf,
      desc     = "Clear symbol highlight references",
      callback = function()
        vim.lsp.buf.clear_references()
      end,
    })
  end,
})

-- ============================================================================
-- Diagnostics display
-- ============================================================================

vim.diagnostic.config({
  virtual_lines = false,  -- single-line virtual text is less visually noisy
  virtual_text  = true,

  float = {
    source = true,  -- show the source server name (e.g. "phpactor") in the popup
    header = "",
    -- When multiple diagnostics share a line, prefix each entry with "i/total:"
    -- so they can be individually identified in the floating window.
    prefix = function(_, i, total)
      if total > 1 then
        return i .. "/" .. total .. ": ", ""
      end
      return "", ""
    end,
  },
})
