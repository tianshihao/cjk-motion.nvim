-- Run with nvim --headless -u NONE -i NONE -l tests/providers.lua
vim.opt.runtimepath:prepend(vim.fn.getcwd())
local api = vim.api
local plugin = require("cjk-motion")

local function check(line, keys, expected)
  api.nvim_buf_set_lines(0, 0, -1, false, { line })
  api.nvim_win_set_cursor(0, { 1, 0 })
  api.nvim_feedkeys(keys, "mxt", false)
  assert(vim.fn.col(".") == #expected + 1, line .. " " .. keys)
end

-- A fixture for the interface, not a Korean tokenizer.
local hangul = vim.regex("[가-힣]")
local sample = "한국어를공부합니다"
plugin.setup({
  provider = {
    matches = function(text) return hangul:match_str(text) ~= nil end,
    boundaries = function(line)
      assert(line == sample)
      return { #"한국어를", #line }
    end,
  },
})
assert(not package.loaded["cjk-motion.icu"])
check(sample, "w", "한국어를")
check(sample, "e", "한국어")
check("hello world", "w", "hello ")

plugin.setup({ provider = "ja" })
check("コンピューターサイエンス", "w", "コンピューター")
check("東京都に住んでいます", "w", "東京")
assert(not package.loaded["cjk-motion.find"])

plugin.setup({ provider = "zh" })
check("你好世界", "w", "你好")
check("我爱中国", "fz", "我爱")
plugin.setup({ provider = "ja" })
assert(vim.fn.maparg("f", "n") == "")
assert(vim.fn.exists(":CjkMotionPinyin") == 0)
check("我爱中国", "fz", "")
print("Passed provider checks")
