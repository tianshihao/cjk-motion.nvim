local ok, ffi = pcall(require, "ffi")
if not ok or (ffi.os ~= "OSX" and ffi.os ~= "Windows") then
  return false
end

ffi.cdef[[
  typedef struct UBreakIterator UBreakIterator;
  typedef struct UText UText;
  UText *utext_openUTF8(UText *, const char *, int64_t, int32_t *);
  UText *utext_close(UText *);
  UBreakIterator *ubrk_open(int32_t, const char *, const uint16_t *, int32_t, int32_t *);
  void ubrk_setUText(UBreakIterator *, UText *, int32_t *);
  void ubrk_setText(UBreakIterator *, const uint16_t *, int32_t, int32_t *);
  int32_t ubrk_next(UBreakIterator *);
  void ubrk_close(UBreakIterator *);
]]

local loaded, icu = pcall(ffi.load, ffi.os == "OSX" and "/usr/lib/libicucore.A.dylib" or "icu.dll")
if not loaded then
  return false
end

-- UText reports UTF-8 byte offsets, just like nvim_win_set_cursor.
local UBRK_WORD = 1
local iterators = {}
return function(line, locale)
  local iter = iterators[locale]
  local status = ffi.new("int32_t[1]")
  if not iter then
    local ptr = icu.ubrk_open(UBRK_WORD, locale, nil, 0, status)
    if ptr == nil then return {} end
    iter = ffi.gc(ptr, icu.ubrk_close)
    iterators[locale] = iter
  end
  local text = icu.utext_openUTF8(nil, line, #line, status)
  if text == nil then return {} end
  icu.ubrk_setUText(iter, text, status)
  icu.utext_close(text)
  local breaks = {}
  if status[0] <= 0 then
    local offset = icu.ubrk_next(iter)
    while offset >= 0 do
      breaks[#breaks + 1] = offset
      offset = icu.ubrk_next(iter)
    end
  end
  -- Detach ICU's shallow reference before Lua can reclaim the string.
  status[0] = 0
  icu.ubrk_setText(iter, nil, 0, status)
  return breaks
end
