-- Override config from nvim-lspconfig
vim.lsp.config("gopls", {
  settings = {
    gopls = {
      -- Stricter gofmt (built into gopls; no separate binary needed).
      -- Used by <leader>cf through conform's LSP fallback.
      gofumpt = true,
      -- Extra analyzers from staticcheck (simplifications, bugs, style)
      staticcheck = true,
      -- gopls sends no inlay hints unless categories are enabled here
      -- (hints themselves are turned on globally in user/lsp.lua)
      hints = {
        assignVariableTypes = true,
        compositeLiteralFields = true,
        constantValues = true,
        functionTypeParameters = true,
        parameterNames = true,
        rangeVariableTypes = true,
      },
    },
  },
})

return {}
