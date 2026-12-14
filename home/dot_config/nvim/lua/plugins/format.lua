-- Formatters are installed via :Mason. Filetypes not listed fall back to LSP formatting.
require("conform").setup({
  formatters_by_ft = {
    lua = { "stylua" },
    go = { "gofumpt", "goimports-reviser" },
    python = { "ruff_organize_imports", "ruff_format" },
    javascript = { "biome" },
    javascriptreact = { "biome" },
    typescript = { "biome" },
    typescriptreact = { "biome" },
    json = { "biome" },
    yaml = { "prettier" },
    markdown = { "prettier" },
    sql = { "pg_format" },
    sh = { "shfmt" },
  },
  format_on_save = function(bufnr)
    if vim.g.autoformat == false or vim.b[bufnr].autoformat == false then
      return
    end
    return { timeout_ms = 500, lsp_format = "fallback" }
  end,
})

vim.o.formatexpr = "v:lua.require'conform'.formatexpr()"

vim.keymap.set({ "n", "x" }, "<leader>cf", function()
  require("conform").format({ lsp_format = "fallback" })
end, { desc = "Format" })

vim.keymap.set("n", "<leader>cF", function()
  vim.g.autoformat = vim.g.autoformat == false
  vim.notify("Format on save: " .. (vim.g.autoformat and "on" or "off"))
end, { desc = "Toggle format on save" })
