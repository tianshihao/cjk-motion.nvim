# cjk-motion.nvim

Move, select, and edit Chinese text one word at a time in Neovim.
Find a character by pressing `f` and one Pinyin initial.

```text
你好世界中文测试    w → 你好 | 世界 | 中文 | 测试
我爱中国文字       fz → 中    ; → 字    , → 中
```

cjk-motion uses ICU word boundaries for Chinese and offers an experimental
Japanese provider. You can plug in a different segmenter without changing
the motions. Korean morphology is not included.

## Install

Tested on macOS with Neovim 0.12.6 and LuaJIT. Built-in providers use
macOS system ICU. The Windows loader targets `icu.dll` and is untested.
Linux needs a custom provider for now.

With [lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{
  "tianshihao/cjk-motion.nvim",
  lazy = false,
  opts = { provider = "zh", pinyin = "pinyin" },
}
```

With another plugin manager, add the repository to your runtime path and
call `require("cjk-motion").setup()` once. The default provider is Chinese.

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

## Chinese character search

`f`, `F`, `t`, and `T` take one key. Counts, operators, `;` and `,` work
with the same initial. Latin letters also match literally. On a mixed
line, use `f<C-v>z` to find only a literal z.

| Character | Pinyin | Microsoft Shuangpin |
| --- | --- | --- |
| 中 | `fz` | `fv` |
| 吃 | `fc` | `fi` |
| 世 | `fs` | `fu` |
| 安 | `fa` | `fo` |

Use `:CjkMotionPinyin pinyin`, `:CjkMotionPinyin mspy`, or `:CjkMotionPinyin off`.
Run `:CjkMotionPinyin` without arguments to see the current mode.
The lookup table loads on demand. Readings are per character and do not
depend on context. Add alternate readings or change Normal-mode bindings
in your configuration:

```lua
require("cjk-motion").setup({
  provider = "zh",
  pinyin = "mspy",
  readings = { ["行"] = { "hang", "xing" } },
  find_keys = { t = "<M-t>", T = "<M-T>" },
})
```

For additional mappings, use targets such as `<Plug>(CjkMotion-f)`.

## Language providers

Use `require("cjk-motion").setup({ provider = "ja" })` for experimental
Japanese segmentation, including kana. The Japanese provider leaves
character search to Neovim. ICU dictionaries and versions can produce
different boundaries. Japanese conjugations may split into smaller units.

A provider supplies two functions. `matches` receives a line or a character
and tests whether it contains text the provider handles. `boundaries`
receives a line and returns increasing, exclusive UTF-8 byte offsets, ending
at the byte length of the line. For example, `你好世界` yields `{ 6, 12 }`.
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
nvim --headless -u NONE -i NONE -l tests/motions.lua
nvim --headless -u NONE -i NONE -l tests/find.lua
nvim --headless -u NONE -i NONE -l tests/providers.lua
nvim --headless --clean -c 'luafile tests/mouse.lua'
nvim --headless -u NONE -i NONE -l tests/bench.lua
```

Set `CJK_MOTION_PROFILE=1` to sample LuaJIT stacks during the benchmark.
To regenerate the Pinyin table from system ICU, run
`nvim --headless -u NONE -i NONE -l tools/generate_readings.lua`.
