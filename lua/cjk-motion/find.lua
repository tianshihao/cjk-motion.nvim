local api, fn = vim.api, vim.fn
local M = {}
local modes = { "pinyin", "mspy", "off" }
local last
local matcher = require("cjk-motion.matcher")

local function target(key, mode, query, repeating)
  local line = api.nvim_get_current_line()
  local forward = key == key:lower()
  local till = key:lower() == "t"
  local count, col = vim.v.count1, fn.col(".")
  local step = forward and 1 or -1
  if repeating and till and count == 1 and not vim.o.cpoptions:find(";", 1, true) then
    col = fn.byteidx(line, fn.charidx(line, col - 1) + step) + 1
    if col == 0 then return end
  end
  local matches = matcher.initial_matches
  local extra, wanted = vim.g.cjk_motion_readings, query:byte()
  local i = col + step
  while i > 0 and i <= #line do
    local a = line:byte(i)
    local hit = a == wanted
    if a >= 227 and a <= 240 then
      hit = matches(line, i, a, mode, wanted, extra)
    end
    if hit then
      count = count - 1
      if count == 0 then
        local char = line:sub(i, i + (a < 128 and 0 or a < 240 and 2 or 3))
        local dest = i - 1
        if till then dest = fn.byteidx(line, fn.charidx(line, dest) - step) end
        return dest, char
      end
    end
    i = i + step
  end
end

-- Put the query in the command so dot-repeat resolves it on the new line.
function M.jump(key, mode, query, repeating)
  local col, char = target(key, mode, query, repeating)
  if not col then return end
  local forward = key == key:lower()
  if forward and fn.mode(1) == "no" then vim.cmd("normal! v") end
  if forward and fn.mode() == "v" and vim.o.selection == "exclusive" then
    local line = api.nvim_get_current_line()
    col = fn.byteidx(line, fn.charidx(line, col) + 1)
  end
  api.nvim_win_set_cursor(0, { fn.line("."), col })
  local original = repeating and last and last.key or key
  fn.setcharsearch({ char = char, forward = original == original:lower() and 1 or 0,
    ["until"] = original:lower() == "t" and 1 or 0 })
  last = { key = original, mode = mode, query = query, char = char }
end

local function cancel()
  return fn.mode(1):sub(1, 2) == "no" and "<Esc>" or "<Ignore>"
end

local function find(key)
  local mode = vim.g.cjk_motion_pinyin or "pinyin"
  if mode ~= "pinyin" and mode ~= "mspy" then return key end
  local repeating = key == ";" or key == ","
  local query
  if repeating then
    -- Neovim 0.12 may retain trailing bytes from a longer previous character.
    if not last or fn.getcharsearch().char:sub(1, #last.char) ~= last.char then return key end
    local reverse = key == ","
    key, mode, query = last.key, last.mode, last.query
    if reverse then key = key == key:lower() and key:upper() or key:lower() end
  else
    if not matcher.has_han(api.nvim_get_current_line()) then
      last = nil
      return key
    end
    local first = fn.getcharstr()
    if first == "\27" or first == "\3" then return cancel() end
    last = nil
    if first == "\22" then return key end
    if not first:match("^[a-z]$") then return key .. first end
    query = first
  end
  -- Cancel a failed operator before it can modify the buffer.
  if fn.mode(1):sub(1, 2) == "no" and not target(key, mode, query, repeating) then
    return "<Esc>"
  end
  return ("<Cmd>lua require('cjk-motion.find').jump(%q,%q,%q,%s)<CR>"):format(key, mode, query, repeating)
end

local function map(maps, lhs, key)
  vim.keymap.set(maps, lhs, function() return find(key) end,
    { expr = true, desc = "Pinyin character search: " .. key })
end

local installed = {}

local function bind(mode, key, plug)
  vim.keymap.set(mode, key, plug)
  installed[#installed + 1] = { mode, key, plug }
end

function M.clear()
  if #installed == 0 then return end
  for _, binding in ipairs(installed) do
    local mode, key, plug = unpack(binding)
    if fn.maparg(key, mode) == plug then vim.keymap.del(mode, key) end
  end
  installed, last = {}, nil
  vim.g.cjk_motion_pinyin = "off"
  api.nvim_del_user_command("CjkMotionPinyin")
end

function M.setup(opts)
  vim.g.cjk_motion_pinyin = opts.pinyin or "pinyin"
  vim.g.cjk_motion_readings = opts.readings
  local normal = opts.find_keys or {}
  for _, key in ipairs({ "f", "F", "t", "T", ";", "," }) do
    local plug = "<Plug>(CjkMotion-" .. key .. ")"
    map({ "n", "x", "o" }, plug, key)
    bind("n", normal[key] or key, plug)
    bind("x", key, plug)
    bind("o", key, plug)
  end
  api.nvim_create_user_command("CjkMotionPinyin", function(opts)
    if opts.args == "" then
      print(vim.g.cjk_motion_pinyin or "pinyin")
    elseif vim.tbl_contains(modes, opts.args) then
      vim.g.cjk_motion_pinyin, last = opts.args, nil
    else
      error("Expected pinyin, mspy or off")
    end
  end, { nargs = "?", complete = function() return modes end })
end

return M
