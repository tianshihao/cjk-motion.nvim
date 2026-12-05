-- Run with nvim --headless -u NONE -i NONE -l tests/easymotion.lua
local api = vim.api
vim.opt.runtimepath:prepend(vim.fn.getcwd())
vim.opt.runtimepath:append(vim.env.EASYMOTION_PATH or vim.fn.stdpath("data") .. "/lazy/vim-easymotion")
vim.g.EasyMotion_do_mapping = 0
vim.g.EasyMotion_keys = "hklyuiopnm,qwertzxcvbasdgjf;"
vim.g.EasyMotion_smartcase = 1
vim.g.EasyMotion_verbose = 0
vim.cmd("runtime plugin/EasyMotion.vim")
assert(vim.g.EasyMotion_loaded == 1, "Set EASYMOTION_PATH to a vim-easymotion checkout")
require("cjk-motion").setup()
local em = require("cjk-motion").adapter("easymotion")
for _, key in ipairs({ "s", "f", "F", "t", "T", "2s", "2f", "2F", "2t", "2T", "bdt", "bd2t", "/" }) do
  vim.keymap.set({ "n", "o", "x" }, " " .. key, function() return em.mapping(key) end, { expr = true, silent = true })
end

local total = 0
local function check(before, keys, expected)
  local prefix, suffix = before:match("^(.-)|(.*)$")
  local row = #vim.split(prefix, "\n")
  api.nvim_buf_set_lines(0, 0, -1, false, vim.split(prefix .. suffix, "\n"))
  api.nvim_win_set_cursor(0, { row, #prefix:match("[^\n]*$") })
  vim.cmd("redraw!")
  api.nvim_feedkeys(vim.keycode(keys), "mxt", false)
  local lines = api.nvim_buf_get_lines(0, 0, -1, false)
  local r, c = unpack(api.nvim_win_get_cursor(0))
  lines[r] = lines[r]:sub(1, c) .. "|" .. lines[r]:sub(c + 1)
  local actual = table.concat(lines, "\n")
  assert(actual == expected, ("%s %s: expected %s, got %s"):format(before, keys, expected, actual))
  total = total + 1
end

check("|abcX", " sx", "abc|X")
check("|我爱中国", " sz", "我爱|中国")
check("|我爱中国", " 2szg", "我爱|中国")
check("|abc\n中国", " fz", "abc\n|中国")
check("中国a|b", " Fz", "|中国ab")
check("|我爱中国", " tz", "我|爱中国")
check("中国a|b", " Tz", "中|国ab")
check("|我爱中国", " bd2tzg", "我|爱中国")
check("中国a|b", " bdtz", "中|国ab")
check("|a中b字", " szh", "a|中b字")
check("|a中b字", " szk", "a中b|字")
check("|a中b字", " sz<Esc>", "|a中b字")
vim.wo.scrolloff = 3
check("|a中国", " /zg<CR>", "a|中国")
assert(vim.wo.scrolloff == 3)
check("|a中国", " /中.<CR>", "a|中国")
check("|a中国", " /zg<Esc>", "|a中国")
check("|a中g", " 2szg", "a|中g")
check("|a中.", " 2sz.", "a|中.")
check("|a中bZ", " sZ", "a中b|Z")
check("|a中国", "c szQ<Esc>", "|Q国")
check("|a中国", "d fz", "|国")
check("|a中国", "d sz", "|国")
check("中国a|b", "d sz", "|b")
check("|a中国", "v szd", "|国")
check("|a中国", "d sq", "|a中国")
check("|a中国", "d s<Esc>", "|a中国")
vim.cmd("CjkMotionPinyin mspy")
check("|我能吞下玻璃而不伤身体", " 2sut", "我能吞下玻璃而不伤|身体")
check("|a中国", " 2svg", "a|中国")
vim.cmd("CjkMotionPinyin off")
check("|a中国", " sz", "|a中国")
print(("EasyMotion: %d checks passed"):format(total))
