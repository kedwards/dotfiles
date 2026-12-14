-- lazydev handles the nvim runtime library; this only adds preferences.
return {
  settings = {
    Lua = {
      diagnostics = { disable = { "missing-fields" } },
      completion = { callSnippet = "Replace" },
      format = { enable = false }, -- stylua via conform
      hint = { enable = true },
      telemetry = { enable = false },
    },
  },
}
