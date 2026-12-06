local api, fn = vim.api, vim.fn
local M = {}
local provider, cache
local managed = -1

function M.configure(adapter)
  provider, cache = adapter, {}
end

-- Scan UTF-8 directly unless Neovim groups code points into a single character.
local function characters(line)
  if fn.strchars(line, 1) == vim.str_utfindex(line, "utf-32") then
    return line:gmatch("[^\128-\191][\128-\191]*")
  end
  local chars, i = fn.split(line, [[\zs]]), 0
  return function()
    i = i + 1
    return chars[i]
  end
end

-- Store sorted end offsets. Only mixed text needs per-word class and width.
local function tokens(line, split)
  if cache.line == line and cache.split == split and cache.keyword == vim.bo.iskeyword then
    return cache.words
  end
  local breaks = provider.matches(line) and provider.boundaries(line) or {}
  local words = breaks
  local width = provider.fixed_width and provider.fixed_width(line)
  if #breaks > 0 and width then
    words.width = width
  else
    local classes, last, seen = {}, {}, {}
    words = { classes = classes, last = last }
    local offset, boundary, n = 0, 1, 0
    for char in characters(line) do
      local class = seen[char]
      if not class then
        class = provider.matches(char) and managed or fn.charclass(char)
        seen[char] = class
      end
      while breaks[boundary] and breaks[boundary] < offset do boundary = boundary + 1 end
      local boundary_here
      if split then class, boundary_here = split(line, offset, class) end
      if boundary_here or class ~= classes[n] or (class == managed and breaks[boundary] == offset) then
        n = n + 1
        classes[n] = class
      end
      last[n] = offset
      offset = offset + #char
      words[n] = offset
    end
    if n == 0 then words[1] = 0 end
  end
  cache = { line = line, split = split, keyword = vim.bo.iskeyword, words = words }
  return words
end

local function at(words, i)
  local stop = words[i]
  if not stop then return end
  if stop == 0 then return { first = 0, last = 0, stop = 0, empty = true } end
  local class = words.classes and words.classes[i] or managed
  return {
    first = words[i - 1] or 0, last = words.last and words.last[i] or stop - words.width,
    stop = stop, class = class, space = class == 0,
  }
end

local function locate(line, col, split)
  local words = tokens(line, split)
  local lo, hi = 1, #words
  while lo < hi do
    local mid = math.floor((lo + hi) / 2)
    if col < words[mid] then hi = mid else lo = mid + 1 end
  end
  return words, lo
end

-- Walk lazily across lines. Empty lines count for w, b and ge, but not e.
local function walker(row, col, dir, split)
  local words, index = locate(fn.getline(row), col, split)
  local function step(skip_space, skip_empty)
    repeat
      index = index + dir
      if not words[index] then
        local next_row = row + dir
        if next_row < 1 or next_row > api.nvim_buf_line_count(0) then
          return nil, row
        end
        row = next_row
        words = tokens(fn.getline(row), split)
        index = dir == 1 and 1 or #words
      end
      local word = at(words, index)
      if not (skip_space and word.space or skip_empty and word.empty) then
        return word, row
      end
    until false
  end
  return at(words, index), step
end

local function cursor(row, col)
  api.nvim_win_set_cursor(0, { row, col })
end

