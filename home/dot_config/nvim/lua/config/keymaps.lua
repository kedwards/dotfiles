-- Plugin keymaps live in their plugin file. LSP uses the nvim defaults:
-- grn rename, gra code action, grr references, gri implementation,
-- grt type definition, gO symbols, K hover, <C-s> signature help (insert).
local map = vim.keymap.set

map("n", "<Esc>", "<cmd>nohlsearch<CR>", { desc = "Clear search highlight" })
map("n", "Q", "<Nop>")

-- Move by display line unless a count is given
map({ "n", "x" }, "j", "v:count == 0 ? 'gj' : 'j'", { expr = true })
map({ "n", "x" }, "k", "v:count == 0 ? 'gk' : 'k'", { expr = true })

-- Files
map("n", "<leader>w", "<cmd>write<CR>", { desc = "Write buffer" })
map("n", "<leader>W", "<cmd>wall<CR>", { desc = "Write all" })
map("n", "<leader>q", "<cmd>quit<CR>", { desc = "Quit window" })

-- Windows
map("n", "<C-h>", "<C-w>h", { desc = "Window left" })
map("n", "<C-j>", "<C-w>j", { desc = "Window down" })
map("n", "<C-k>", "<C-w>k", { desc = "Window up" })
map("n", "<C-l>", "<C-w>l", { desc = "Window right" })
map("n", "|", "<cmd>vsplit<CR>", { desc = "Vertical split" })
map("n", "\\", "<cmd>split<CR>", { desc = "Horizontal split" })
map("n", "<C-Left>", "<cmd>vertical resize +2<CR>", { desc = "Wider" })
map("n", "<C-Right>", "<cmd>vertical resize -2<CR>", { desc = "Narrower" })
map("n", "<C-Up>", "<cmd>resize -2<CR>", { desc = "Shorter" })
map("n", "<C-Down>", "<cmd>resize +2<CR>", { desc = "Taller" })

-- Move lines
map("v", "J", ":m '>+1<CR>gv=gv", { desc = "Move selection down" })
map("v", "K", ":m '<-2<CR>gv=gv", { desc = "Move selection up" })

-- Keep selection when indenting
map("v", "<", "<gv")
map("v", ">", ">gv")

-- Registers
map("x", "<leader>P", '"_dP', { desc = "Paste without yank" })
map({ "n", "v" }, "<leader>D", '"_d', { desc = "Delete to void register" })

-- Diagnostics ([d ]d are nvim defaults)
map("n", "<leader>cd", vim.diagnostic.open_float, { desc = "Line diagnostics" })
map("n", "<leader>cq", vim.diagnostic.setqflist, { desc = "Diagnostics to quickfix" })
map("n", "<leader>ch", function()
  vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled())
end, { desc = "Toggle inlay hints" })
