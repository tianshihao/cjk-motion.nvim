" Extend the search object in place so Sneak still owns input, operators and repeats.
function! cjk_motion#attach_sneak() abort
  call sneak#search#get_cs('', 0)
  let engine = g:sneak#search#instance
  if has_key(engine, 'cjk_original') | return | endif
  let engine.cjk_original = engine.dosearch
  let engine.dosearch = function('s:search')
endfunction

function! s:search(...) dict abort
  if get(g:, 'cjk_motion_pinyin', 'pinyin') ==# 'off' || self._input !~# '[a-z]'
        \ || get(g:, 'cjk_motion_literal', 0)
    return call(self.cjk_original, a:000, self)
  endif
  let args = [self._input, self._reverse, self._searchpattern, self.match_pattern,
        \ self._search_options, a:0 ? a:1 : '', self.prefix]
  let result = luaeval("require('cjk-motion').adapter('sneak').search(unpack(_A))", args)
  if empty(result) | return call(self.cjk_original, a:000, self) | endif
  if len(result) > 2
    let self.search = result[2]
    let self._searchpattern = self.prefix.self.match_pattern.'\zs'.self.search
  endif
  return result[0:1]
endfunction
