-- Override config from nvim-lspconfig
vim.lsp.config("rust_analyzer", {
  settings = {
    ["rust-analyzer"] = {
      -- Run clippy instead of `cargo check` on save, so lint warnings show
      -- up as diagnostics alongside compiler errors.
      check = {
        command = "clippy",
      },
    },
  },
})

return {}
