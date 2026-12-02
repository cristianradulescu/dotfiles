vim.lsp.config("intelephense", {
  settings = {
    intelephense = {
      format = {
        enable = false,
      },
      files = {
        maxSize = 100000000, -- set to (100MB) / default is 1000000 (1MB)
        -- intelephense reads this as intelephense.files.exclude
        exclude = {
          -- Symfony specific
          "**var/**",
          -- Default excludes
          "**/.git/**",
          "**/.svn/**",
          "**/.hg/**",
          "**/CVS/**",
          "**/.DS_Store/**",
          "**/node_modules/**",
          "**/bower_components/**",
          "**/vendor/**/{Tests,tests}/**",
          "**/.history/**",
          "**/vendor/**/vendor/**",
        },
      },
      telemetry = {
        enabled = false,
      },
    },
  },
})

return {}
