local icu = assert(require("cjk-motion.icu"), "cjk-motion requires LuaJIT and system ICU")
local japanese = vim.regex("[ぁ-ゖァ-ヺー々㐀-䶿一-鿿豈-﫿𠀀-𲎯]")

return {
  matches = function(text) return japanese:match_str(text) ~= nil end,
  boundaries = function(line) return icu(line, "ja") end,
}
