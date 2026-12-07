--- article-metadata.lua – filter to check content of titles
--- https://github.com/estedeahora/guri/tree/main/inst/files-pkg/filters/article-metadata.lua
--- The filter is part of the R package {guri}.
---
--- Copyright: © 2024 Pablo Santiago SERRATI
--- License: CC-by-nc-sa. The licence for this filter is the same as for the {guri} package 
---          (see https://github.com/estedeahora/guri/).

-- Summary:
-- The article-metadata.lua is a Pandoc Lua filter that moves the fields associated with 
-- meta.metadata (title, subtitle, abstract, and kw) to meta, preventing them from being
-- overwritten if they are present in the docx document (store these in 'title_word'/
-- 'subtitle_word').

-- Meta(m) ---------------------------------------------------------------------------
-- Description: [en] Moves the fields associated with meta.metadata (title, subtitle, abstract, and kw) to meta, preventing 
--                      them from being overwritten if they are present in the docx document (store these in 'title_word'/
--                      'subtitle_word'). 
--              [es] Traslada los campos asociados a meta.metadata (title, subtitle, abstract, y kw) a meta, evitando que
--                      se sobrescriban si están presentes en el documento docx (guarda estos en 'title_word'/'subtitle_word').
-- Return: [en] Meta modified. Article metadata (m.metadata.*) is dropped to m.* 
--         [es] Meta modificado. Los metadatos del artículo (m.metadata.*) pasan a m.*. 

local stringify = pandoc.utils.stringify

local function as_paragraph(value)
    if value and pandoc.utils.type(value) == "Inlines" then
        return pandoc.MetaBlocks{pandoc.Para(value)}
    end
    return value
end

function Meta(m)

    -- m.metadata.* -> to -> m.*
    if m.title then
        m.title_word = m.title
    end

    m.title = m.metadata.title
    
    if m.metadata.subtitle then
        m.subtitle = m.metadata.subtitle
    end

    if m.title_word and stringify(m.title_word) ~= stringify(m.metadata.title) then
        warn("WARNING: Title does not match in docx and yaml file.\n")

        io.write('* Title in Word:', '"' .. stringify(m.title_word) .. "'\n") 
        io.write('* Title in YAML:', '"' .. stringify(m.metadata.title) .. "'\n") 
    end

    if m.metadata.abstract then
        m.abstract = as_paragraph(m.metadata.abstract)
    end

    if m.metadata.keyword then
        m.keyword = m.metadata.keyword
    end

    -- Corrige texto inline en campo abstract y acknowledgments (si existen)
    for _, language in ipairs(m.metadata_lang or {}) do
        language.abstract = as_paragraph(language.abstract)
    end
    if m.statements and m.statements.ack then
        m.statements.ack = as_paragraph(m.statements.ack)
    end

    m.metadata = nil

    return m
end
