local M = {}
local motions = require("cjk-motion.motions")

local function map(modes, key, action, argument)
  vim.keymap.set(modes, key, function()
    return action(argument or key)
  end, { expr = true, desc = "cjk-motion " .. key })
end

function M.setup(opts, provider)
  motions.configure(provider)
  for _, key in ipairs({ "w", "b", "e", "ge" }) do
    map({ "n", "x", "o" }, key, motions.mapping)
  end
  map({ "n", "x", "o" }, "<S-Left>", motions.mapping, "b")
  map({ "n", "x", "o" }, "<S-Right>", motions.mapping, "w")
  for _, key in ipairs({ "iw", "aw" }) do
    map({ "x", "o" }, key, motions.mapping)
  end
  for _, key in ipairs({ "*", "#", "g*", "g#" }) do
    map({ "n", "o" }, key, motions.search)
  end
  map("c", "<C-r><C-w>", motions.search)
  for _, key in ipairs({ "<C-w>", "<S-Left>", "<S-Right>", "<C-Left>", "<C-Right>" }) do
    map({ "i", "c" }, key, motions.edit)
  end

  -- Let Neovim handle window focus and native double-click behavior first.
  vim.keymap.set({ "n", "x", "s", "i" }, "<Plug>(CjkMotionMouse)", vim.schedule_wrap(motions.mouse))
  vim.keymap.set({ "n", "x", "i" }, "<2-LeftMouse>", "<2-LeftMouse><Plug>(CjkMotionMouse)",
    { desc = "Select word under mouse" })

  if package.loaded["cjk-motion.find"] then require("cjk-motion.find").clear() end
  if provider.pinyin then
    require("cjk-motion.find").setup(opts)
  else
    vim.g.cjk_motion_pinyin = "off"
    if provider.setup_find then provider.setup_find(opts) end
  end
end

return M
