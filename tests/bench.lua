-- nvim --headless -u NONE -i NONE -l tests/bench.lua [runtime-directory]
local function report(message)
  io.stdout:write(message, "\n")
end
local profiler, samples
if vim.env.CJK_MOTION_PROFILE == "1" then
  profiler, samples = require("jit.profile"), {}
  profiler.start("li1", function(thread, n)
    local frame = profiler.dumpstack(thread, "pl", 1)
    samples[frame] = (samples[frame] or 0) + n
  end)
end
local api, clock = vim.api, vim.uv.hrtime
vim.opt.runtimepath:prepend(arg[1] or vim.fn.getcwd())
vim.o.showmode = false
local function memory(label)
  collectgarbage("collect")
  report(("%-22s Lua %7.1f KiB   RSS %7.1f KiB"):format(label, collectgarbage("count"), vim.uv.resident_set_memory() / 1024))
end
local function once(name, action)
  local t = clock()
  action()
  report(("%-22s %9.2f us"):format(name, (clock() - t) / 1000))
end
local function set(lines)
  api.nvim_buf_set_lines(0, 0, -1, false, lines)
  api.nvim_win_set_cursor(0, { 1, 0 })
end
local function press(keys)
  api.nvim_feedkeys(keys, "mxt", false)
end
local function bench(name, lines, keys, first, expected, n)
  set(lines)
  local times = {}
  for i = 1, (n or 500) + 20 do
    local row = (i - 1) % #lines + 1
    api.nvim_win_set_cursor(0, { row, first })
    local t = clock()
    press(keys)
    local elapsed = (clock() - t) / 1000
    local pos = api.nvim_win_get_cursor(0)
    assert(pos[1] == row and pos[2] == expected, name .. ": " .. vim.inspect(pos))
    if i > 20 then times[#times + 1] = elapsed end
  end
  table.sort(times)
  report(("%-22s %9.2f us   p95 %9.2f us"):format(name, times[math.ceil(#times / 2)], times[math.ceil(#times * 0.95)]))
end

memory("before")
once("plugin load", function() require("cjk-motion").setup() end)
memory("loaded")
set({ "我爱中国文字" })
once("first fz", function() press("fz") end)
assert(vim.fn.col(".") == 7)
memory("after fz")
set({ "你好世界中文测试" })
once("first w", function() press("w") end)
assert(vim.fn.col(".") == 7)
memory("after w")
bench("ASCII f", { "hello world" }, "fw", 0, 6)
bench("ASCII w", { "hello world" }, "w", 0, 6)
bench("short fz", { "我爱中国文字" }, "fz", 0, 6)
vim.cmd("CjkMotionPinyin mspy")
bench("short fv (mspy)", { "我爱中国文字" }, "fv", 0, 6)
vim.cmd("CjkMotionPinyin pinyin")
bench("repeat ;", { "我爱中国文字" }, "fz;", 0, 15)
bench("short w", { "你好世界中文测试" }, "w", 0, 6)
for _, n in ipairs({ 100, 1000, 10000 }) do
  local a = ("你好世界"):rep(n / 4)
  local b = ("你好世界"):rep(n / 4 - 1) .. "春夏秋冬"
  local lines = { a .. "中", b .. "中" }
  local count = n == 10000 and 60 or 300
  bench("near f " .. n, lines, "fh", 0, 3, count)
  bench("far f " .. n, lines, "fz", 0, #a, count)
  bench("same f " .. n, { lines[1] }, "fz", 0, #a, count)
  bench("reverse F " .. n, { "中" .. a, "中" .. b }, "Fz", #a, 0, count)
  bench("miss f " .. n, lines, "fv", 0, 0, count)
  bench("new w " .. n, lines, "w", 0, 6, count)
  bench("same b " .. n, { lines[1] }, "b", #a, #a - 6, count)
end
memory("after long lines")
local mixed = ("local value = 42 -- 你好世界，编程很快乐！ "):rep(300)
local prose = ("你好，世界。今天天气很好，适合出门散步。"):rep(500)
bench("prose w", { prose .. "甲", prose .. "乙" }, "w", 0, 6, 60)
bench("mixed w", { mixed .. "中", mixed .. "字" }, "w", 0, 6, 80)
bench("mixed f", { mixed .. "中", mixed .. "字" }, "fz", 0, #mixed, 100)
local chars = {}
for cp = 0x4e00, 0x9fff do chars[#chars + 1] = vim.fn.nr2char(cp) end
set({ " " .. table.concat(chars) })
chars = nil
once("20,992 distinct Han", function() press("fv") end)
assert(vim.fn.col(".") == 1)
set({ "我爱中国" })
press("fz")
press("0w")
memory("after distinct Han")

if profiler then
  profiler.stop()
  local frames = vim.tbl_keys(samples)
  table.sort(frames, function(a, b) return samples[a] > samples[b] end)
  for i = 1, math.min(10, #frames) do
    report(("%6d samples  %s"):format(samples[frames[i]], frames[i]))
  end
end
