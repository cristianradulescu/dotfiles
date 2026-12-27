-- php-review.lua — LSP in the panes of Diffview, for PHP
--
-- In `:DiffviewOpen main...origin/feature` neither side is a file: the panes
-- show text from git, so no server attaches to them. This gives each side a
-- phplaser of its own that sees the project as it is in that commit, without
-- checking it out. The PHP files that differ from the working tree are sent to
-- the server as open files, with their text from git.
--
-- gd, grr, K and so on then answer for the code of that side. A result in a
-- file that differs opens as a fugitive:// buffer with the text of the commit,
-- where the same server attaches. Any other result is the file itself.
--
-- The servers (phplaser@<commit> in :checkhealth vim.lsp) start with the first
-- PHP file of a review, and stop when it is closed. They are not started for
-- :DiffviewFileHistory, which would need one for each commit you look at.
--
-- Limits: vendor/ is that of the working tree, and a side that is the git
-- index has no server. A side that is the working tree is a normal file, with
-- the usual servers.
--
-- The keymaps for the panes are in plugins/git.lua.

local SERVER = "phplaser"

--- Run git in a directory. Raises an error if it fails: with only some of the
--- files, the server would give wrong answers.
---@param dir string
---@param args string[]
---@param stdin? string
---@return string
local function git(dir, args, stdin)
  local result = vim.system(vim.list_extend({ "git", "-C", dir }, args), { stdin = stdin }):wait()
  if result.code ~= 0 then
    error(("git %s: %s"):format(args[1], vim.trim(result.stderr or "")), 0)
  end
  return result.stdout or ""
end

