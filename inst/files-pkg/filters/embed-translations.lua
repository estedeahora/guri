--- embed-translations.lua – filter to embed translated Markdown bodies into metadata_lang
--- https://github.com/estedeahora/guri/tree/main/inst/files-pkg/filters/embed-translations.lua
--- The filter is part of the R package {guri}.
---
--- Copyright: © 2024 Pablo Santiago SERRATI
--- License: CC-by-nc-sa. The licence for this filter is the same as for the {guri} package
---          (see https://github.com/estedeahora/guri/).

-- Summary:
-- Reads pre-converted translated Markdown files passed via `translations`
-- metadata (`<art_id>_<LL>.md`), verifies exact symmetry of citation IDs against
-- the main article, prefixes internal identifiers with `<lang>-`, and stores each
-- translated body in `metadata_lang[i].body` as `pandoc.MetaBlocks`.

local stringify = pandoc.utils.stringify
local lower = pandoc.text.lower

local function collect_refs(meta, blocks)
  local refs = {}
  for _, ref in ipairs(meta.references or {}) do
    if ref.id then refs[stringify(ref.id)] = ref end
  end
  if blocks then
    pandoc.walk_block(pandoc.Div(blocks), {
      Cite = function(el)
        for _, c in ipairs(el.citations) do
          refs[c.id] = refs[c.id] or true
        end
      end
    })
  end
  return refs
end

local function format_ref(id, ref)
  if type(ref) ~= 'table' then return id end

  local authors = ref.author or ref.editor
  local first = authors and authors[1]
  local who = first and stringify(first.family or first.literal or '') or ''
  if who ~= '' and #authors > 1 then who = who .. ' et al.' end

  local year = ref.issued and stringify(ref.issued['date-parts'] or ref.issued):match('%d%d%d%d') or ''
  local title = ref.title and stringify(ref.title) or ''

  local header = (who ~= '' and year ~= '') and (who .. ', ' .. year) or (who .. year)
  local info = (header ~= '' and title ~= '') and (header .. ': ' .. title) or (header .. title)
  return info ~= '' and (id .. ' (' .. info .. ')') or id
end

local function missing_lines(label, source, target)
  local missing = {}
  for id, _ in pairs(source) do
    if not target[id] then missing[#missing + 1] = id end
  end
  if #missing == 0 then return {} end

  table.sort(missing)
  local lines = { '  ' .. label .. ':' }
  for _, id in ipairs(missing) do
    lines[#lines + 1] = '    - ' .. format_ref(id, source[id])
  end
  return lines
end

local function check_citation_symmetry(main_meta, sub_doc, lang_code)
  local main_refs = collect_refs(main_meta)
  local sub_refs = collect_refs(sub_doc.meta, sub_doc.blocks)

  local lines = pandoc.List()
  lines:extend(missing_lines('Only in translation (' .. lang_code .. ')', sub_refs, main_refs))
  lines:extend(missing_lines('Only in main article', main_refs, sub_refs))

  if #lines > 0 then
    error('ERROR: Citation ID mismatch between main article and translation (' .. lang_code .. ').\n'
          .. table.concat(lines, '\n') .. '\n')
  end
end

local function find_metadata_lang(meta, lang_code)
  for _, mlang in ipairs(meta.metadata_lang or {}) do
    if mlang.lang and lower(stringify(mlang.lang):match('^..')) == lang_code then
      if not mlang.title then
        error("ERROR: Missing 'title' in 'metadata_lang' for translation language '" .. lang_code .. "'.\n")
      end
      return mlang
    end
  end
  error("ERROR: Missing 'metadata_lang' entry in YAML for translation language '" .. lang_code .. "'.\n")
end

local function prefix_ids(blocks, prefix)
  local add_prefix = function(el)
    if el.identifier and el.identifier ~= '' then
      el.identifier = prefix .. '-' .. el.identifier
    end
    return el
  end

  return pandoc.walk_block(pandoc.Div(blocks), {
    Header = add_prefix,
    Div = add_prefix,
    Span = add_prefix,
    CodeBlock = function(el)
      if el.classes:includes('FIG') or el.classes:includes('TAB') then
        if el.classes:includes('TAB') and not el.attributes.file and el.identifier ~= '' then
          el.attributes.file = el.identifier
        end
        el.attributes.lang = prefix
      end
      return add_prefix(el)
    end,
    Link = function(el)
      if el.target:match('^#') then
        el.target = '#' .. prefix .. '-' .. el.target:sub(2)
      end
      return el
    end
  }).content
end

function Meta(meta)
  if not meta.translations then return meta end

  local entries = pandoc.utils.type(meta.translations) == 'List'
    and meta.translations or { meta.translations }

  for _, entry in ipairs(entries) do
    local file_path = stringify(entry)
    local suffix = file_path:match('_([A-Z][A-Z])%.md$')
    if not suffix then
      error('ERROR: Invalid translation filename (expected *_LL.md): ' .. file_path .. '\n')
    end

    local fh = io.open(file_path, 'r')
    if not fh then
      error('ERROR: Cannot open translation file: ' .. file_path .. '\n')
    end
    local sub_doc = pandoc.read(fh:read('*a'), 'markdown')
    fh:close()

    local lang_code = lower(suffix)
    check_citation_symmetry(meta, sub_doc, lang_code)
    local matched = find_metadata_lang(meta, lang_code)
    matched.body = pandoc.MetaBlocks(prefix_ids(sub_doc.blocks, lang_code))
  end

  meta.translations = nil
  return meta
end
