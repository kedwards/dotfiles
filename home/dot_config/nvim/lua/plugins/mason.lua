-- Installer only. Puts mason/bin on PATH so LSP servers and formatters resolve.
-- Install tools by hand with :Mason or :MasonInstall <name>.
require("mason").setup({ ui = { border = "rounded" } })

vim.keymap.set("n", "<leader>cm", "<cmd>Mason<CR>", { desc = "Mason" })
