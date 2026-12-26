-- fzf-lua — fuzzy finder for files, buffers, grep, LSP, and more
-- Active when vim.g.picker == "FzfLua" (set in options.lua).
--
-- All picker keymaps are registered through user.keymaps-picker so that the
-- same logical bindings work regardless of which picker backend is active.
--
-- ui_select overrides vim.ui.select so that code actions and other
-- select prompts also use fzf-lua's floating window.
return {
  "ibhagwan/fzf-lua",
  cond = function()
    return vim.g.picker == "FzfLua"
  end,
  opts = {
    -- Defaults for every picker; the ones below only override what differs.
    winopts = {
      -- Preview below the list, so both have the full width: long paths, grep
      -- matches and diagnostic messages stay readable.
      preview = { layout = "vertical" },

      -- terminal.lua maps <C-h/j/k/l> in every terminal buffer to jump between
      -- splits, which would leave the picker open and unfocused. Send the keys
      -- to fzf instead (<C-j>/<C-k> move down/up in the list).
      on_create = function(e)
        for _, key in ipairs({ "<C-h>", "<C-j>", "<C-k>", "<C-l>" }) do
          vim.keymap.set("t", key, key, { buf = e.bufnr, nowait = true })
        end
      end,
    },

    -- <C-q> sends all the results to the quickfix list (<A-q> only the ones
    -- selected with <Tab>). With a single result it opens the file.
    -- The leading `true` keeps fzf-lua's default binds.
    keymap = {
      fzf = { true, ["ctrl-q"] = "select-all+accept" },
    },

    -- Recent files: hide the preview panel (speeds up the picker) and limit
    -- results to files under the current working directory. Include the files
    -- opened since Neovim started, which are left out by default.
    oldfiles = {
      winopts = { preview = { hidden = true } },
      cwd_only = true,
      include_current_session = true,
    },

    -- File picker: hide preview by default; show full relative paths.
    files = {
      winopts      = { preview = { hidden = true } },
      path_shorten = false,
    },

    -- Buffer picker: hide preview and restrict to the current project.
    buffers = {
      winopts  = { preview = { hidden = true } },
      cwd_only = true,
    },

    -- Grep: fzf-lua's own rg_opts are used. Setting rg_opts replaces them all,
    -- including the `-e` that lets a query start with a dash ("->findBy") and
    -- --smart-case (mirrors vim's ignorecase + smartcase options).
    -- Live grep takes globs after " -- ", e.g. "findBy -- *.php !tests/".

    -- Git status: preview on the right. The file list is narrow, and the diff
    -- gets the full height.
    git = {
      status = {
        winopts = { preview = { layout = "horizontal" } },
      },
    },

    -- LSP pickers.
    -- Code actions use the `delta` pager for syntax-highlighted diffs when
    -- delta is installed; falls back to the default previewer otherwise.
    -- Workspace symbols: match the query against the symbol only. By default fzf
    -- searches the file path too, and scrolls the line to a match in the path, which
    -- cuts off the name ("··ruct" for "__construct"). Only used after <C-g>
    -- switches from the live query to fuzzy search.
    lsp = {
      workspace_symbols = {
        fzf_opts = { ["--nth"] = "1" },
      },
      code_actions = {
        previewer = vim.fn.executable("delta") == 1 and "codeaction_native" or nil,
      },
    },

    -- Replace vim.ui.select with fzf-lua for all generic select prompts.
    -- Code-action prompts get a taller window with a diff preview pane;
    -- prompts with a preview (`preview_item`) a large window with it beside the list;
    -- all other prompts get a compact window sized to the number of items.
    --
    -- `fzf_opts` holds the options the vim.ui.select caller passed (prompt,
    -- kind, format_item, preview_item, ...); the returned table is merged over
    -- them. Three tables are merged, later wins: the base one (every prompt),
    -- then exactly one of the per-prompt branches below, picked by the
    -- `cond and {...} or cond and {...} or {...}` chain (first match wins).
    ui_select = function(fzf_opts, items)
      return vim.tbl_deep_extend("force", fzf_opts, {
        -- Every prompt: an empty fzf prompt line, and the caller's prompt
        -- (without its trailing ":") as the centred window title instead.
        prompt = " ",
        winopts = {
          title     = " " .. vim.trim((fzf_opts.prompt or "Select"):gsub("%s*:%s*$", "")) .. " ",
          title_pos = "center",
        },
      }, fzf_opts.kind == "codeaction" and {
        -- LSP code actions: the list on top, a 15-row diff preview below it.
        winopts = {
          layout = "vertical",
          -- Height: number of items + 4 rows of chrome + 16 rows for the
          -- preview pane, capped at 80 % of the screen.
          height  = math.floor(math.min(vim.o.lines * 0.8 - 16, #items + 4) + 0.5) + 16,
          width   = 0.5,
          preview = { layout = "vertical", vertical = "down:15,border-top" },
        },
      } or fzf_opts.preview_item ~= nil and {
        -- Prompts that offer a preview (vim.ui.select's `preview_item`, e.g.
        -- abcql's query history): a large window whatever the number of
        -- entries, the list on the left, the preview on the right.
        winopts = {
          width   = 0.8,
          height  = 0.8,
          preview = { layout = "horizontal", horizontal = "right:55%" },
        },
      } or {
        -- Every other prompt (a plain list, no preview pane): half the
        -- screen wide, as tall as its items + 4 rows of chrome, capped at
        -- 80 % of the screen.
        winopts = {
          width  = 0.5,
          height = math.floor(math.min(vim.o.lines * 0.8, #items + 4) + 0.5),
        },
      })
    end,
  },

  config = function(_, opts)
    local fzflua = require("fzf-lua")
    fzflua.setup(opts)

    if vim.g.picker == "FzfLua" then
      -- Wire all picker-agnostic keymaps to their fzf-lua implementations
      local keymaps = require("user.keymaps-picker")
      keymaps.oldfiles(fzflua, "oldfiles", {})
      keymaps.buffers(fzflua, "buffers", {})
      keymaps.lines(fzflua, "blines", {})
      keymaps.files(fzflua, "files", {})
      keymaps.marks(fzflua, "marks", {})
      keymaps.help(fzflua, "helptags", {})
      keymaps.keymaps(fzflua, "keymaps", {})
      keymaps.search_cword(fzflua, "grep_cword", {})
      keymaps.search_selection(fzflua, "grep_visual", {})
      keymaps.search_word(fzflua, "live_grep", {})
      keymaps.search_diagnostics(fzflua, "diagnostics_document", {})
      keymaps.search_workspace_diagnostics(fzflua, "diagnostics_workspace", {})
      keymaps.search_resume(fzflua, "resume", {})
      keymaps.search_document_symbols(fzflua, "lsp_document_symbols", {})
      -- Live: the server is asked again for every query. The non-live picker
      -- filters the answer to an empty one, which phpactor cuts at 250 symbols.
      keymaps.search_workspace_symbols(fzflua, "lsp_live_workspace_symbols", {})
      keymaps.goto_definition(fzflua, "lsp_definitions", {})
      keymaps.goto_references(fzflua, "lsp_references", {})
      keymaps.goto_implementation(fzflua, "lsp_implementations", {})
      keymaps.goto_typedef(fzflua, "lsp_typedefs", {})
      -- No picker: vim.lsp.buf.code_action() goes through ui_select above and gets
      -- its compact window. fzf-lua's lsp_code_actions would override that size.
      keymaps.code_action(nil)
      keymaps.git_status(fzflua, "git_status", {})
    end
  end,
}
