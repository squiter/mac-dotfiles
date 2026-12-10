-- Shades of Purple colorscheme matching Emacs `shades-of-purple-theme`
-- Palette sourced from arturovm/shades-of-purple-emacs (ported from ahmadawais).

vim.cmd("highlight clear")
if vim.fn.exists("syntax_on") == 1 then
  vim.cmd("syntax reset")
end

vim.o.background = "dark"
vim.g.colors_name = "shades-of-purple"

local p = {
  bg = "#2D2B55",
  bg_alt = "#28284E",
  bg_dark = "#1E1E3F",
  bg_hl = "#1F1F41",
  bg_inactive = "#494685",
  bg_highlight = "#7E46DF",
  fg = "#FFFFFF",
  fg_muted = "#CCCCCC",
  shadow = "#A599E9",
  yellow = "#FAD000",
  yellow_soft = "#FFEE80",
  yellow_pale = "#FAEFA5",
  yellow_bright = "#FFFF03",
  orange = "#FF9D00",
  orange_search = "#FF7300",
  pink = "#FF628C",
  magenta = "#FB94FF",
  purple = "#B362FF",
  green = "#A5FF90",
  green_ok = "#3AD900",
  cyan = "#9EFFFF",
  red = "#EC3A37",
  border = "#494685",
}

local hi = function(group, opts)
  vim.api.nvim_set_hl(0, group, opts)
end

-- Core UI
hi("Normal", { fg = p.fg, bg = p.bg })
hi("NormalNC", { fg = p.fg, bg = p.bg })
hi("NormalFloat", { fg = p.fg, bg = p.bg_dark })
hi("FloatBorder", { fg = p.shadow, bg = p.bg_dark })
hi("FloatTitle", { fg = p.yellow, bg = p.bg_dark, bold = true })
hi("Cursor", { fg = p.bg, bg = p.yellow })
hi("lCursor", { link = "Cursor" })
hi("CursorIM", { link = "Cursor" })
hi("TermCursor", { link = "Cursor" })
hi("CursorLine", { bg = p.bg_hl })
hi("CursorColumn", { bg = p.bg_hl })
hi("ColorColumn", { bg = p.bg_hl })
hi("LineNr", { fg = p.shadow, bg = p.bg_alt })
hi("CursorLineNr", { fg = p.yellow_pale, bg = p.bg_alt, bold = true })
hi("SignColumn", { fg = p.shadow, bg = p.bg_alt })
hi("FoldColumn", { fg = p.shadow, bg = p.bg_alt })
hi("Folded", { fg = p.shadow, bg = p.bg_alt, italic = true })
hi("EndOfBuffer", { fg = p.bg_inactive })
hi("NonText", { fg = p.bg_inactive })
hi("Whitespace", { fg = p.bg_inactive })
hi("SpecialKey", { fg = p.cyan })
hi("Conceal", { fg = p.shadow })

-- Selection, search, matching
hi("Visual", { fg = p.yellow_soft, bg = p.purple })
hi("VisualNOS", { link = "Visual" })
hi("Search", { fg = p.bg, bg = p.yellow_bright })
hi("IncSearch", { fg = p.bg, bg = p.orange_search, bold = true })
hi("CurSearch", { link = "IncSearch" })
hi("Substitute", { fg = p.bg, bg = p.orange_search })
hi("MatchParen", { fg = p.yellow_soft, bg = p.bg_highlight, bold = true })

-- Statusline, tabline, splits, popup menus
hi("StatusLine", { fg = p.fg, bg = p.bg_dark })
hi("StatusLineNC", { fg = p.fg_muted, bg = p.bg_inactive })
hi("WinBar", { fg = p.fg, bg = p.bg_dark })
hi("WinBarNC", { fg = p.fg_muted, bg = p.bg_inactive })
hi("WinSeparator", { fg = p.border, bg = p.bg })
hi("VertSplit", { link = "WinSeparator" })
hi("TabLine", { fg = p.fg_muted, bg = p.bg_inactive })
hi("TabLineFill", { bg = p.bg_dark })
hi("TabLineSel", { fg = p.yellow, bg = p.bg, bold = true })
hi("Pmenu", { fg = p.fg, bg = p.bg_dark })
hi("PmenuSel", { fg = p.yellow_soft, bg = p.bg_highlight, bold = true })
hi("PmenuSbar", { bg = p.bg_alt })
hi("PmenuThumb", { bg = p.shadow })
hi("WildMenu", { link = "PmenuSel" })

