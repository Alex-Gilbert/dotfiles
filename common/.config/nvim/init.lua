-- vim.cmd([[colorscheme retrobox]])
require("alex-config.options")
require("alex-config.user_cmds")
require("alex-config.keymaps").init()

-- [[ Install `lazy.nvim` plugin manager ]]
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
	local lazyrepo = "https://github.com/folke/lazy.nvim.git"
	local out = vim.fn.system({ "git", "clone", "--filter=blob:none", "--branch=stable", lazyrepo, lazypath })
	if vim.v.shell_error ~= 0 then
		error("Error cloning lazy.nvim:\n" .. out)
	end
end ---@diagnostic disable-next-line: undefined-field
vim.opt.rtp:prepend(lazypath)

require("lazy").setup("plugins")

-- Set up autocmds (after plugins are loaded for colorscheme access)
require("alex-config.auto_cmds").set_base_autocmds()
require("alex-config.ppu").setup()
