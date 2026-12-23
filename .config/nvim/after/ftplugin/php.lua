-- PSR-12 indentation (4 spaces) by default, so PHP files are formatted properly
-- without an .editorconfig in the project (see bin/init-php-project).
--
-- Precedence, lowest to highest:
--   1. these defaults
--   2. the indentation already used in the file (IndentDetect, autocmds.lua)
--   3. the project's .editorconfig, which Neovim applies after ftplugins
if not vim.b.indent_detected then
  vim.bo.expandtab = true
  vim.bo.shiftwidth = 4
  vim.bo.tabstop = 4
  vim.bo.softtabstop = 4
end
