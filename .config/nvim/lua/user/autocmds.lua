-- ============================================================================
-- IndentDetect — per-buffer indentation detection
-- Runs after each file is read. Scans the first 32 lines for leading
-- whitespace to determine whether the file uses tabs or spaces, and (for
-- spaces) what the indent width is. All settings are applied buffer-locally
-- so they don't affect the global defaults set in options.lua.
-- Sets b:indent_detected on success, so that ftplugins (which run later) can
-- provide per-language defaults without overriding the detected style.
-- ============================================================================
local indent_detect_group = vim.api.nvim_create_augroup("IndentDetect", { clear = true })
vim.api.nvim_create_autocmd("BufReadPost", {
  group = indent_detect_group,
  desc = "Auto-detect indentation (tabs vs spaces, indent width)",
  callback = function(event)
    local buf = event.buf

    -- Only run on normal file buffers; skip terminals, quickfix, help, etc.
    local bt = vim.bo[buf].buftype
    if bt ~= "" then
      return
    end

    local lines = vim.api.nvim_buf_get_lines(buf, 0, 32, false)

    local has_tabs = false
    local space_counts = {} -- leading-space lengths from each indented line

    for _, line in ipairs(lines) do
      -- A tab anywhere in the leading whitespace → treat the file as tab-indented
      local leading = line:match("^(\t+)")
      if leading then
        has_tabs = true
        break
      end

      -- Collect the length of leading spaces on this line. Docblock lines
      -- (" * foo") are skipped: they sit one column past the real indent and
      -- would always bring the GCD below down to 1.
      local spaces = line:match("^( +)")
      local is_docblock = spaces and #spaces % 2 == 1 and line:match("^ +%*")
      if spaces and not is_docblock then
        space_counts[#space_counts + 1] = #spaces
      end
    end

    if has_tabs then
      -- Tab-indented file: disable expandtab and let shiftwidth=0 defer to tabstop
      vim.bo[buf].expandtab = false
      vim.bo[buf].shiftwidth = 0 -- 0 means "use tabstop value"
      vim.b[buf].indent_detected = true
      return
    end

    -- Not enough data to decide — keep the global defaults from options.lua
    if #space_counts == 0 then
      return
    end

    -- The GCD of all leading-space counts gives the fundamental indent unit.
    -- e.g. counts {2,4,6} → GCD = 2 (2-space indent)
    --      counts {4,8,12} → GCD = 4 (4-space indent)
    local function gcd(a, b)
      while b ~= 0 do
        a, b = b, a % b
      end
      return a
    end

    local indent_width = space_counts[1]
    for i = 2, #space_counts do
      indent_width = gcd(indent_width, space_counts[i])
      if indent_width == 1 then
        break -- GCD can't go below 1; stop early
      end
    end

    -- A GCD of 1 usually means mixed or non-standard indentation; ignore it
    -- and keep the global defaults rather than setting shiftwidth=1.
    if indent_width < 2 then
      return
    end
    -- Cap at 8 to guard against pathological files with huge indent widths
    indent_width = math.min(indent_width, 8)

    vim.bo[buf].expandtab = true
    vim.bo[buf].shiftwidth = indent_width
    vim.bo[buf].tabstop = indent_width
    vim.bo[buf].softtabstop = indent_width
    vim.b[buf].indent_detected = true
  end,
})

-- ============================================================================
-- NoDiag — suppress diagnostics for specific file patterns
-- Avoids noise from vendor/ trees: third-party code that shouldn't be touched.
-- (.env files get Neovim's own `env` filetype, which no LSP attaches to.)
-- ============================================================================
local no_diag_group = vim.api.nvim_create_augroup("NoDiag", { clear = true })
vim.api.nvim_create_autocmd({ "BufEnter" }, {
  desc = "Disable diagnostics for specific files",
  pattern = { "*/vendor/*" },
  callback = function(event)
    vim.diagnostic.enable(false, { bufnr = event.buf })
  end,
  group = no_diag_group,
})

-- ============================================================================
-- YankHighlight — briefly flash yanked and pasted text
-- Uses Neovim's built-in highlight helper; no extra dependencies needed.
-- TextPutPost (put/paste) needs Neovim 0.13+. See `:help vim.hl.hl_op()`
-- ============================================================================
local highlight_group = vim.api.nvim_create_augroup("YankHighlight", { clear = true })
vim.api.nvim_create_autocmd({ "TextYankPost", "TextPutPost" }, {
  group = highlight_group,
  pattern = "*",
  callback = function()
    vim.hl.hl_op()
  end,
})

-- ============================================================================
-- ResizeSplits — equalise split sizes when the terminal window is resized
-- Iterates over all tabs so every split in every tab is rebalanced, then
-- returns to whichever tab was active before.
-- ============================================================================
local resize_group = vim.api.nvim_create_augroup("ResizeSplits", { clear = true })
vim.api.nvim_create_autocmd({ "VimResized" }, {
  group = resize_group,
  callback = function()
    local current_tab = vim.fn.tabpagenr()
    vim.cmd("tabdo wincmd =")
    vim.cmd("tabnext " .. current_tab)
  end,
})

-- ============================================================================
-- LastLoc — restore cursor to its last known position when reopening a file
-- The position is stored in the " mark by Neovim automatically. Skips
-- gitcommit buffers because the cursor should always start at line 1 there.
-- ============================================================================
local last_loc_group = vim.api.nvim_create_augroup("LastLoc", { clear = true })
vim.api.nvim_create_autocmd("BufReadPost", {
  group = last_loc_group,
  callback = function(event)
    local buf = event.buf
    local exclude = { "gitcommit" }

    -- Guard against running twice on the same buffer
    if vim.tbl_contains(exclude, vim.bo[buf].filetype) or vim.b[buf].lazyvim_last_loc then
      return
    end
    vim.b[buf].lazyvim_last_loc = true

    local mark = vim.api.nvim_buf_get_mark(buf, '"')
    local lcount = vim.api.nvim_buf_line_count(buf)
    -- Only jump if the saved mark is within the current file length
    if mark[1] > 0 and mark[1] <= lcount then
      pcall(vim.api.nvim_win_set_cursor, 0, mark)
    end
  end,
})

-- ============================================================================
-- SimpleSession — lightweight per-directory session management
-- Each directory has its own session file in ~/.local/state/nvim/sessions,
-- named after its path (/ becomes %). The session is restored automatically
-- when Neovim is opened in the same directory with no explicit file arguments.
-- The files are not kept in the project: a session is a script, so a cloned
-- repository could ship one and have it run on start.
-- The saved items are controlled by vim.opt.sessionoptions in options.lua.
-- ============================================================================
--
-- One-off instances skip sessions entirely (no restore, no save): a
-- `nvim somefile` — e.g. zsh edit-command-line or `crontab -e` with
-- EDITOR=nvim — must not overwrite the project's session with that single
-- buffer.
--
-- :restart / ZR (Neovim 0.13+) saves its own session to a temp file,
-- restarts Nvim with the same arguments *minus the files*, and restores
-- that session itself (see `:help :restart`). Hence:
--   - A restarted Nvim must not restore the project session as well. It
--     can't rely on argc() for that, since the file arguments are gone.
--   - The "one-off" flag must survive the restart. It is a capitalised
--     global holding a Number, which :mksession saves because
--     sessionoptions includes "globals" (a Lua boolean would not be saved).
--   - `:restart!` (or ZR with a count) carries no session, so the flag can't
--     be known: treat it as one-off so it can't clobber the project session.
local session_group = vim.api.nvim_create_augroup("SimpleSession", { clear = true })

local session_dir = vim.fn.stdpath("state") .. "/sessions"

local function session_file()
  return session_dir .. "/" .. vim.fn.getcwd():gsub("/", "%%") .. ".vim"
end

-- Decided once at startup: the argument list can change later (:args, :next).
if vim.fn.argc(-1) > 0 or vim.v.startreason == "restart!" then
  vim.g.SimpleSessionSkip = 1
end

vim.api.nvim_create_autocmd("VimLeavePre", {
  group = session_group,
  desc = "Save session on exit",
  callback = function()
    -- Read at exit time: after a :restart the flag comes back from the
    -- restored session, which is sourced after startup.
    if vim.g.SimpleSessionSkip == 1 then
      return
    end

    vim.fn.mkdir(session_dir, "p")

    local ok, err = pcall(vim.cmd, "mksession! " .. vim.fn.fnameescape(session_file()))
    if not ok then
      vim.notify("Failed to save session: " .. tostring(err), vim.log.levels.ERROR)
    end
  end,
})

vim.api.nvim_create_autocmd("VimEnter", {
  group = session_group,
  desc = "Restore session on start",
  nested = true, -- allow other autocmds (e.g. LSP attach) to fire during source
  callback = function()
    -- Not for one-off instances (files passed on the command line, e.g.
    -- `nvim foo.lua`), nor after a :restart, which restores its own session.
    if vim.g.SimpleSessionSkip == 1 or vim.v.startreason == "restart" then
      return
    end

    local file = session_file()
    if vim.fn.filereadable(file) == 1 then
      local ok, err = pcall(vim.cmd, "source " .. vim.fn.fnameescape(file))
      if not ok then
        vim.notify("Failed to load session: " .. tostring(err), vim.log.levels.WARN)
      end
    end
  end,
})

-- ============================================================================
-- CloseWithQ — map `q` to close ephemeral/read-only windows
-- Many UI windows (help, quickfix, fugitive, etc.) don't need a full :quit
-- workflow. This makes pressing `q` close them and delete the buffer cleanly.
-- ============================================================================
local close_with_q = vim.api.nvim_create_augroup("CloseWithQ", { clear = true })
vim.api.nvim_create_autocmd("FileType", {
  group = close_with_q,
  pattern = {
    "checkhealth",
    "fugitive",
    "fugitiveblame",
    "gitsigns-blame",
    "help",
    "lspinfo",
    "neotest-output",
    "neotest-output-panel",
    "neotest-summary",
    "notify",
    "qf",
    "startuptime",
    "tsplayground",
  },
  callback = function(event)
    vim.bo[event.buf].buflisted = false
    -- vim.schedule defers keymap creation until after the buffer is fully
    -- initialised, avoiding race conditions with filetype plugins.
    vim.schedule(function()
      vim.keymap.set("n", "q", function()
        vim.cmd("close")
        pcall(vim.api.nvim_buf_delete, event.buf, { force = true })
      end, {
        buf = event.buf,
        silent = true,
        desc = "Quit buffer",
      })
    end)
  end,
})

-- ============================================================================
-- MarkdownWrap — enable word wrap for markdown files
-- ============================================================================
local markdown_wrap_group = vim.api.nvim_create_augroup("MarkdownWrap", { clear = true })
vim.api.nvim_create_autocmd("FileType", {
  group = markdown_wrap_group,
  pattern = "markdown",
  callback = function()
    vim.opt_local.wrap = true
  end,
})

-- ============================================================================
-- FixJsonConceal — keep JSON files readable
-- Neovim's default conceallevel hides quotes around JSON keys/values, which
-- makes files hard to edit. Force it to 0 for all JSON variants.
-- ============================================================================
local fix_json_conceal = vim.api.nvim_create_augroup("FixJsonConceal", { clear = true })
vim.api.nvim_create_autocmd("FileType", {
  group = fix_json_conceal,
  pattern = { "json", "jsonc", "json5" },
  callback = function()
    vim.opt_local.conceallevel = 0
  end,
})
