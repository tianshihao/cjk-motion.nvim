# cjk-motion.nvim

Move and edit Chinese text by word in Neovim. Jump to a character or a
pair of characters with Pinyin or Microsoft Shuangpin initials.

Start with the cursor on 我. Each row below starts from the same sentence.

```text
我能吞下玻璃而不伤身体

w       我能 | 吞下 | 玻璃 | 而不 | 伤 | 身体
fb      玻    ; → 不    , → 玻
sbl     玻璃  (Sneak)
sut     身体  (Sneak with Microsoft Shuangpin)
```

Word boundaries come from ICU 79.1. The Chinese provider includes Pinyin
search. An experimental Japanese provider covers kanji and kana. A custom
provider can supply other word boundaries.

## Install

Use Neovim with LuaJIT. Windows x64 includes the compiled ICU library
at `lib/cjk_icu.dll` in Git, so installing the plugin needs no build,
Bash or separate runtime download. Use x64 Neovim on Windows.
On macOS and Linux, the private ICU library is fetched from the matching
GitHub release when available, and compiled from source as a fallback.
With [lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{
  "tianshihao/cjk-motion.nvim",
  build = vim.fn.has("win32") == 0 and "bash tools/build_icu.sh" or nil,
  opts = { provider = "zh", pinyin = "pinyin" },
}
```

When upgrading from a system-ICU version, update the plugin and restart
Neovim; on macOS and Linux, also run `:Lazy build cjk-motion.nvim`.
With another plugin manager, run `bash tools/build_icu.sh` in the plugin
directory on macOS or Linux, then call `require("cjk-motion").setup()`
once on every platform.

The build pins the ICU source archive by SHA-256 and statically links
the common library and dictionary data into a single platform-specific
module. Git checkouts contain the build recipe, C++ wrapper, Windows x64
DLL and `lib/ICU-LICENSE`. Native source lives in `native/`; runtime
libraries and their license live in `lib/`. The macOS and Linux binaries
stay outside Git and are published as `cjk-icu-79.1-<platform>-<arch>.tar.gz` assets
of the `icu-79.1` release.
Neovim loads it only on the first word segmentation request. Pinyin
matching needs no compiler or ICU.

| Platform | Source build environment | Output under `lib/` |
| --- | --- | --- |
| macOS | Xcode Command Line Tools | `cjk_icu.dylib` |
| Linux | GCC or Clang, GNU Make | `cjk_icu.so` |
| Windows x64 | MSYS2 UCRT64 shell with MinGW-w64 GCC and Make | `cjk_icu.dll` |

Set `CJK_ICU_SOURCE_BUILD=1` to compile from source even when a bundled
binary or prebuilt release asset exists. CI tests the committed Windows
DLL before rebuilding, then tests the source build on every platform.
To reuse a static ICU 79.1 installation, set `CJK_ICU_PREFIX` to its
prefix before running the script. Run the source build in the UCRT64
shell on Windows and use the same architecture as Neovim. Keep the
accompanying ICU license with any binary you distribute. To update the
Windows runtime, rebuild and commit `lib/cjk_icu.dll` together with
`lib/ICU-LICENSE`. For macOS and Linux, tag the commit as `icu-79.1`
(or the current version) to attach the runtime archives to that release.

## Editing

| Keys | Action |
| --- | --- |
| `w`, `b`, `e`, `ge` | Move between word starts and ends |
| `iw`, `aw` | Select a word or include adjoining whitespace |
| `diw`, `ciw`, `yiw`, `2dw` | Combine text objects or motions with operators and counts |
| `*`, `#`, `g*`, `g#` | Search for the text of the current word |
| Double-click | Select the word under the mouse |
| `Ctrl-W` in Insert or Command-line mode | Delete back to the previous word start |
| `Ctrl` or `Shift` + left/right in Insert or Command-line mode | Move by word |
| `Ctrl-R Ctrl-W` on the command line | Insert the current word |

Uppercase `WORD` motions retain their whitespace-based behavior. cjk-motion
uses mappings. It cannot change `:normal!`, `expand('<cword>')`, or the
regular expression engine. Searches can match text inside a longer word.

## Optional identifier motions

Call `require("cjk-motion.camel").setup()` after `require("cjk-motion").setup()`
to move through ASCII identifier segments such as `get | HTTP | Server | 2 | Port`
in `getHTTPServer2Port`, or `user | profile | name` in `user_profile_name`.
These mappings leave ordinary `w`, `b`, `e`, and `iw` unchanged.

| Keys | Action |
|---|---|
| `<leader>mw`, `<leader>mb` | Next or previous segment start |
| `<leader>me` | Next segment end |
| `i<leader>w` | Inner segment in Visual or Operator-pending mode |

Use `ci<leader>w` to change one segment or `y2i<leader>w` to copy two
segments including the separator. Word motions still use the configured
language provider for Chinese or Japanese text.

## Chinese character search

`f`, `F`, `t`, and `T` take one key. Counts, operators, `;` and `,` work
with the same initial. Latin letters also match literally. On a mixed
line, use `f<C-v>b` to find only a literal b with the native adapter.

| Character | Pinyin | Microsoft Shuangpin |
| --- | --- | --- |
| 吞 | `ft` | `ft` |
| 玻 | `fb` | `fb` |
| 伤 | `fs` | `fu` |
| 身 | `2fs` | `2fu` |

Use `:CjkMotionPinyin pinyin`, `:CjkMotionPinyin mspy`, or `:CjkMotionPinyin off`.
Run `:CjkMotionPinyin` without arguments to see the current mode.
The lookup table loads on demand. Readings are per character and do not
depend on context. The `readings` option accepts extra pronunciations.
To change the layout and Normal-mode bindings, use the following settings.

```lua
require("cjk-motion").setup({
  provider = "zh",
  pinyin = "mspy",
  find_keys = { t = "<M-t>", T = "<M-T>" },
})
```

For additional mappings, use targets such as `<Plug>(CjkMotion-f)`.

## Optional search adapters

Both adapters share the Chinese provider's Pinyin mode and alternate readings.
They match literal characters and initials in the same query. For example,
`bl` matches 玻璃 in 我能吞下玻璃而不伤身体. Use `st` for 身体 with Pinyin
or `ut` with Microsoft Shuangpin. Set `:CjkMotionPinyin off` for literal search.

### Sneak

After loading [vim-sneak](https://github.com/justinmk/vim-sneak) and setting
up cjk-motion, enable the adapter. Sneak keeps its own input, repeat,
operator and navigation behavior. This adapter hooks Sneak's search object,
tested with vim-sneak 1.11.0. It does not edit the installed plugin.

```lua
local sneak = require("cjk-motion").adapter("sneak")
sneak.setup()
local modes = { "n", "x", "o" }
-- Optional cross-line character search and Sneak repeats.
for _, key in ipairs({ "f", "F", ";", "," }) do
  vim.keymap.set(modes, key, "<Plug>Sneak_" .. key)
end
vim.keymap.set(modes, "<M-f>", function() return sneak.literal("f") end, { expr = true })
```

Use `sbl` or `Sbl` to jump to 玻璃, `dzbl` to delete up to the pair, and
`;` or `,` to repeat. If you also map non-Sneak character searches, route
their repeats to the corresponding `<Plug>(CjkMotion-;)` and
`<Plug>(CjkMotion-,)` targets.

### EasyMotion

With [vim-easymotion](https://github.com/easymotion/vim-easymotion) loaded,
bind the desired commands using expression mappings. The plugin still draws
labels and reads the selection. The adapter only expands initials for
characters in matching text in the visible window.

```lua
local cjk = require("cjk-motion")
for _, key in ipairs({ "s", "f", "F", "t", "T", "2s", "2f", "2F", "2t", "2T", "/", "bdt", "bd2t" }) do
  local prefix = key:sub(1, 2) == "bd" and "<leader><leader><leader>" or "<leader><leader>"
  vim.keymap.set({ "n", "x", "o" }, prefix .. key, function() return cjk.adapter("easymotion").mapping(key) end,
    { expr = true, silent = true })
end
```

With Space as leader, type `Space Space s b` to label 玻 and 不 or
`Space Space 2s bl` to jump to 玻璃. For `Space Space /`, Pinyin labels appear
on Enter. The incremental preview and Neovim's regular `/` remain native.

## Public Lua API (v1)

Other plugins can call these functions without `setup()`. Importing the
module installs no mappings and loads no adapters, ICU library or Pinyin
table. Check `api_version` before using this interface. The functions below
are the public contract. Internal file paths may change.

```lua
local cjk = require("cjk-motion")
assert(cjk.api_version == 1)
local line = "我能吞下玻璃而不伤身体"
local scan = cjk.compile("ut", { mode = "mspy" })
local hits = scan(line)                      -- { 28 }
local both = cjk.scan(line, "b")             -- { 13, 22 }
local ends = cjk.boundaries(line, "zh")      -- { 6, 12, 18, 24, 27, 33 }
```

| Function | Result |
| --- | --- |
| `has_han(line)` | Whether the text contains a supported Han character |
| `scan(line, query, opts?)` | All matching start positions as **one-based UTF-8 byte columns**, including overlaps |
| `compile(query, opts?)` | A reusable function accepting a line and returning the same columns as `scan` |
| `boundaries(line, provider?)` | Exclusive byte offsets from the selected provider, defaulting to the active provider or Chinese |
| `register_adapter(name, factory)` | Register a unique name and a factory taking the public API and returning a table |
| `adapter(name)` | Load the adapter on first use and reuse the same table for later calls |

A compiled matcher captures the current `mode` (`pinyin`, `mspy` or `off`),
`readings` (character to list of syllables) and `ignorecase` (ASCII case
folding, default false). Compile again after a layout change. The cache
shares raw readings by exact line text across adapters, up to 512 lines
and 64 KiB of source text, excluding Lua overhead. Lines over 4 KiB bypass it.

Third-party adapters can defer their own dependencies until first use.

```lua
local cjk = require("cjk-motion")
cjk.register_adapter("example", function(api)
  return { find = api.compile("bl") }
end)
local positions = cjk.adapter("example").find("我能吞下玻璃而不伤身体") -- { 13 }
```

## Language providers

Use `require("cjk-motion").setup({ provider = "ja" })` for experimental
Japanese segmentation, including kana. The Japanese provider leaves
character search to Neovim. ICU dictionaries and versions can produce
different boundaries. Japanese conjugations may split into smaller units.

A provider supplies two functions. `matches` receives a line or a character
and tests whether it contains text the provider handles. `boundaries`
receives a line and returns increasing, exclusive UTF-8 byte offsets, ending
at the byte length of the line. The example above shows these offsets for the Chinese provider.
The editor preserves native character classes outside the managed script.

```lua
local segmenter = require("my_segmenter")
local hangul = vim.regex("[가-힣]")
require("cjk-motion").setup({
  provider = {
    matches = function(text) return hangul:match_str(text) ~= nil end,
    boundaries = function(line) return segmenter.word_ends_utf8(line) end,
  },
})
```

This example needs an external segmenter. See [the Chinese provider](lua/cjk-motion/providers/zh.lua)
and [provider tests](tests/providers.lua) for working implementations.
The provider is global to the Neovim session.

## Development

Run from the repository root:

```sh
nvim --headless -u NONE -i NONE -l tests/api.lua
nvim --headless -u NONE -i NONE -l tests/icu.lua
nvim --headless -u NONE -i NONE -l tests/motions.lua
nvim --headless -u NONE -i NONE -l tests/find.lua
nvim --headless -u NONE -i NONE -l tests/matcher.lua
# Optional adapters expect the plugins under stdpath("data")/lazy.
nvim --headless -u NONE -i NONE -l tests/sneak.lua
nvim --headless -u NONE -i NONE -l tests/easymotion.lua
nvim --headless -u NONE -i NONE -l tests/bench_search.lua
nvim --headless -u NONE -i NONE -l tests/providers.lua
nvim --headless --clean -c 'luafile tests/mouse.lua'
nvim --headless -u NONE -i NONE -l tests/bench.lua
```

Set `CJK_MOTION_PROFILE=1` to sample LuaJIT stacks during the benchmark.
To regenerate the Pinyin table from system ICU, run
`nvim --headless -u NONE -i NONE -l tools/generate_readings.lua`.
