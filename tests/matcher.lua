-- Run with nvim --headless -u NONE -i NONE -l tests/matcher.lua
vim.opt.runtimepath:prepend(vim.fn.getcwd())
local matcher = require("cjk-motion.matcher")
local total = 0
local function check(line, query, expected, opts)
  local actual = matcher.scan(line, query, opts)
  assert(vim.deep_equal(actual, expected), ("%s / %s: expected %s, got %s"):format(
    line, query, vim.inspect(expected), vim.inspect(actual)))
  total = total + 1
end

check("abcABC", "ab", { 1 })
check("abcABC", "Ab", { 1, 4 }, { ignorecase = true })
check("aaaa", "aa", { 1, 2, 3 })
check("a.*b", ".*", { 2 })
check("", "", {})
check("中z", "z", { 4 }, { mode = "off" })
check("中国中国", "中国", { 1, 7 })
assert(not package.loaded["cjk-motion.readings"])
check("a中国zgz国中g", "zg", { 2, 8, 10, 14 })
check("a中国zgz国中g", "中g", { 2, 14 })
check("a中国zgz国中g", "z国", { 2, 10 })
check("中中中", "zz", { 1, 4 })
check("中文", "zwq", {})
check("🙂á中国", "zg", { 8 })
check("我𠀀中", "hz", { 4 })
check("上海SHsh", "SH", { 7 })
check("上海SHsh", "sh", { 1, 7, 9 }, { ignorecase = true })
check("上海SHsh", "sh", { 7, 9 }, { ignorecase = true, mode = "off" })
check("上海SHsh", "uh", { 1 }, { mode = "mspy" })
check("行行", "vh", { 1 }, { mode = "mspy", readings = { ["行"] = { "zhang", "hang" } } })
vim.g.cjk_motion_readings = { ["行"] = { "zhang" } }
vim.g.cjk_motion_pinyin = "mspy"
check("行中", "vv", { 1 })
vim.g.cjk_motion_readings = nil
check("行中", "vv", {})
vim.g.cjk_motion_pinyin = "pinyin"
check("行中", "xz", { 1 })
local scan = matcher.compile("zg")
for i = 1, 1200 do
  local prefix = ("我"):rep(i % 100) .. i
  assert(vim.deep_equal(scan(prefix .. "中国"), { #prefix + 1 }))
end
assert(vim.deep_equal(scan(("我"):rep(5000) .. "中国"), { 15001 }))
assert(vim.deep_equal(scan("a中国"), { 2 }))
assert(vim.deep_equal(scan("a美国"), {}))
assert(vim.deep_equal(scan("a中国"), { 2 }))
print(("Passed %d matcher checks and cache churn"):format(total))
