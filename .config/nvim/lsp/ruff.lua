-- Override config from nvim-lspconfig
-- ruff (`ruff server`) handles linting, formatting and import sorting for
-- Python; basedpyright (lsp/basedpyright.lua) handles types and navigation.
vim.lsp.config("ruff", {
  on_attach = function(client)
    -- basedpyright's hover (types, docstrings) is the useful one; ruff's
    -- would only add a second popup section.
    client.server_capabilities.hoverProvider = false
  end,
})

return {}