-- Messages & prompts
hi("ModeMsg", { fg = p.yellow, bold = true })
hi("MoreMsg", { fg = p.green_ok, bold = true })
hi("Question", { fg = p.yellow })
hi("Title", { fg = p.yellow, bold = true })
hi("Directory", { fg = p.yellow_soft })
hi("ErrorMsg", { fg = p.red, bold = true })
hi("WarningMsg", { fg = p.yellow, bold = true })
hi("QuickFixLine", { bg = p.bg_highlight })

-- Diff
hi("DiffAdd", { fg = p.green_ok, bg = "#213D3A" })
hi("DiffChange", { fg = p.yellow, bg = "#3B3766" })
hi("DiffDelete", { fg = p.red, bg = "#472549" })
hi("DiffText", { fg = p.yellow_soft, bg = "#4F4685", bold = true })
hi("Added", { fg = p.green_ok })
hi("Changed", { fg = p.yellow })
hi("Removed", { fg = p.red })

-- Diagnostics & spell
hi("DiagnosticError", { fg = p.red })
hi("DiagnosticWarn", { fg = p.yellow })
hi("DiagnosticInfo", { fg = p.shadow })
hi("DiagnosticHint", { fg = p.cyan })
hi("DiagnosticOk", { fg = p.green_ok })
hi("DiagnosticUnderlineError", { undercurl = true, sp = p.red })
hi("DiagnosticUnderlineWarn", { undercurl = true, sp = p.yellow })
hi("DiagnosticUnderlineInfo", { undercurl = true, sp = p.shadow })
hi("DiagnosticUnderlineHint", { undercurl = true, sp = p.cyan })
hi("SpellBad", { undercurl = true, sp = p.red })
hi("SpellCap", { undercurl = true, sp = p.yellow })
hi("SpellLocal", { undercurl = true, sp = p.cyan })
hi("SpellRare", { undercurl = true, sp = p.shadow })

-- Standard Vim syntax groups (matching Emacs font-lock faces)
hi("Comment", { fg = p.purple, italic = true })
hi("Constant", { fg = p.pink })
hi("String", { fg = p.green })
hi("Character", { fg = p.green })
hi("Number", { fg = p.pink })
hi("Boolean", { fg = p.pink })
hi("Float", { fg = p.pink })
hi("Identifier", { fg = p.cyan })
hi("Function", { fg = p.yellow })
hi("Statement", { fg = p.orange })
hi("Conditional", { fg = p.orange })
hi("Repeat", { fg = p.orange })
hi("Label", { fg = p.orange })
hi("Operator", { fg = p.orange })
hi("Keyword", { fg = p.orange })
hi("Exception", { fg = p.orange })
hi("PreProc", { fg = p.orange })
hi("Include", { fg = p.orange })
hi("Define", { fg = p.orange })
hi("Macro", { fg = p.yellow })
hi("PreCondit", { fg = p.orange })
hi("Type", { fg = p.yellow })
hi("StorageClass", { fg = p.orange })
hi("Structure", { fg = p.orange })
hi("Typedef", { fg = p.yellow })
hi("Special", { fg = p.cyan })
hi("SpecialChar", { fg = p.cyan })
hi("Tag", { fg = p.yellow })
hi("Delimiter", { fg = p.fg })
hi("SpecialComment", { fg = p.purple, italic = true, bold = true })
hi("Debug", { fg = p.red })
hi("Underlined", { fg = p.cyan, underline = true })
hi("Ignore", { fg = p.shadow })
hi("Error", { fg = p.red, bold = true })
hi("Todo", { fg = p.bg, bg = p.yellow, bold = true })

-- Tree-sitter capture groups
hi("@comment", { link = "Comment" })
hi("@comment.documentation", { fg = p.purple, italic = true })
hi("@comment.error", { fg = p.red, bold = true })
hi("@comment.warning", { fg = p.yellow, bold = true })
hi("@comment.todo", { link = "Todo" })
hi("@comment.note", { fg = p.cyan, bold = true })

hi("@keyword", { fg = p.orange })
hi("@keyword.function", { fg = p.orange })
hi("@keyword.operator", { fg = p.orange })
hi("@keyword.import", { fg = p.orange })
hi("@keyword.type", { fg = p.orange })
hi("@keyword.modifier", { fg = p.orange })
hi("@keyword.repeat", { fg = p.orange })
hi("@keyword.return", { fg = p.orange })
hi("@keyword.conditional", { fg = p.orange })
hi("@keyword.exception", { fg = p.orange })
hi("@keyword.directive", { fg = p.orange })
hi("@operator", { fg = p.orange })

