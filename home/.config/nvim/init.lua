-- Neovim configuration aligned with ~/dev/code/emacs-dotfiles
-- Focus: Shades of Purple theme, syntax highlighting via Tree-sitter for all
-- Emacs-supported filetypes (no LSP), and matching editor ergonomics.

vim.g.mapleader = " "
vim.g.maplocalleader = " "

-- Appearance (matches Emacs shades-of-purple-theme + line numbers + hl-line)
vim.opt.termguicolors = true
vim.opt.number = true
vim.opt.cursorline = true
vim.opt.signcolumn = "yes"
vim.opt.showmatch = true
vim.opt.visualbell = false
vim.opt.errorbells = false

vim.cmd.colorscheme("shades-of-purple")

-- Editing ergonomics (matches Emacs init-to-organize.el)
vim.opt.expandtab = true
vim.opt.tabstop = 4
vim.opt.shiftwidth = 4
vim.opt.softtabstop = 4
vim.opt.smartindent = true
vim.opt.autoread = true
vim.opt.backup = false
vim.opt.writebackup = false
vim.opt.undofile = true
vim.opt.ignorecase = true
vim.opt.smartcase = true
vim.opt.splitright = true
vim.opt.splitbelow = true
vim.opt.clipboard = "unnamedplus"
vim.opt.updatetime = 300

-- Filetypes: route .zed to the official authzed/tree-sitter-spicedb parser
vim.filetype.add({
  extension = {
    zed = "spicedb",
  },
})

-- Language-specific indentation matching Emacs modes
local indent_group = vim.api.nvim_create_augroup("emacs_parity_indent", { clear = true })

vim.api.nvim_create_autocmd("FileType", {
  group = indent_group,
  pattern = { "go", "gomod", "spicedb", "rego" },
  callback = function()
    vim.opt_local.expandtab = false
    vim.opt_local.tabstop = 4
    vim.opt_local.shiftwidth = 4
  end,
})

vim.api.nvim_create_autocmd("FileType", {
  group = indent_group,
  pattern = { "proto", "json", "elixir", "heex", "yaml", "toml", "lua", "lisp", "clojure", "fish" },
  callback = function()
    vim.opt_local.expandtab = true
    vim.opt_local.tabstop = 2
    vim.opt_local.shiftwidth = 2
    vim.opt_local.softtabstop = 2
  end,
})

-- Comment strings for custom/tree-sitter filetypes
vim.api.nvim_create_autocmd("FileType", {
  group = indent_group,
  pattern = { "spicedb", "proto" },
  callback = function()
    vim.bo.commentstring = "// %s"
  end,
})

vim.api.nvim_create_autocmd("FileType", {
  group = indent_group,
  pattern = { "rego" },
  callback = function()
    vim.bo.commentstring = "# %s"
  end,
})

-- Remember last cursor position (matches Emacs save-place-mode)
vim.api.nvim_create_autocmd("BufReadPost", {
  group = vim.api.nvim_create_augroup("emacs_parity_save_place", { clear = true }),
  callback = function(args)
    local mark = vim.api.nvim_buf_get_mark(args.buf, '"')
    local lcount = vim.api.nvim_buf_line_count(args.buf)
    if mark[1] > 0 and mark[1] <= lcount then
      pcall(vim.api.nvim_win_set_cursor, 0, mark)
    end
  end,
})

-- Auto-reload buffers changed on disk (matches Emacs global-auto-revert-mode)
vim.api.nvim_create_autocmd({ "FocusGained", "BufEnter", "CursorHold" }, {
  group = vim.api.nvim_create_augroup("emacs_parity_autoread", { clear = true }),
  callback = function()
    if vim.fn.getcmdwintype() == "" then
      vim.cmd("silent! checktime")
    end
  end,
})

-- Native Neovim 0.12+ plugin management via vim.pack
-- - nvim-treesitter: parsers & highlight queries for all Emacs-supported filetypes
-- - rainbow-delimiters.nvim: matches Emacs rainbow-delimiters-mode
local ts_group = vim.api.nvim_create_augroup("emacs_parity_treesitter", { clear = true })

vim.api.nvim_create_autocmd("User", {
  group = ts_group,
  pattern = "TSUpdate",
  callback = function()
    require("nvim-treesitter.parsers").spicedb = {
      install_info = {
        url = "https://github.com/authzed/tree-sitter-spicedb",
        revision = "6bba27682a2f4e297a8f6fd19539f550d27009e2",
      },
    }
  end,
})

vim.pack.add({
  { src = "https://github.com/nvim-treesitter/nvim-treesitter", version = "main" },
  { src = "https://github.com/HiPhish/rainbow-delimiters.nvim" },
}, { confirm = false })

-- Ensure custom spicedb parser is registered even before a manual :TSUpdate
local ok_parsers, ts_parsers = pcall(require, "nvim-treesitter.parsers")
if ok_parsers then
  ts_parsers.spicedb = {
    install_info = {
      url = "https://github.com/authzed/tree-sitter-spicedb",
      revision = "6bba27682a2f4e297a8f6fd19539f550d27009e2",
    },
  }
end

vim.treesitter.language.register("spicedb", "spicedb")
vim.treesitter.language.register("commonlisp", "lisp")

-- Rainbow delimiters matching Emacs shades-of-purple 4-color cycle
vim.g.rainbow_delimiters = {
  highlight = {
    "RainbowDelimiterRed",
    "RainbowDelimiterViolet",
    "RainbowDelimiterGreen",
    "RainbowDelimiterCyan",
  },
}

-- Parsers matching Emacs treesit-language-source-alist + configured modes
local ensure_parsers = {
  "go",
  "gomod",
  "gosum",
  "elixir",
  "heex",
  "spicedb",
  "rego",
  "proto",
  "fish",
  "clojure",
  "commonlisp",
  "json",
  "yaml",
  "toml",
  "bash",
  "dockerfile",
  "terraform",
  "hcl",
  "sql",
  "markdown",
  "markdown_inline",
  "diff",
  "gitcommit",
  "gitignore",
  "lua",
  "vim",
  "vimdoc",
}

-- Install any missing parsers (non-blocking during normal interactive sessions;
-- callable synchronously via `:lua require('nvim-treesitter').install(...):wait(300000)`)
local ok_ts, nvim_ts = pcall(require, "nvim-treesitter")
if ok_ts then
  local installed = {}
  for _, lang in ipairs(nvim_ts.get_installed()) do
    installed[lang] = true
  end
  local missing = {}
  for _, lang in ipairs(ensure_parsers) do
    if not installed[lang] then
      table.insert(missing, lang)
    end
  end
  if #missing > 0 then
    nvim_ts.install(missing)
  end
end

-- Expose parser list for setup.sh / manual sync
vim.g.emacs_parity_ts_parsers = ensure_parsers

-- Enable Tree-sitter highlighting whenever a parser is available for the buffer
vim.api.nvim_create_autocmd("FileType", {
  group = ts_group,
  callback = function(args)
    pcall(vim.treesitter.start, args.buf)
  end,
})
