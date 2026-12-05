local han = vim.regex("[㐀-䶿一-鿿豈-﫿𠀀-𲎯]")

return {
  pinyin = true,
  matches = function(text) return han:match_str(text) ~= nil end,
  boundaries = function(line) return require("cjk-motion.icu")(line, "zh") end,
  -- Common BMP Han (U+4E00..U+9FFF) occupy three bytes each.
  fixed_width = function(line)
    if #line > 0 and not line:find("[^\128-\191\228-\233]") and not line:find("\228[\128-\183]") then
      return 3
    end
  end,
}
