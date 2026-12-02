vim.lsp.config("jsonls", {
  -- Lazy-load schemastore when the server starts. before_init is the native
  -- vim.lsp hook (on_new_config was nvim-lspconfig's legacy one and is ignored).
  -- Mutate settings in place: the client already holds a reference to the
  -- same table and sends it via workspace/didChangeConfiguration.
  before_init = function(_, config)
    config.settings.json.schemas = config.settings.json.schemas or {}
    vim.list_extend(config.settings.json.schemas, require("schemastore").json.schemas())
  end,
  settings = {
    json = {
      format = {
        enable = true,
      },
      validate = { enable = true },
    },
  },
})

return {}