--- The commit, possibly abbreviated, and the path in the name of a buffer:
--- diffview://<git dir>/<commit>/<path> or fugitive://<git dir>//<commit>/<path>
---@param name string
---@param git_dir string
---@return string? commit
---@return string? path  relative to the top level of the repository
local function parse_name(name, git_dir)
  for _, prefix in ipairs({ "diffview://" .. git_dir .. "/", "fugitive://" .. git_dir .. "//" }) do
    if vim.startswith(name, prefix) then
      return name:sub(#prefix + 1):match("^(%x+)/(.+)$")
    end
  end
end

--- What a buffer shows, if that is a side of an open review.
---@param name string
---@return { commit: string, path: string, git_dir: string, toplevel: string }?
local function find_side(name)
  local lib = name:match("^%a+://") and package.loaded["diffview.lib"]
  for _, view in ipairs(lib and lib.views or {}) do
    -- Only the view of :DiffviewOpen has these two, not that of a file history.
    if view.left and view.right then
      local context = view.adapter.ctx
      local commit, path = parse_name(name, context.dir)
      for _, side in ipairs(commit and { view.left, view.right } or {}) do
        if side.commit and vim.startswith(side.commit, commit) then
          return { commit = side.commit, path = path, git_dir = context.dir, toplevel = context.toplevel }
        end
      end
    end
  end
end

--- The PHP files that differ between a commit and the working tree, with their
--- text in the commit: none for those that it does not have.
---@param toplevel string
---@param commit string
---@return table<string, string>  by path relative to the top level
local function read_commit(toplevel, commit)
  local function lines(output)
    return vim.split(output, "\0", { plain = true, trimempty = true })
  end

  local texts, names = {}, {}
  local changes = lines(git(toplevel, { "diff", "--name-status", "-z", "--no-renames", commit, "--", "*.php" }))
  for n = 1, #changes, 2 do
    if changes[n] == "A" then -- added since the commit
      texts[changes[n + 1]] = ""
    else
      table.insert(names, changes[n + 1])
    end
  end
  for _, name in ipairs(lines(git(toplevel, { "ls-files", "--others", "--exclude-standard", "-z", "--", "*.php" }))) do
    texts[name] = ""
  end
  if #names == 0 then
    return texts
  end

  -- One process for all files. For each it prints "<hash> blob <size>", the
  -- text, and a line break.
  local requests = vim.iter(names):map(function(name)
    return commit .. ":" .. name .. "\n"
  end):join("")
  local output, position = git(toplevel, { "cat-file", "--batch" }, requests), 1
  for _, name in ipairs(names) do
    local _, header_end, size = output:find("^%x+ blob (%d+)\n", position)
    if not header_end then
      error("git cat-file: no text for " .. name, 0)
    end
    texts[name] = output:sub(header_end + 1, header_end + tonumber(size))
    position = header_end + tonumber(size) + 2
  end
  return texts
end

--- Start the server for a commit. The result is what vim.lsp.rpc.start()
--- returns, but translates between the names of the buffers and those of the
--- files: the server knows nothing of commits.
local function connect(command, root, side, dispatchers)
  local texts = {} -- by absolute path
  for name, text in pairs(read_commit(side.toplevel, side.commit)) do
    local path = vim.fs.joinpath(side.toplevel, name)
    if vim.startswith(path, root .. "/") then
      texts[path] = text
    end
  end

  local function to_server(uri)
    local _, path = parse_name(uri, side.git_dir)
    return path and vim.uri_from_fname(vim.fs.joinpath(side.toplevel, path)) or uri
  end

  local function from_server(uri)
    local path = vim.startswith(uri, "file://") and vim.uri_to_fname(uri)
    if path and texts[path] then
      return ("fugitive://%s//%s/%s"):format(side.git_dir, side.commit, path:sub(#side.toplevel + 2))
    end
    return uri
  end

  -- A copy of a message with every URI translated.
  local function translate(value, uri)
    if type(value) ~= "table" then
      return value
    end
    -- The metatable makes the difference between {} and [] in JSON.
    local copy = setmetatable({}, getmetatable(value))
    for key, item in pairs(value) do
      if (key == "uri" or key == "targetUri") and type(item) == "string" then
        copy[key] = uri(item)
      else
        copy[key] = translate(item, uri)
      end
    end
    return copy
  end

  local rpc = vim.lsp.rpc.start(command, dispatchers, { cwd = root })

  -- The same file may be open in several buffers: a pane and one from Fugitive.
  local opened = {}
  local function open(uri, text)
    if not opened[uri] then
      opened[uri] = true
      rpc.notify("textDocument/didOpen", {
        textDocument = { uri = uri, languageId = "php", version = 0, text = text },
      })
    end
  end

  return {
    request = function(method, params, callback, ...)
      return rpc.request(method, translate(params, to_server), function(err, result, ...)
        return callback(err, translate(result, from_server), ...)
      end, ...)
    end,
    notify = function(method, params)
      if method == "textDocument/didOpen" then
        open(to_server(params.textDocument.uri), params.textDocument.text)
        return true
      elseif vim.startswith(method, "textDocument/did") then
        return true -- a commit does not change, and its files stay known when a buffer is closed
      end
      local sent = rpc.notify(method, params)
      if method == "initialized" then
        for path, text in pairs(texts) do
          open(vim.uri_from_fname(path), text)
        end
      end
      return sent
    end,
    is_closing = rpc.is_closing,
    terminate = rpc.terminate,
  }
end

local group = vim.api.nvim_create_augroup("php_review", { clear = true })

-- Diffview and Fugitive set the filetype once the text is in the buffer.
vim.api.nvim_create_autocmd("FileType", {
  group    = group,
  pattern  = "php",
  desc     = "Attach phplaser to a side of a review",
  callback = function(args)
    local side = find_side(vim.api.nvim_buf_get_name(args.buf))
    if not side then
      return
    end
    local config = vim.lsp.config[SERVER]
    if not config or type(config.cmd) ~= "table" or vim.fn.executable(config.cmd[1]) == 0 then
      return -- not on this machine
    end
    local root = vim.fs.root(vim.fs.joinpath(side.toplevel, side.path), config.root_markers) or side.toplevel
    -- A server that already runs for this name and root is used again.
    vim.lsp.start({
      name     = SERVER .. "@" .. side.commit:sub(1, 8),
      root_dir = root,
      cmd      = function(dispatchers)
        return connect(config.cmd, root, side, dispatchers)
      end,
    }, { bufnr = args.buf })
  end,
})

vim.api.nvim_create_autocmd("User", {
  group    = group,
  pattern  = "DiffviewViewClosed",
  desc     = "Stop the servers of a review that is closed",
  -- Scheduled, because Diffview still lists the view at this point.
  callback = vim.schedule_wrap(function()
    local needed = {}
    for _, view in ipairs(require("diffview.lib").views) do
      for _, side in ipairs(view.left and view.right and { view.left, view.right } or {}) do
        if side.commit then
          needed[SERVER .. "@" .. side.commit:sub(1, 8)] = true
        end
      end
    end
    for _, client in ipairs(vim.lsp.get_clients()) do
      if vim.startswith(client.name, SERVER .. "@") and not needed[client.name] then
        client:stop()
      end
    end
  end),
})
