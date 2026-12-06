local M = {}
local motions = require("cjk-motion.motions")

-- The offset is zero-based. Keep acronyms together until the last capital
-- before a lowercase letter, as in HTTP|Request.
local function split(line, offset, class)
  local char = line:sub(offset + 1, offset + 1)
  if char == "_" then return 0 end
  if offset == 0 then return class end
  local prev = line:sub(offset, offset)
  local boundary = char:match("%d") and prev:match("%a")
    or prev:match("%d") and char:match("%a")
    or char:match("%u") and (prev:match("%l")
      or prev:match("%u") and line:sub(offset + 2, offset + 2):match("%l"))
  return class, boundary
end

function M.setup()
  for _, key in ipairs({ "w", "b", "e" }) do
    vim.keymap.set({ "n", "x", "o" }, "<leader>m" .. key, function()
      motions.move(key, split)
    end, { desc = "Subword " .. key })
  end
  vim.keymap.set({ "x", "o" }, "i<leader>w", function()
    motions.object("iw", split)
  end, { desc = "Inner subword" })
end

return M
