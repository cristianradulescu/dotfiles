local function preview(focus)
  local cmd = {
    "mdview",
    "--window",
    "nvim-" .. vim.fn.getpid(),
    "--line",
    tostring(vim.api.nvim_win_get_cursor(0)[1]),
  }
  if focus then
    table.insert(cmd, "--focus")
  end
  table.insert(cmd, vim.fn.expand("%:p"))
  vim.fn.jobstart(cmd, { detach = true })
end

vim.keymap.set("n", "<leader>mp", function()
  vim.cmd("silent update") -- save, so the preview shows the latest text
  vim.g.mdview_preview = true
  preview(true)
end, { buffer = true, desc = "Preview in mdview" })

local group = vim.api.nvim_create_augroup("mdview_preview", { clear = false })
vim.api.nvim_clear_autocmds({ group = group, buffer = 0 })
vim.api.nvim_create_autocmd("BufEnter", {
  group = group,
  buffer = 0,
  callback = function()
    if vim.g.mdview_preview then
      preview(false)
    end
  end,
})
