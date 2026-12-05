local M = {}
local fn, api = vim.fn, vim.api
local matcher = require("cjk-motion.matcher")
local pattern = require("cjk-motion.pattern")
local previous = ""

local function visible()
  return api.nvim_buf_get_lines(0, fn.line("w0") - 1, fn.line("w$"), false)
end

local function native(key)
  local motion = key == "/" and "sn" or key:gsub("^bd", "bd-"):gsub("2([sfFtT])", "%12")
  return "<Plug>(easymotion-" .. motion .. ")"
end

function M.mapping(key)
  if vim.g.cjk_motion_pinyin == "off" or not vim.tbl_contains(visible(), matcher.has_han, { predicate = true }) then
    return native(key)
  end
  local visual = fn.mode():find("[vV\22]") ~= nil
  return (visual and "<Esc>" or "") .. (":<C-u>lua require('cjk-motion').adapter('easymotion').jump(%q,%s)<CR>"):format(key, visual)
end

local function till(re, direction, row, col)
  local forward = [[\_.\ze\(]] .. re .. [[\)]]
  local backward = [[\(]] .. re .. [[\)\@<=\_.]]
  if direction == 0 then return forward end
  if direction == 1 then return backward end
  -- Bidirectional till must stop on the side closest to the cursor.
  local function side(op)
    return ([[\%%(\%%%s%dl\|\%%%dl\%%%s%dc\)]]):format(op, row, row, op, col)
  end
  return side(">") .. forward .. [[\|]] .. side("<") .. backward
end

function M.jump(key, visual)
  fn["EasyMotion#init"]()
  local action = key:sub(-1)
  local direction = ({ f = 0, F = 1, t = 0, T = 1 })[action] or 2
  if key:sub(1, 2) == "bd" then direction = 2 end
  local count = key == "/" and -1 or key:find("2") and 2 or 1
  local row, col = fn.line("."), fn.col(".")
  local operator = fn.mode(1) == "no"
  local search = count == -1
  local history = search and vim.g.EasyMotion_add_search_history == 1
  local view = search and fn.winsaveview()
  local lines = search and visible()
  local query = fn["EasyMotion#command_line#GetInput"](count, history and fn.getreg("/") or previous, direction)
  if search then fn["EasyMotion#helper#VarReset"]("&scrolloff") end
  if query == "" then
    if visual then vim.cmd("normal! gv") end
    return
  end
  previous = query
  local ic = fn["EasyMotion#helper#should_case_sensitive"](query, search and 1 or 0) == 1
  local regex = search and vim.g.EasyMotion_use_regexp == 1 and query:find("[^%w_ ]")
  local literal = regex and query or fn.escape(query, [[\.*$^~[]])
  local re = not regex and pattern.build(query, lines or visible(), ic)
  -- The native incremental search may have scrolled to a literal hit elsewhere.
  if search and re then fn.winrestview(view) end
  if not re then re = (ic and [[\c]] or [[\C]]) .. (query == " " and [[\s\+]] or literal) end
  if history then
    fn.setreg("/", literal)
    fn.histadd("search", literal)
  end
  if action:lower() == "t" then re = till(re, direction, row, col) end
  local cancelled = fn["EasyMotion#User"](re, visual and 1 or 0, direction, direction == 0 and 1 or 0)
  -- EasyMotion#User only accepts one inclusive flag for both directions.
  if operator and direction == 2 and cancelled == 0
    and (fn.line(".") > row or fn.line(".") == row and fn.col(".") > col) then
    local target = api.nvim_win_get_cursor(0)
    api.nvim_win_set_cursor(0, { row, col - 1 })
    vim.cmd("normal! v")
    api.nvim_win_set_cursor(0, target)
  end
end

return M
