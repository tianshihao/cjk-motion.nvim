local M = {}
local api, fn = vim.api, vim.fn
local matcher = require("cjk-motion.matcher")

local literal_next = false

function M.literal(key)
  literal_next = true
  return "<Plug>Sneak_" .. key
end

function M.setup()
  fn["cjk_motion#attach_sneak"]()
  api.nvim_create_autocmd("User", {
    group = api.nvim_create_augroup("CjkMotionSneak", { clear = true }),
    pattern = "SneakEnter",
    callback = function()
      vim.g.cjk_motion_literal = literal_next and 1 or 0
      literal_next = false
    end,
  })
end

-- Only expand highlights for characters present near the destination.
local function highlight(query, row, opts)
  local height = api.nvim_win_get_height(0)
  local lines = api.nvim_buf_get_lines(0, math.max(0, row - height), row + height, false)
  local bytes = 0
  for i, line in ipairs(lines) do
    bytes = bytes + #line
    if bytes > 32768 then
      lines[i] = nil
      break
    end
  end
  local re = require("cjk-motion.pattern").build(query, lines, opts.ignorecase)
  if re and #re <= 4096 then return re .. [[\V]] end
end

function M.search(query, reverse, pattern, bounds, flags, extra, prefix)
  local row, col = unpack(api.nvim_win_get_cursor(0))
  local back = reverse == 1
  local step = back and -1 or 1
  local first, last = row, back and 1 or api.nvim_buf_line_count(0)
  -- Native search skips ASCII runs, including entirely ASCII buffers.
  if not matcher.has_han(api.nvim_get_current_line()) then
    first = fn.searchpos(pattern .. [[\m\|]] .. matcher.han_pattern, back and "bnW" or "nW")[1]
    if first == 0 then return { 0, 0 } end
    if not matcher.has_han(api.nvim_buf_get_lines(0, first - 1, first, false)[1]) then return {} end
  end
  local left, right = bounds:match(">(%d+)v.-<(%d+)v")
  local opts = { ignorecase = prefix:sub(1, 2) == [[\c]] }
  local scan = matcher.compile(query, opts)
  while (last - first) * step >= 0 do
    local stop = back and math.max(first - 63, last) or math.min(first + 63, last)
    local lo, hi = math.min(first, stop), math.max(first, stop)
    local lines = api.nvim_buf_get_lines(0, lo - 1, hi, false)
    for r = first, stop, step do
      local hits = scan(lines[r - lo + 1])
      for i = back and #hits or 1, back and 1 or #hits, step do
        local c = hits[i]
        if r ~= row or (c - col - 1) * step > 0 then
          local v = left and fn.virtcol({ r, c })
          if not left or (v > tonumber(left) and v < tonumber(right)) then
            if not extra:find("n", 1, true) then
              if flags:find("s", 1, true) then vim.cmd("normal! m'") end
              api.nvim_win_set_cursor(0, { r, c - 1 })
            end
            return { r, c, highlight(query, r, opts) }
          end
        end
      end
    end
    first = stop + step
  end
  return { 0, 0 }
end

return M
