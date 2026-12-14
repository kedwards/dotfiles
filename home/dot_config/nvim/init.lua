vim.loader.enable()

-- Leader must be set before plugins and keymaps load.
vim.g.mapleader = " "
vim.g.maplocalleader = " "

require("config.options")
require("config.keymaps")
require("config.autocmds")
require("plugins")
require("config.lsp")
