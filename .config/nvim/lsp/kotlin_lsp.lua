-- Override config from nvim-lspconfig
-- JetBrains' Kotlin LSP, installed by install/optional/android.sh into ~/lsp/kotlin-lsp
-- (bundles its own JDK). It imports the Gradle project on first start, so expect
-- indexing before diagnostics and navigation are available.
vim.lsp.config("kotlin_lsp", {
  cmd = { vim.fn.expand("~/lsp/kotlin-lsp/bin/intellij-server"), "--stdio" },
})

return {}
