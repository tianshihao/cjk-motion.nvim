-- Run with nvim --headless --clean -c 'luafile tests/mouse.lua'
vim.opt.runtimepath:prepend(vim.fn.getcwd())
require("cjk-motion").setup()
vim.o.mouse = "a"
vim.o.number = true
local api = vim.api
api.nvim_buf_set_lines(0, 0, -1, false, { "first", "你好世界中文分词测试 hello" })
vim.cmd.redraw()

local function click()
  local pos = vim.fn.screenpos(0, 2, #"你好世界中" + 1)
  for _, action in ipairs({ "press", "release" }) do
    api.nvim_input_mouse("left", action, "", 0, pos.row - 1, pos.col - 1)
  end
end

vim.defer_fn(click, 50)
vim.defer_fn(click, 100)
vim.defer_fn(function()
  local selected = vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."), {
    type = "v", exclusive = vim.o.selection == "exclusive",
  })
  if not vim.deep_equal(selected, { "中文" }) then
    print("Unexpected selection: " .. vim.inspect(selected))
    vim.cmd("cquit!")
  end
  print("Passed double-click selection")
  vim.cmd("qa!")
end, 200)
