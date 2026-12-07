local ffi = require("ffi")
local ext = ({ OSX = "dylib", Windows = "dll", Linux = "so" })[ffi.os]
assert(ext, "cjk-motion: no bundled ICU target for " .. ffi.os)
local root = vim.fs.dirname(vim.fs.dirname(vim.fs.dirname(debug.getinfo(1, "S").source:sub(2))))
local path = vim.fs.joinpath(root, "lib", "cjk_icu." .. ext)
local ok, icu = pcall(ffi.load, path)
if not ok then
  error(("cjk-motion: cannot load %s. Run CJK_ICU_SOURCE_BUILD=1 bash tools/build_icu.sh from %s.\n%s"):format(path, root, icu))
end

ffi.cdef[[
  void *cjk_open(const char *locale);
  void cjk_close(void *iter);
  int32_t cjk_breaks(void *iter, const char *text, int32_t length, int32_t *offsets);
]]

local iterators = {}
local capacity = 256
local buffer = ffi.new("int32_t[?]", capacity)
return function(line, locale)
  if #line == 0 then return {} end
  local iter = iterators[locale]
  if not iter then
    local ptr = icu.cjk_open(locale)
    assert(ptr ~= nil, "cjk-motion: ICU could not open the " .. locale .. " word iterator")
    iter = ffi.gc(ptr, icu.cjk_close)
    iterators[locale] = iter
  end
  -- Keep a small shared scratch buffer and release allocations for long lines.
  if #line > capacity and #line <= 16384 then
    capacity = math.min(16384, #line * 2)
    buffer = ffi.new("int32_t[?]", capacity)
  end
  local offsets = #line <= capacity and buffer or ffi.new("int32_t[?]", #line)
  local n = icu.cjk_breaks(iter, line, #line, offsets)
  assert(n >= 0, "cjk-motion: ICU word segmentation failed")
  local breaks = {}
  for i = 1, n do breaks[i] = offsets[i - 1] end
  return breaks
end