hi("@string", { fg = p.green })
hi("@string.documentation", { fg = p.green })
hi("@string.regexp", { fg = p.cyan })
hi("@string.escape", { fg = p.cyan })
hi("@string.special", { fg = p.cyan })
hi("@string.special.symbol", { fg = p.pink })
hi("@string.special.url", { fg = p.cyan, underline = true })
hi("@character", { fg = p.green })
hi("@character.special", { fg = p.cyan })

hi("@constant", { fg = p.pink })
hi("@constant.builtin", { fg = p.pink })
hi("@constant.macro", { fg = p.pink })
hi("@boolean", { fg = p.pink })
hi("@number", { fg = p.pink })
hi("@number.float", { fg = p.pink })

hi("@type", { fg = p.yellow })
hi("@type.builtin", { fg = p.yellow })
hi("@type.definition", { fg = p.yellow })
hi("@constructor", { fg = p.yellow })
hi("@attribute", { fg = p.yellow_pale })
hi("@attribute.builtin", { fg = p.yellow_pale })

hi("@function", { fg = p.yellow })
hi("@function.builtin", { fg = p.yellow })
hi("@function.call", { fg = p.yellow })
hi("@function.macro", { fg = p.yellow })
hi("@function.method", { fg = p.yellow })
hi("@function.method.call", { fg = p.yellow })

hi("@variable", { fg = p.cyan })
hi("@variable.builtin", { fg = p.pink })
hi("@variable.parameter", { fg = p.cyan })
hi("@variable.member", { fg = p.cyan })
hi("@property", { fg = p.cyan })
hi("@module", { fg = p.yellow_soft })
hi("@module.builtin", { fg = p.yellow_soft })
hi("@label", { fg = p.pink })

hi("@punctuation.delimiter", { fg = p.fg })
hi("@punctuation.bracket", { fg = p.yellow_soft })
hi("@punctuation.special", { fg = p.orange })

hi("@tag", { fg = p.yellow })
hi("@tag.builtin", { fg = p.yellow })
hi("@tag.attribute", { fg = p.yellow_pale })
hi("@tag.delimiter", { fg = p.shadow })

hi("@markup.heading", { fg = p.yellow, bold = true })
hi("@markup.strong", { bold = true })
hi("@markup.italic", { italic = true })
hi("@markup.strikethrough", { strikethrough = true })
hi("@markup.link", { fg = p.cyan })
hi("@markup.link.url", { fg = p.cyan, underline = true })
hi("@markup.raw", { fg = p.green })
hi("@markup.list", { fg = p.orange })
hi("@markup.quote", { fg = p.shadow, italic = true })

hi("@diff.plus", { link = "Added" })
hi("@diff.minus", { link = "Removed" })
hi("@diff.delta", { link = "Changed" })

-- Rainbow delimiters (matches Emacs shades-of-purple rainbow-delimiters-depth-1..4)
hi("RainbowDelimiterRed", { fg = p.pink })
hi("RainbowDelimiterViolet", { fg = p.purple })
hi("RainbowDelimiterGreen", { fg = p.green })
hi("RainbowDelimiterCyan", { fg = p.cyan })
hi("RainbowDelimiterYellow", { fg = p.yellow })
hi("RainbowDelimiterOrange", { fg = p.orange })
hi("RainbowDelimiterBlue", { fg = p.shadow })

-- Terminal ANSI palette (matches shades-of-purple.itermcolors)
vim.g.terminal_color_0 = "#000000"
vim.g.terminal_color_1 = "#D90429"
vim.g.terminal_color_2 = "#3AD900"
vim.g.terminal_color_3 = "#FFE700"
vim.g.terminal_color_4 = "#6943FF"
vim.g.terminal_color_5 = "#FF2C70"
vim.g.terminal_color_6 = "#00C5C7"
vim.g.terminal_color_7 = "#C7C7C7"
vim.g.terminal_color_8 = "#686868"
vim.g.terminal_color_9 = "#F92A1C"
vim.g.terminal_color_10 = "#43D426"
vim.g.terminal_color_11 = "#F1D000"
vim.g.terminal_color_12 = "#6871FF"
vim.g.terminal_color_13 = "#FF77FF"
vim.g.terminal_color_14 = "#79E8FB"
vim.g.terminal_color_15 = "#FFFFFF"
