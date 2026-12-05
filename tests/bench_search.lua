-- nvim --headless -u NONE -i NONE -l tests/bench_search.lua [vim-sneak directory]
local api, clock = vim.api, vim.uv.hrtime
vim.opt.runtimepath:prepend(vim.fn.getcwd())
vim.opt.runtimepath:append(arg[1] or vim.fn.stdpath("data") .. "/lazy/vim-sneak")
require("cjk-motion").setup()
vim.cmd("runtime plugin/sneak.vim")
require("cjk-motion").adapter("sneak").setup()
local matcher = require("cjk-motion.matcher")
local function bench(name, action, runs)
  local times = {}
  for i = 1, runs + 20 do
    local start = clock()
    action()
    if i > 20 then times[#times + 1] = (clock() - start) / 1000 end
  end
  table.sort(times)
  print(("%-24s median %8.2f us   p95 %8.2f us"):format(name, times[math.ceil(runs / 2)], times[math.ceil(runs * 0.95)]))
end
local function jump(name, lines, row, col, runs)
  api.nvim_buf_set_lines(0, 0, -1, false, lines)
  bench(name, function()
    api.nvim_win_set_cursor(0, { 1, 0 })
    api.nvim_feedkeys("szg", "mxt", false)
    local pos = api.nvim_win_get_cursor(0)
    assert(pos[1] == row and pos[2] == col, vim.inspect(pos))
  end, runs or 200)
end
local scan = matcher.compile("zg")
bench("matcher, mixed", function() assert(scan("hello 我爱中国 abc")[1] == 13) end, 1000)
jump("Sneak, ASCII", { "hello zg" }, 1, 6)
jump("Sneak, mixed", { "hello 我爱中国 abc" }, 1, 12)
local lines = {}
for i = 1, 1000 do lines[i] = "local n = " .. i .. " -- hello" end
lines[1001] = "中国"
jump("Sneak, 1000 ASCII lines", lines, 1001, 0, 50)
for i = 1, 1000 do lines[i] = "你好世界，今天天气很好 " .. i end
jump("Sneak, 1000 Han lines", lines, 1001, 0, 30)
