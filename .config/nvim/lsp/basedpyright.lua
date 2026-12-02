-- Override config from nvim-lspconfig (merged over its settings)
-- basedpyright handles types, hover and navigation; ruff (lsp/ruff.lua)
-- handles linting, formatting and import sorting.
vim.lsp.config("basedpyright", {
  settings = {
    basedpyright = {
      -- Leave import sorting to ruff
      disableOrganizeImports = true,
      analysis = {
        -- basedpyright's own default ("recommended") reports a lot of
        -- strictness noise; "standard" matches pyright. A project's
        -- pyproject.toml / pyrightconfig.json still takes precedence.
        typeCheckingMode = "standard",
      },
    },
  },
})

return {}
