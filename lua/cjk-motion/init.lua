local M = { api_version = 1 }
local active_provider
local factories, adapters = {}, {}

local function provider(value)
  if value == "zh" or value == "ja" then
    value = require("cjk-motion.providers." .. value)
  end
  assert(type(value) == "table" and type(value.matches) == "function"
    and type(value.boundaries) == "function", "cjk-motion requires a word boundary provider")
  return value
end

function M.boundaries(line, language)
  return provider(language or active_provider or "zh").boundaries(line)
end

function M.has_han(line)
  return require("cjk-motion.matcher").has_han(line)
end

function M.compile(query, opts)
  return require("cjk-motion.matcher").compile(query, opts)
end

function M.scan(line, query, opts)
  return M.compile(query, opts)(line)
end

function M.register_adapter(name, factory)
  assert(type(name) == "string" and name ~= "" and type(factory) == "function",
    "expected an adapter name and factory")
  assert(not factories[name], "adapter already registered: " .. name)
  factories[name] = factory
end

function M.adapter(name)
  if adapters[name] then return adapters[name] end
  local factory = assert(factories[name], "unknown cjk-motion adapter: " .. tostring(name))
  local adapter = factory(M)
  assert(type(adapter) == "table", "adapter factory must return a table")
  adapters[name] = adapter
  return adapter
end

for _, name in ipairs({ "native", "sneak", "easymotion" }) do
  M.register_adapter(name, function() return require("cjk-motion.adapters." .. name) end)
end

function M.setup(opts)
  opts = opts or {}
  active_provider = provider(opts.provider or "zh")
  M.adapter("native").setup(opts, active_provider)
end

return M
