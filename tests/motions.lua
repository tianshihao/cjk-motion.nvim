-- Run from the repository root with nvim --headless -u NONE -i NONE -l tests/motions.lua
vim.opt.runtimepath:prepend(vim.fn.getcwd())
require("cjk-motion").setup()
vim.opt.showmode = false
vim.opt.shortmess:append("sS")

local api = vim.api
local failures, total = {}, 0

-- A pipe marks the cursor, so test cases remain readable across UTF-8 byte widths.
local function check(before, keys, expected, yank)
  total = total + 1
  local prefix, suffix = before:match("^(.-)|(.*)$")
  local rows = vim.split(prefix, "\n", { plain = true })
  api.nvim_buf_set_lines(0, 0, -1, false, vim.split(prefix .. suffix, "\n", { plain = true }))
  api.nvim_win_set_cursor(0, { #rows, #rows[#rows] })
  vim.fn.setreg('"', "")
  api.nvim_feedkeys(api.nvim_replace_termcodes(keys, true, false, true), "mxt", false)
  local lines = api.nvim_buf_get_lines(0, 0, -1, false)
  if expected:find("|", 1, true) then
    local row, col = unpack(api.nvim_win_get_cursor(0))
    lines[row] = lines[row]:sub(1, col) .. "|" .. lines[row]:sub(col + 1)
  end
  local actual = table.concat(lines, "\n")
  if actual ~= expected or (yank and vim.fn.getreg('"') ~= yank) then
    table.insert(failures, ("%s on %q expected %q, got %q"):format(keys, before, yank or expected,
      yank and vim.fn.getreg('"') or actual))
  end
end

check("|你好世界中文测试", "w", "你好|世界中文测试")
check("你|好世界中文测试", "2w", "你好世界|中文测试")
check("你好世界|中文测试", "b", "你好|世界中文测试")
check("你好世界中|文测试", "2b", "你好|世界中文测试")
check("|你好世界中文测试", "e", "你|好世界中文测试")
check("你|好世界中文测试", "2e", "你好世界中|文测试")
check("你好世|界中文测试", "ge", "你|好世界中文测试")
check("你好世界|中文测试", "2ge", "你|好世界中文测试")
check("|foo_bar你好世界，中文测试", "2w", "foo_bar你好|世界，中文测试")
check("你好|世界，中文测试", "2w", "你好世界，|中文测试")
check("你好|世界\n  中文测试", "2w", "你好世界\n  中文|测试")
check("你好世界\n  |中文测试", "b", "你好|世界\n  中文测试")
check("|你好世界 foo_bar", "W", "你好世界 |foo_bar")
check("|foo_bar.baz", "w", "foo_bar|.baz")

check("|你好世界中文测试", "dw", "世界中文测试")
check("|你好世界中文测试", "d2w", "中文测试")
check("你好|世界\n中文测试", "dw", "你好\n中文测试")
check("你好|世界  中文测试", "cwX<Esc>", "你好X  中文测试")
check("你好|世界中文测试", "de", "你好中文测试")
check("你好世界|中文测试", "db", "你好中文测试")
check("你好世|界中文测试", "diw", "你好中文测试")
check("你好世|界  中文测试", "daw", "你好中文测试")
check("你好世|界中文测试", "ciwX<Esc>", "你好X中文测试")
check("你好世|界中文测试", "yiw", "你好世界中文测试", "世界")
check("你好世|界中文测试", "viwy", "你好世界中文测试", "世界")
check("|你好世界中文测试", "vey", "你好世界中文测试", "你好")

check("|你好世界北京上海", "dw.", "北京上海")
check("|你好世界北京上海", "d2iw", "北京上海")
check("|你好世界北京上海", "2dw", "北京上海")
check("|你好世界你好中文", "*", "你好世界|你好中文")
check("你好世界|你好中文", "#", "|你好世界你好中文")
check("|你好世界", "A<C-w><Esc>", "你好")
check("|你好世界", "A<C-Left>X<Esc>", "你好X世界")
check("|你好世界", "i<C-Right>X<Esc>", "你好X世界")
check("|你好世界", "<S-Right>", "你好|世界")
check("你好|世界", "<S-Left>", "|你好世界")

check("|你好世界中文测试", "viwiwy", "你好世界中文测试", "你好世界")
check("|你好世界中文测试", "2d2w", "")
check("你|好世界", "ge", "|你好世界")
check("|你好世界", "2e", "你好世|界")
check("|你好世界\n\n中文测试", "3e", "你好世界\n\n中|文测试")
check("你好世界\n|\n中文测试", "diw", "你好世界\n\n中文测试")
check("🙂|你好世界", "w", "🙂你好|世界")
check("|你好世界", "A<C-w><C-w><Esc>", "")
vim.o.softtabstop = 2
check("|你好世界    ", "A<C-w><Esc>", "你好")
check("|你好世界\t  ", "A<C-w><Esc>", "你好")
check("你好|世界中文", ":let @a = '<C-r><C-w>'<CR>", "你好世界中文")
assert(vim.fn.getreg("a") == "世界")
check("|你好世界", ":let @a = '你好世界<C-w>'<CR>", "你好世界")
assert(vim.fn.getreg("a") == "你好")

vim.g.mapleader = " "
require("cjk-motion.camel").setup()
check("|getUserID", " mw", "get|UserID")
check("|UserProfileName", "2 mw", "UserProfile|Name")
check("getUser|ID", " mb", "get|UserID")
check("getUs|erID", " mb", "get|UserID")
check("|HTTPServer2Port", " me", "HTT|PServer2Port")
check("|HTTPServer2Port", "2 me", "HTTPServe|r2Port")
check("|HTTPServer2Port", "3 mw", "HTTPServer2|Port")
check("|user__profile_name", "2 mw", "user__profile_|name")
check("user__profile_|name", "2 mb", "|user__profile_name")
check("你好|getUserID世界", " mw", "你好get|UserID世界")
check("你好|getUserID世界", "w", "你好getUserID|世界")
check("你好|getUserID世界", "2 mw", "你好getUser|ID世界")
check("|getUserID\n  HTTPServer", "3 mw", "getUserID\n  |HTTPServer")
check("|getUserID", "d mw", "UserID")
check("|getUserID", "d2 me", "ID")
check("|getUserID", "d mw.", "ID")
check("getUs|erID", "di w", "getID")
check("getUs|erID", "ci wNew<Esc>", "getNewID")
check("getUs|erID", "vi wy", "getUserID", "User")
check("get|UserID", "y2i w", "getUserID", "UserID")
check("|user_profile_name", "y2i w", "user_profile_name", "user_profile")
check("|user_profile_name", "c mwother<Esc>", "other_profile_name")
check("|user_profile_name", "w", "user_profile_nam|e")

assert(#failures == 0, table.concat(failures, "\n"))
print(("Passed %d cjk-motion checks"):format(total))