function M.move(key, split)
  local row, col = unpack(api.nvim_win_get_cursor(0))
  local forward = key == "w" or key == "e"
  local ending = key == "e" or key == "ge"
  local pending = fn.mode(1):sub(1, 2) == "no"
  local word, step = walker(row, col, forward and 1 or -1, split)
  local count = vim.v.count1
  local limit
  local change = pending and vim.v.operator == "c" and key == "w"
    and not word.space and not word.empty and vim.o.cpoptions:find("_", 1, true)
  if change or (not word.space and (key == "b" and col > word.first or key == "e" and col < word.last)) then
    count = count - 1
  end
  ending = ending or change
  for i = 1, count do
    local next_word, next_row = step(true, forward and ending)
    if pending and key == "w" and not change and i == count and next_row ~= row and not word.empty then
      local words = tokens(fn.getline(row), split)
      word = at(words, #words)
      ending = true
      break
    end
    row = next_row
    if not next_word then
      local words = tokens(fn.getline(row), split)
      word = at(words, forward and #words or 1)
      ending = forward or key == "ge"
      limit = forward and word.last or 0
      if forward and not pending and fn.mode() == "v" then limit = word.stop end
      break
    end
    word = next_word
  end
  if pending and ending and fn.mode(1) ~= "noV" then
    vim.cmd("normal! v")
  end
  local target = limit or (ending and word.last or word.first)
  if ending and fn.mode() == "v" and vim.o.selection == "exclusive" and forward then
    target = word.stop
  end
  cursor(row, target)
end

local function select_range(row, first, end_row, word)
  if fn.mode() == "v" or fn.mode() == "V" or fn.mode() == "\22" then
    vim.cmd("normal! \27")
  end
  cursor(row, first)
  vim.cmd("normal! v")
  cursor(end_row, vim.o.selection == "exclusive" and word.stop or word.last)
end

function M.object(key, split)
  local row, col = unpack(api.nvim_win_get_cursor(0))
  local words, index = locate(fn.getline(row), col, split)
  local around = key == "aw"
  local anchor = fn.getpos("v")
  if fn.mode() == "v" and (anchor[2] ~= row or anchor[3] ~= col + 1) then
    local forward = anchor[2] < row or (anchor[2] == row and anchor[3] <= col)
    local word, step = walker(row, col, forward and 1 or -1, split)
    local count = vim.v.count1
    if forward and col < word.last or not forward and col > word.first then
      count = count - 1
    end
    for _ = 1, count do
      local next_word, next_row = step(around or split, around)
      if not next_word then break end
      word, row = next_word, next_row
    end
    local last = vim.o.selection == "exclusive" and word.stop or word.last
    cursor(row, forward and last or word.first)
    return
  end
  local word, step = walker(row, col, 1, split)
  local first, end_row = word.first, row
  local leading = word.space or word.empty
  local count = vim.v.count1 - 1
  if around and leading then
    count = count + 1
  end
  for _ = 1, count do
    local next_word, next_row = step(around or split, around)
    if not next_word then break end
    word, end_row = next_word, next_row
  end
  if around and not leading then
    local after, after_row = step()
    if after and after.space and after_row == end_row then
      word = after
    elseif index > 2 and at(words, index - 1).space then
      first = at(words, index - 1).first
    end
  end
  if word.empty and end_row > row then
    end_row = end_row - 1
    local eol = #fn.getline(end_row)
    word = { last = eol, stop = eol }
  end
  select_range(row, first, end_row, word)
end

function M.mouse()
  local mouse, mode = fn.getmousepos(), fn.mode()
  if (mode ~= "v" and mode ~= "s") or mouse.winid ~= api.nvim_get_current_win()
      or mouse.line ~= fn.line(".") or mouse.column < 1 then
    return
  end
  local line = api.nvim_get_current_line()
  if mouse.column > #line or not provider.matches(line) then return end
  local words, index = locate(line, mouse.column - 1)
  local word = at(words, index)
  if word.class == managed then
    cursor(mouse.line, word.first)
    vim.cmd(mode == "s" and "normal! \7o\7" or "normal! o")
    cursor(mouse.line, vim.o.selection == "exclusive" and word.stop or word.last)
  end
end

function M.edit(key)
  local cmd = fn.mode() == "c"
  local line = cmd and fn.getcmdline() or api.nvim_get_current_line()
  local col = (cmd and fn.getcmdpos() or fn.col(".")) - 1
  local delete = key == "<C-w>"
  local fallback = delete and not cmd and "<C-g>u<C-w>" or key
  if not provider.matches(line) then return fallback end
  local right = key:find("Right")
  if right and col >= #line or not right and col == 0 then return fallback end
  local words, index = locate(line, right and col or col - 1)
  if not right and at(words, index).space then index = index - 1 end
  local word = at(words, index)
  if not word or word.class ~= managed then return fallback end
  if right then
    if not words[index + 1] or at(words, index + 1).class ~= managed then return fallback end
    return ("<Right>"):rep(fn.strchars(line:sub(col + 1, word.stop), 1))
  end
  local length = fn.strchars(line:sub(word.first + 1, col), 1)
  if delete then
    -- Backspace can erase multiple spaces when softtabstop is enabled.
    if not cmd and col > word.stop then
      return "<C-g>u" .. ("<C-g>U<Left>"):rep(length) .. ("<Del>"):rep(length)
    end
    return (cmd and "" or "<C-g>u") .. ("<BS>"):rep(length)
  end
  return ("<Left>"):rep(length)
end

function M.search(key)
  local line = api.nvim_get_current_line()
  if not provider.matches(line) then return key end
  local words, index = locate(line, fn.col(".") - 1)
  local word = at(words, index)
  if word.class ~= managed then return key end
  if key == "<C-r><C-w>" then return line:sub(word.first + 1, word.stop) end
  local direction = key:find("#") and "?" or "/"
  return direction .. line:sub(word.first + 1, word.stop) .. "<CR>"
end

-- Return native keys for motions that cannot reach text handled by the provider.
function M.mapping(key)
  local backward = key == "b" or key == "ge"
  local row = fn.line(".")
  if backward and row == 1 and fn.col(".") == 1 then return key end
  local object = key == "iw" or key == "aw"
  if key == "iw" and vim.v.count1 == 1 and fn.getline(row) == "" then return key end
  local lookahead = vim.v.count1
  if key == "iw" or key == "w" or key == "ge" then lookahead = lookahead - 1 end
  for _ = 0, lookahead do
    if fn.foldclosed(row) ~= -1 then return key end
    if provider.matches(fn.getline(row)) then
      local method = object and "object" or "move"
      return ("<Cmd>lua require('cjk-motion.motions').%s('%s')<CR>"):format(method, key)
    end
    row = backward and fn.prevnonblank(row - 1) or fn.nextnonblank(row + 1)
    if row == 0 then break end
  end
  return key
end

return M
