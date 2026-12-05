-- nvim --headless -u NONE -i NONE -l tests/api.lua
vim.opt.runtimepath:prepend(vim.fn.getcwd())
local cjk = require("cjk-motion")
local line = "我能吞下玻璃而不伤身体"
local function unloaded(...)
  for _, name in ipairs({ ... }) do
    assert(not package.loaded["cjk-motion." .. name], name .. " loaded prematurely")
  end
end
assert(cjk.api_version == 1)
unloaded("matcher", "readings", "icu", "motions", "adapters.native", "adapters.sneak", "adapters.easymotion")
assert(vim.fn.maparg("w", "n") == "" and vim.fn.exists(":CjkMotionPinyin") == 0)
assert(cjk.has_han(line) and not cjk.has_han("abc"))
assert(vim.deep_equal(cjk.scan("ababa", "aba"), { 1, 3 }))
unloaded("icu", "readings", "adapters.native")
local scan = cjk.compile("ut", { mode = "mspy" })
assert(vim.deep_equal(scan(line), { 28 }))
assert(vim.deep_equal(cjk.scan(line, "bl"), { 13 }))
unloaded("icu", "motions", "adapters.native", "adapters.sneak", "adapters.easymotion")
local count = 0
cjk.register_adapter("example", function(api)
  count = count + 1
  return { matches = api.compile("bl") }
end)
assert(count == 0)
assert(cjk.adapter("example").matches(line)[1] == 13)
assert(cjk.adapter("example") == cjk.adapter("example") and count == 1)
assert(not pcall(cjk.register_adapter, "example", function() end))
assert(not pcall(cjk.adapter, "missing"))
assert(vim.fn.maparg("f", "n") == "")
cjk.setup({ pinyin = "mspy" })
assert(cjk.scan(line, "ut")[1] == 28)
unloaded("icu", "adapters.sneak", "adapters.easymotion", "pattern")
assert(type(cjk.adapter("sneak").setup) == "function")
unloaded("adapters.easymotion", "pattern")
assert(type(cjk.adapter("easymotion").mapping) == "function")
print("Passed API and lazy-loading checks")
