-- Minimal zero-plugin Neovim configuration (Neovim 0.10+)
-- Designed to work offline in clean Linux installs and dev containers.

-- Leader must be set before any mappings
vim.g.mapleader = " "
vim.g.maplocalleader = " "

-- Netrw (built-in file explorer)
vim.g.netrw_banner = 0
vim.g.netrw_liststyle = 3

-- Options --------------------------------------------------------------------
local opt = vim.opt

-- UI
opt.termguicolors = true
opt.number = true
opt.relativenumber = true
opt.signcolumn = "yes"
opt.cursorline = true
opt.scrolloff = 8
opt.sidescrolloff = 8
opt.wrap = false
opt.splitright = true
opt.splitbelow = true
opt.list = true
opt.listchars = { tab = "» ", trail = "·", nbsp = "␣" }
if vim.fn.exists("+winborder") == 1 then
  opt.winborder = "rounded"
end

-- Indentation (EditorConfig is enabled by default and overrides per project)
opt.expandtab = true
opt.shiftwidth = 4
opt.tabstop = 4
opt.softtabstop = 4
opt.smartindent = true

-- Behavior
opt.mouse = "a"
opt.undofile = true
opt.updatetime = 250
opt.timeoutlen = 300
opt.confirm = true

-- Sync with system clipboard after startup to avoid delaying initial render
vim.schedule(function()
  opt.clipboard = "unnamedplus"
end)

-- Search, find, and completion
opt.ignorecase = true
opt.smartcase = true
opt.inccommand = "split"
opt.completeopt = { "menu", "menuone", "noselect" }
opt.path:append("**")
opt.wildmenu = true
opt.wildmode = "longest:full,full"
opt.wildignorecase = true

if vim.fn.executable("rg") == 1 then
  opt.grepprg = "rg --vimgrep --smart-case"
  opt.grepformat = "%f:%l:%c:%m"
end

-- Built-in colorscheme
pcall(vim.cmd.colorscheme, "habamax")

-- Diagnostics ----------------------------------------------------------------
vim.diagnostic.config({
  severity_sort = true,
})

-- Keymaps --------------------------------------------------------------------
local map = vim.keymap.set

-- Clear search highlights
map("n", "<Esc>", "<cmd>nohlsearch<CR>", { desc = "Clear search highlight" })

-- Window navigation and resizing
map("n", "<C-h>", "<C-w>h", { desc = "Focus left window" })
map("n", "<C-j>", "<C-w>j", { desc = "Focus lower window" })
map("n", "<C-k>", "<C-w>k", { desc = "Focus upper window" })
map("n", "<C-l>", "<C-w>l", { desc = "Focus right window" })
map("n", "<C-Up>", "<cmd>resize +2<CR>", { desc = "Increase window height" })
map("n", "<C-Down>", "<cmd>resize -2<CR>", { desc = "Decrease window height" })
map("n", "<C-Left>", "<cmd>vertical resize -2<CR>", { desc = "Decrease window width" })
map("n", "<C-Right>", "<cmd>vertical resize +2<CR>", { desc = "Increase window width" })

-- Keep cursor centered during jumps
map("n", "<C-d>", "<C-d>zz", { desc = "Half page down" })
map("n", "<C-u>", "<C-u>zz", { desc = "Half page up" })
map("n", "n", "nzzzv", { desc = "Next search result" })
map("n", "N", "Nzzzv", { desc = "Previous search result" })

-- Visual mode ergonomics
map("v", "<", "<gv", { desc = "Indent left and reselect" })
map("v", ">", ">gv", { desc = "Indent right and reselect" })
map("v", "J", ":m '>+1<CR>gv=gv", { desc = "Move selection down" })
map("v", "K", ":m '<-2<CR>gv=gv", { desc = "Move selection up" })
map("x", "<leader>p", '"_dP', { desc = "Paste without yanking selection" })

-- File explorer & buffers
map("n", "<leader>e", "<cmd>Explore<CR>", { desc = "Open file explorer" })
map("n", "<leader>bd", "<cmd>bdelete<CR>", { desc = "Delete current buffer" })

-- Diagnostics
map("n", "<leader>d", vim.diagnostic.open_float, { desc = "Show line diagnostics" })
map("n", "<leader>q", vim.diagnostic.setloclist, { desc = "Open diagnostic location list" })

-- Autocmds -------------------------------------------------------------------
local augroup = vim.api.nvim_create_augroup("minimal_nvim", { clear = true })

vim.api.nvim_create_autocmd("TextYankPost", {
  group = augroup,
  desc = "Highlight yanked text",
  callback = function()
    local hl = vim.hl or vim.highlight
    hl.on_yank()
  end,
})

vim.api.nvim_create_autocmd("BufReadPost", {
  group = augroup,
  desc = "Restore cursor to last edit position",
  callback = function(event)
    local exclude = { gitcommit = true, gitrebase = true }
    if exclude[vim.bo[event.buf].filetype] then
      return
    end
    local mark = vim.api.nvim_buf_get_mark(event.buf, '"')
    local line_count = vim.api.nvim_buf_line_count(event.buf)
    if mark[1] > 0 and mark[1] <= line_count then
      pcall(vim.api.nvim_win_set_cursor, 0, mark)
    end
  end,
})

vim.api.nvim_create_autocmd("BufWritePre", {
  group = augroup,
  desc = "Create missing parent directories before saving",
  callback = function(event)
    if event.match:match("^%w%w+:[\\/][\\/]") then
      return
    end
    local file = vim.uv.fs_realpath(event.match) or event.match
    vim.fn.mkdir(vim.fn.fnamemodify(file, ":p:h"), "p")
  end,
})

vim.api.nvim_create_autocmd("FileType", {
  group = augroup,
  pattern = { "help", "man", "qf", "checkhealth" },
  desc = "Close utility buffers with q",
  callback = function(event)
    vim.bo[event.buf].buflisted = false
    map("n", "q", "<cmd>close<CR>", { buffer = event.buf, silent = true, desc = "Close window" })
  end,
})

vim.api.nvim_create_autocmd("LspAttach", {
  group = augroup,
  desc = "Buffer-local LSP keymaps",
  callback = function(event)
    local buf = event.buf
    map("n", "gd", vim.lsp.buf.definition, { buffer = buf, desc = "Go to definition" })
    map("n", "<leader>lf", function()
      vim.lsp.buf.format({ async = true })
    end, { buffer = buf, desc = "Format buffer" })
  end,
})
