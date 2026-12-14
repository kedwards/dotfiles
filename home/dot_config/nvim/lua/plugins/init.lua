-- Plugins are managed by the built-in vim.pack (see :h vim.pack).
--   Update: :packupdate   (review, then :write to apply)
--   Remove: delete the spec below, restart, then :packdel ++all
-- Versions are pinned in nvim-pack-lock.json at the config root; commit it.

-- Build hooks must be registered before vim.pack.add().
vim.api.nvim_create_autocmd("PackChanged", {
  callback = function(ev)
    local name, kind = ev.data.spec.name, ev.data.kind
    if name == "nvim-treesitter" and (kind == "install" or kind == "update") then
      if not ev.data.active then
        vim.cmd.packadd("nvim-treesitter")
      end
      vim.cmd("TSUpdate")
    end
  end,
})

local gh = function(repo)
  return "https://github.com/" .. repo
end

vim.pack.add({
  gh("olimorris/onedarkpro.nvim"),
  gh("nvim-tree/nvim-web-devicons"),
  gh("folke/snacks.nvim"),
  gh("folke/which-key.nvim"),
  { src = gh("nvim-treesitter/nvim-treesitter"), version = "main" },
  { src = gh("nvim-treesitter/nvim-treesitter-textobjects"), version = "main" },
  gh("neovim/nvim-lspconfig"), -- server defaults only; overrides live in lsp/
  gh("mason-org/mason.nvim"),
  gh("folke/lazydev.nvim"),
  gh("rafamadriz/friendly-snippets"),
  { src = gh("saghen/blink.cmp"), version = vim.version.range("1.*") },
  gh("stevearc/conform.nvim"),
  gh("lewis6991/gitsigns.nvim"),
  gh("lambdalisue/suda.vim"),
})

for _, name in ipairs({
  "colorscheme",
  "mason", -- first: puts mason/bin (tree-sitter CLI, servers, formatters) on PATH
  "snacks",
  "which-key",
  "treesitter",
  "completion",
  "format",
  "git",
  "suda",
}) do
  require("plugins." .. name)
end
