local M = {}
M.han_pattern = "[㐀-䶿一-鿿豈-﫿𠀀-𲎯]"
local han = vim.regex(M.han_pattern)

local mspy = { zh = "v", ch = "i", sh = "u" }

-- Read a key without allocating a substring for every character.
local function codepoint(line, i, a)
  local b, c, d = line:byte(i + 1, i + 3)
  if not c or b < 128 or b > 191 or c < 128 or c > 191 then return end
  if a < 240 then return (a - 224) * 4096 + (b - 128) * 64 + c - 128 end
  if d and d >= 128 and d <= 191 then
    return (a - 240) * 262144 + (b - 128) * 4096 + (c - 128) * 64 + d - 128
  end
end

-- Uppercase keys in the generated table distinguish zh, ch and sh.
local layouts = { pinyin = {}, mspy = {} }
for i = string.byte("a"), string.byte("z") do
  layouts.pinyin[i], layouts.mspy[i] = i, i
end
for pair, key in pairs(mspy) do
  local code = pair:upper():byte()
  layouts.pinyin[code], layouts.mspy[code] = pair:byte(), key:byte()
end
layouts.mspy[string.byte("a")] = string.byte("o")
layouts.mspy[string.byte("e")] = string.byte("o")

local function alias_matches(aliases, layout, wanted)
  if not aliases then return false end
  for _, syllable in ipairs(aliases) do
    local code = mspy[syllable:sub(1, 2)] and syllable:upper():byte() or syllable:byte()
    if layout[code] == wanted then return true end
  end
  return false
end

function M.has_han(line)
  for i = 1, #line do
    local a = line:byte(i)
    if a >= 227 and a <= 240 then return han:match_str(line) ~= nil end
  end
  return false
end

local pages
local function reading(line, i, a)
  pages = pages or require("cjk-motion.readings")
  local cp = codepoint(line, i, a)
  local page = cp and pages[math.floor(cp / 256)]
  return page and page:byte(cp % 256 + 1)
end

function M.initial_matches(line, i, a, mode, wanted, extra, index)
  local code = index and index[math.ceil(i / 3)] or reading(line, i, a)
  local layout = layouts[mode]
  if code and layout[code] == wanted then return true end
  return extra and alias_matches(extra[line:sub(i, i + (a < 240 and 2 or 3))], layout, wanted)
end

-- Cache raw readings by exact text, independently of layout and aliases.
local max_lines, max_bytes = 512, 65536
local cache, queue, head, size, bytes = {}, {}, 0, 0, 0
local function line_index(line)
  if #line > 4096 then return end
  if cache[line] then return cache[line] end
  -- Each indexed UTF-8 sequence occupies at least three bytes.
  local index = {}
  for i = 1, #line do
    local a = line:byte(i)
    if a >= 227 and a <= 240 then index[math.ceil(i / 3)] = reading(line, i, a) or 0 end
  end
  while bytes + #line > max_bytes or size == max_lines do
    local old = queue[head]
    cache[old], queue[head] = nil, nil
    head, size, bytes = (head + 1) % max_lines, size - 1, bytes - #old
  end
  queue[(head + size) % max_lines], cache[line] = line, index
  size, bytes = size + 1, bytes + #line
  return index
end

function M.compile(query, opts)
  opts = opts or {}
  local mode = opts.mode or vim.g.cjk_motion_pinyin or "pinyin"
  local extra = opts.readings or vim.g.cjk_motion_readings
  if opts.ignorecase then query = query:lower() end
  local pinyin = layouts[mode] and query:find("[a-z]")
  return function(line)
    local hits = {}
    if query == "" or #line < #query then return hits end
    if opts.ignorecase then line = line:lower() end
    if not pinyin or not M.has_han(line) then
      local i = line:find(query, 1, true)
      while i do
        hits[#hits + 1] = i
        i = line:find(query, i + 1, true)
      end
      return hits
    end
    local index = line_index(line)
    for start = 1, #line - #query + 1 do
      local i = start
      for j = 1, #query do
        local a, wanted = line:byte(i), query:byte(j)
        if a == wanted then
          i = i + 1
        elseif a and a >= 227 and a <= 240 and wanted >= 97 and wanted <= 122
          and M.initial_matches(line, i, a, mode, wanted, extra, index) then
          i = i + (a < 240 and 3 or 4)
        else
          break
        end
        if j == #query then hits[#hits + 1] = start end
      end
    end
    return hits
  end
end

function M.scan(line, query, opts)
  return M.compile(query, opts)(line)
end

return M
