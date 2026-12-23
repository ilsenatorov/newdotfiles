
vim.g.mapleader = " "
vim.g.maplocalleader = " "

-- ---------------------------------------------------------------- options --
local o = vim.opt
o.number = true
o.relativenumber = true
o.mouse = "a"
o.clipboard = "unnamedplus" -- shares the system clipboard, so it lines up
-- with cliphist/wl-clipboard (see hypr/hyprland.lua)
o.ignorecase = true
o.smartcase = true
o.termguicolors = true
o.signcolumn = "yes"
o.updatetime = 250
o.expandtab = true
o.shiftwidth = 4
o.tabstop = 4
o.splitright = true
o.splitbelow = true
o.undofile = true
o.scrolloff = 8
o.wrap = true
o.linebreak = true
o.breakindent = true

-- ---------------------------------------------------------------- keymaps --
local map = vim.keymap.set
map("i", "jk", "<Esc>", { desc = "Exit insert mode" })
map("n", "<leader>w", "<cmd>write<cr>", { desc = "Save" })
map("n", "<leader>q", "<cmd>quit<cr>", { desc = "Quit" })
map("n", "<C-h>", "<C-w>h", { desc = "Focus window left" })
map("n", "<C-j>", "<C-w>j", { desc = "Focus window down" })
map("n", "<C-k>", "<C-w>k", { desc = "Focus window up" })
map("n", "<C-l>", "<C-w>l", { desc = "Focus window right" })

-- --------------------------------------------------------------- colours ---
-- Over the committed defaults, so an older generated file still yields every key.
local colors = dofile(os.getenv("HOME") .. "/dotfiles/matugen/defaults/nvim/colors.lua")
local ok, generated = pcall(dofile, os.getenv("HOME") .. "/dotfiles/nvim/colors.lua")
if ok and type(generated) == "table" then
	for k, v in pairs(generated) do
		colors[k] = v
	end
end
require("theme").apply(colors)

-- ------------------------------------------------------------- bootstrap ---
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.uv.fs_stat(lazypath) then
	vim.fn.system({
		"git", "clone", "--filter=blob:none",
		"https://github.com/folke/lazy.nvim.git",
		"--branch=stable", lazypath,
	})
end
vim.opt.rtp:prepend(lazypath)

require("lazy").setup(require("plugins"), {
	lockfile = vim.fn.stdpath("config") .. "/lazy-lock.json",
})
