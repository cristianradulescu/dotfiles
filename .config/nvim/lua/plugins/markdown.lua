-- render-markdown.nvim — rich in-buffer Markdown rendering
-- Replaces raw Markdown syntax with styled visual elements (headings,
-- code blocks, tables, checkboxes) without modifying the underlying text.
--
-- Active in three contexts:
--   markdown           regular .md files
--   blink-cmp-documentation  completion documentation popups
return {
  {
    "MeanderingProgrammer/render-markdown.nvim",
    opts = {
      enabled = false,
      -- Keep Neovim's own hiding of the ``` lines in popups. The plugin turns it
      -- off when it loads, even while its rendering is disabled.
      patterns = { markdown = { disable = false } },
    },
    ft = { "markdown", "blink-cmp-documentation" },

    keys = {
      {
        "<leader>md",
        function()
          require("render-markdown").buf_toggle()
        end,
        desc = "Markdown - Toggle buffer formatting",
      },
      {
        "<leader>mD",
        function()
          require("render-markdown").toggle()
        end,
        desc = "Markdown - Toggle global formatting",
      },
    },
  },
}
