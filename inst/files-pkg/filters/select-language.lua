--- select-language.lua – filter to select the active language version for HTML and LaTeX
--- https://github.com/estedeahora/guri/tree/main/inst/files-pkg/filters/select-language.lua
--- The filter is part of the R package {guri}.
---
--- Copyright: © 2024 Pablo Santiago SERRATI
--- License: CC-by-nc-sa. The licence for this filter is the same as for the {guri} package
---          (see https://github.com/estedeahora/guri/).

-- Summary:
-- Runs before HTML/LaTeX format filters. On the main version (no `render_lang`),
-- it strips `metadata_lang[].body` so translation footnotes do not affect main
-- numbering. On a translated version (`render_lang` set), it swaps primary and
-- secondary metadata, updates language labels from `lang-dic.lua`, and replaces
-- the document body while preserving Paratext, References header/#refs, and apps.

local stringify = pandoc.utils.stringify
local lower = pandoc.text.lower

local swap_fields = {
  { 'lang',           'lang' },
  { 'title',          'title' },
  { 'subtitle',       'subtitle' },
  { 'abstract',       'abstract' },
  { 'keyword',        'keyword' },
  { 'abstract-title', 'abstract_title' },
  { 'keyword-title',  'keyword_title' }
}

local float_fields = {
  ['table-title']  = 'TAB',
  ['figure-title'] = 'FIG',
  ['source-title'] = 'source',
  ['note-title']   = 'note'
}

local function tocode(lang)
  return lower(stringify(lang):match('^..'))
end

local function clear_bodies(meta)
  for _, mlang in ipairs(meta.metadata_lang or {}) do
    mlang.body = nil
  end
end

local function find_translation(meta, target)
  for i, mlang in ipairs(meta.metadata_lang or {}) do
    if mlang.lang and tocode(mlang.lang) == target and mlang.body then
      return i, mlang
    end
  end
  error("ERROR: No translation body found in 'metadata_lang' for language '" .. target .. "'.\n")
end

local function swap_metadata(meta, idx, chosen, target)
  local orig = {}
  for _, f in ipairs(swap_fields) do
    orig[f[2]] = meta[f[1]]
    meta[f[1]] = chosen[f[2]]
  end
  meta.metadata_lang[idx] = orig

  if meta.journal and meta.journal.lang then
    meta.lang_journal = (tocode(meta.lang) ~= tocode(meta.journal.lang)) or nil
  end

  if meta.config_path then
    local dic = pandoc.system.with_working_directory(
      stringify(meta.config_path),
      function() return dofile('lang-dic.lua') end
    )
    local el_dic = dic.elements[target] or {}
    if el_dic.ref then meta['references-title'] = el_dic.ref end
    if meta.floats then
      for meta_key, dic_key in pairs(float_fields) do
        if el_dic[dic_key] then meta.floats[meta_key] = el_dic[dic_key] end
      end
    end
  end
end

local function rebuild_blocks(orig_blocks, trans_body, ref_title)
  local new_blocks = pandoc.List(trans_body)
  local refs_div, apps_div = nil, nil

  for _, b in ipairs(orig_blocks) do
    if b.t == 'Div' then
      if b.identifier == 'refs' then
        refs_div = b
      elseif b.identifier == 'apps' then
        apps_div = b
      elseif b.classes:includes('Paratext') then
        new_blocks:insert(b)
      end
    end
  end

  if refs_div then
    if ref_title then
      new_blocks:insert(pandoc.Header(1, stringify(ref_title)))
    end
    new_blocks:insert(refs_div)
  end
  if apps_div then new_blocks:insert(apps_div) end

  return new_blocks
end

function Pandoc(doc)
  local meta = doc.meta
  if not meta.render_lang then
    clear_bodies(meta)
    return doc
  end

  local target = tocode(meta.render_lang)
  meta.render_lang = nil

  local idx, chosen = find_translation(meta, target)
  swap_metadata(meta, idx, chosen, target)
  doc.blocks = rebuild_blocks(doc.blocks, chosen.body, meta['references-title'])
  clear_bodies(meta)
  return doc
end
