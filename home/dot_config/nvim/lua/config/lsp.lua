-- Server defaults come from nvim-lspconfig. Per-server overrides live in lsp/<name>.lua
-- at the config root and are merged on top. Install servers with :Mason.
local servers = {
  "lua_ls",
  "gopls",
  "rust_analyzer",
  "ruff",
  "ts_ls",
  "bashls",
  "yamlls",
  "marksman",
  "docker_language_server",
  "ansiblels",
  "emmet_language_server",
  "postgres_lsp",
}

-- Enable only servers whose binary is on PATH (mason/bin included).
for _, name in ipairs(servers) do
  local cmd = (vim.lsp.config[name] or {}).cmd
  if type(cmd) == "table" and vim.fn.executable(cmd[1]) == 1 then
    vim.lsp.enable(name)
  end
end

vim.diagnostic.config({
  virtual_text = { spacing = 2, source = "if_many" },
  severity_sort = true,
  float = { source = true },
  signs = {
    text = {
      [vim.diagnostic.severity.ERROR] = " ",
      [vim.diagnostic.severity.WARN] = " ",
      [vim.diagnostic.severity.INFO] = " ",
      [vim.diagnostic.severity.HINT] = "󰌵 ",
    },
  },
})
