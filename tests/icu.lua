-- nvim --headless -u NONE -i NONE -l tests/icu.lua
vim.opt.runtimepath:prepend(vim.fn.getcwd())
local cjk = require("cjk-motion")
local text = "我能吞下玻璃而不伤身体"
local function check(line, language)
  local ends = cjk.boundaries(line, language)
  local previous = 0
  for _, offset in ipairs(ends) do
    assert(offset > previous and offset <= #line)
    local byte = line:byte(offset + 1)
    assert(not byte or byte < 128 or byte >= 192)
    previous = offset
  end
  assert(previous == #line)
  return ends
end
assert(not package.loaded["cjk-motion.icu"])
assert(vim.deep_equal(check(text, "zh"), { 6, 12, 18, 24, 27, 33 }))
assert(vim.deep_equal(check("你好世界", "zh"), { 6, 12 }))
assert(check("東京都に住んでいます", "ja")[1] == 6)
check("", "zh")
check("ab\0cd🙂" .. text, "zh")
check(("ab "):rep(10000), "zh")
collectgarbage("collect")
check(text, "zh")
assert(not package.loaded["cjk-motion.motions"])
print("Passed private ICU checks")
