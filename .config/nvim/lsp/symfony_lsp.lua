-- Override config from nvim-lspconfig: https://github.com/symfony/language-tools
-- It runs next to a PHP language server and asks before it runs the application. To answer that
-- for a project, set init_options.workspaceTrust in its .nvim.lua.
vim.lsp.config("symfony_lsp", {
  cmd = { vim.fn.expand("~/lsp/language-tools/bin/symfony-lsp") },
  -- Only Symfony applications. The default also has .git, and the server is for YAML, JSON and
  -- TypeScript too, so it would start in nearly every repository.
  root_markers = { "symfony.lock" },
})

return {}
