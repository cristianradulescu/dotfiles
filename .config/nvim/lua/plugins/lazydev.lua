-- lazydev.nvim — LuaLS workspace integration for editing the Neovim config
-- Only active for Lua filetypes. Automatically adds the Neovim runtime, plugin
-- sources, and lazy.nvim type definitions to the LuaLS workspace libraries so
-- that `vim.*` APIs and plugin modules get full autocompletion and type hints.
return {
  "folke/lazydev.nvim",
  ft   = "lua",
  opts = {},
}
