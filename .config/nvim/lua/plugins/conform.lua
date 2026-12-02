-- conform.nvim — formatter dispatcher
-- Runs external formatters per filetype and falls back to the LSP formatter
-- when no dedicated tool is configured (lsp_format = "fallback" in the keymap).
-- If neither is available, the keymap re-indents with `=` instead.
-- vim.opt.formatexpr is pointed at conform in options.lua so that `gq` also
-- uses it.
--
-- Formatters used:
--   lua  → stylua
--   sql  → sqlfluff (MySQL dialect; the local fork adds SHOW statement
--          support, installed via `pipx install --editable ~/Development/sqlfluff`)
--   twig → djlint
--   json → jq
--   js/ts/jsx/tsx, css/scss/less, html → prettier, only in projects with a
--          Prettier config (.prettierrc*, prettier.config.*, or a "prettier"
--          key in package.json); elsewhere the LSP formatter is used
-- Hardcoded fallback .sqlfluff, used when a project doesn't provide its own.
local fallback_sqlfluff_config = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":h") .. "/conform/.sqlfluff"

return {
  "stevearc/conform.nvim",
  event = "BufReadPost",
  config = function()
    require("conform").setup({
      formatters = {
        -- Override sqlfluff defaults: use the project's own .sqlfluff if one is
        -- found upward from the buffer, else fall back to a hardcoded config,
        -- and allow running without a project-level .sqlfluff config file.
        sqlfluff = {
          args = function(_, ctx)
            local project_config = vim.fs.find(".sqlfluff", { upward = true, path = ctx.dirname })[1]
            return { "format", "--config", project_config or fallback_sqlfluff_config, "-" }
          end,
          require_cwd = false,
        },

        -- Only run Prettier where the project configures it. Without a
        -- config conform treats it as unavailable, so <leader>cf falls back
        -- to the LSP formatter (tsc, cssls, html). conform resolves the
        -- project's node_modules/.bin/prettier before a global one.
        prettier = {
          require_cwd = true,
        },
      },

      formatters_by_ft = {
        lua  = function() return { "stylua" } end,
        sql  = function() return { "sqlfluff" } end,
        twig = function() return { "djlint" } end,
        json = function() return { "jq" } end,
        javascript      = function() return { "prettier" } end,
        javascriptreact = function() return { "prettier" } end,
        typescript      = function() return { "prettier" } end,
        typescriptreact = function() return { "prettier" } end,
        css             = function() return { "prettier" } end,
        scss            = function() return { "prettier" } end,
        less            = function() return { "prettier" } end,
        html            = function() return { "prettier" } end,
        -- php = function() return { "php_cs_fixer" } end,
      },
    })
  end,

  keys = {
    {
      "<leader>cf",
      function()
        -- async = false: block until formatting completes before returning
        -- lsp_format = "fallback": use the LSP formatter when no conform formatter matches
        -- timeout_ms: conform's sync path defaults to 1000ms, too tight for
        -- some formatters' cold start; only the value passed here applies
        -- (a per-formatter timeout_ms config has no effect on the sync path).
        local formatted = require("conform").format({ async = false, lsp_format = "fallback", quiet = false, timeout_ms = 10000 })

        -- No formatter or LSP formatter available (e.g. plain PHP projects):
        -- re-indent with `=` instead, which follows indentexpr and the
        -- shiftwidth/expandtab set by .editorconfig. Visual mode re-indents
        -- the selection only, otherwise the whole buffer.
        if not formatted then
          if vim.fn.mode():match("^[vV\22]") then
            vim.cmd("normal! =")
          else
            local view = vim.fn.winsaveview()
            vim.cmd("normal! gg=G")
            vim.fn.winrestview(view)
          end
        end
      end,
      mode = "",
      desc = "Format code (with Conform)",
    },
  },
}
