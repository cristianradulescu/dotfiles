-- Override config from nvim-lspconfig: https://github.com/symfony/language-tools
vim.lsp.config("symfony_lsp", {
  cmd = { vim.fn.expand("~/lsp/language-tools/bin/symfony-lsp") },
  root_markers = { "symfony.lock" },
})

return {}
