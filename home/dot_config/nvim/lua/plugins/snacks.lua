require("snacks").setup({
  bigfile = { enabled = true },
  explorer = { enabled = true, replace_netrw = true },
  indent = { enabled = true },
  input = { enabled = true },
  notifier = { enabled = true },
  picker = { enabled = true, layout = "ivy" },
  quickfile = { enabled = true },
  scope = { enabled = true },
  words = { enabled = true }, -- highlight references under cursor, ]] [[ to jump
})

local map = vim.keymap.set
local P = Snacks.picker

-- Find
map("n", "<leader><space>", function() P.smart() end, { desc = "Find files (smart)" })
map("n", "<leader>/", function() P.grep() end, { desc = "Grep" })
map("n", "<leader>ff", function() P.files() end, { desc = "Files" })
map("n", "<leader>fb", function() P.buffers() end, { desc = "Buffers" })
map("n", "<leader>fr", function() P.recent() end, { desc = "Recent files" })
map("n", "<leader>fc", function() P.files({ cwd = vim.fn.stdpath("config") }) end, { desc = "Config files" })
map({ "n", "x" }, "<leader>fw", function() P.grep_word() end, { desc = "Grep word/selection" })
map("n", "<leader>fh", function() P.help() end, { desc = "Help" })
map("n", "<leader>fk", function() P.keymaps() end, { desc = "Keymaps" })
map("n", "<leader>fd", function() P.diagnostics() end, { desc = "Diagnostics" })
map("n", "<leader>fs", function() P.lsp_symbols() end, { desc = "Document symbols" })
map("n", "<leader>fS", function() P.lsp_workspace_symbols() end, { desc = "Workspace symbols" })
map("n", "<leader>fu", function() P.undo() end, { desc = "Undo history" })
map("n", "<leader>f.", function() P.resume() end, { desc = "Resume last picker" })

-- LSP jumps through the picker (grr/gri/grt also work natively)
map("n", "gd", function() P.lsp_definitions() end, { desc = "Goto definition" })
map("n", "gD", function() P.lsp_declarations() end, { desc = "Goto declaration" })

-- Explorer, git, buffers, terminal
map("n", "<leader>e", function() Snacks.explorer() end, { desc = "File explorer" })
map("n", "<leader>gg", function() Snacks.lazygit() end, { desc = "Lazygit" })
map("n", "<leader>gl", function() P.git_log_file() end, { desc = "Git log (file)" })
map({ "n", "x" }, "<leader>go", function() Snacks.gitbrowse() end, { desc = "Open in browser" })
map("n", "<leader>bd", function() Snacks.bufdelete() end, { desc = "Delete buffer" })
map("n", "<leader>bo", function() Snacks.bufdelete.other() end, { desc = "Delete other buffers" })
map({ "n", "t" }, "<C-/>", function() Snacks.terminal() end, { desc = "Toggle terminal" })
map("n", "<leader>.", function() Snacks.scratch() end, { desc = "Scratch buffer" })
map("n", "<leader>n", function() Snacks.notifier.show_history() end, { desc = "Notification history" })
