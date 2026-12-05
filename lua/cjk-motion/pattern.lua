local matcher = require("cjk-motion.matcher")
local M = {}

-- Only expand initials with characters present in actual matches in this range.
function M.build(query, lines, ignorecase)
  if not query:find("[a-z]") then return end
  local chars, sets = vim.fn.split(query, [[\zs]]), {}
  local scan = matcher.compile(query, { ignorecase = ignorecase })
  local expanded = false
  for _, line in ipairs(lines) do
    if matcher.has_han(line) then
      for _, col in ipairs(scan(line)) do
        for i, key in ipairs(chars) do
          local byte = line:byte(col)
          if not byte then break end
          local width = byte < 128 and 1 or byte < 224 and 2 or byte < 240 and 3 or 4
          if width >= 3 and key:match("^[a-z]$") then
            sets[i] = sets[i] or {}
            sets[i][line:sub(col, col + width - 1)] = true
            expanded = true
          end
          col = col + width
        end
      end
    end
  end
  if not expanded then return end
  local re = { ignorecase and [[\c\m]] or [[\C\m]] }
  for i, key in ipairs(chars) do
    if sets[i] then
      re[#re + 1] = "[" .. key .. table.concat(vim.tbl_keys(sets[i])) .. "]"
    else
      re[#re + 1] = vim.fn.escape(key, [[\.*$^~[]])
    end
  end
  return table.concat(re)
end

return M
