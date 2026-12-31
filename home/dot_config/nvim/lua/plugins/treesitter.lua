local M = {}

M.parsers = {
  "bash",
  "css",
  "diff",
  "dockerfile",
  "go",
  "html",
  "javascript",
  "json",
  "lua",
  "luadoc",
  "markdown",
  "markdown_inline",
  "python",
  "query",
  "regex",
  "rust",
  "sql",
  "toml",
  "tsx",
  "typescript",
  "vim",
  "vimdoc",
  "yaml",
}

-- main branch builds parsers with the tree-sitter CLI (:MasonInstall tree-sitter-cli).
-- Skipped until the CLI exists; the chezmoi nvim-bootstrap script installs it.
if vim.fn.executable("tree-sitter") == 1 then
  require("nvim-treesitter").install(M.parsers)
end

vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("user_treesitter", { clear = true }),
  callback = function(ev)
    -- Fails quietly when no parser exists for the filetype.
    if pcall(vim.treesitter.start, ev.buf) then
      vim.bo[ev.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
    end
  end,
})

require("nvim-treesitter-textobjects").setup({ select = { lookahead = true } })
local select = require("nvim-treesitter-textobjects.select")
for key, obj in pairs({
  af = "@function.outer",
  ["if"] = "@function.inner",
  ac = "@class.outer",
  ic = "@class.inner",
  aa = "@parameter.outer",
  ia = "@parameter.inner",
}) do
  vim.keymap.set({ "x", "o" }, key, function()
    select.select_textobject(obj, "textobjects")
  end, { desc = obj })
end

return M
