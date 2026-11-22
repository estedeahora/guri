--- crossref_autaff – Prepare authors and affiliations for Crossref.
--- https://github.com/estedeahora/guri/tree/main/inst/files-pkg/filters/crossref_autaff.lua
--- The filter is part of the R package {guri}.
---
--- Copyright: © 2024 Pablo Santiago SERRATI
--- License: CC-by-nc-sa. The licence for this filter is the same as for the {guri} package 
---          (see https://github.com/estedeahora/guri/).

-- Summary:
-- The crossref_autaff.lua is a Pandoc Lua filter that adds the field 'author[i].sequence' 
-- and places, for each author, the matching records from 'meta.affiliation' in
-- 'author[i].institution'. It uses the indices in 'author[i].institute',
-- resolved by 'author-to-canonical.lua' when generating Markdown.

-- Meta(m) --------------------------------------------------------------------------------------
-- Description: [en] Add the field 'author[i].sequence' and, for each index in
--                     'author[i].institute', copy the corresponding record
--                     from 'meta.affiliation' to 'author[i].institution[j]'.
--                [es] Agrega el campo 'author[i].sequence' y, para cada índice en
--                     'author[i].institute', copia el registro correspondiente
--                     de 'meta.affiliation' a 'author[i].institution[j]'.
-- Return: [en] Modified metadata adding for each 'author[i]' the fields
--                (a) 'author[i].sequence'; and (b) 'author[i].institution'.
--		   [es] Metadata modificado agregando para cada 'author[i]' los campos
--                (a) 'author[i].sequence'; y (b) 'author[i].institution'.

local stringify = pandoc.utils.stringify

function Meta(meta)

    if not meta.author then
        return meta
    end

    local author = meta.author
    local aff = meta.affiliation or {}

    for i, aut_i in ipairs(author) do

        -- (a) author[i].sequence --> "first" or "additional"
        aut_i.sequence = (i == 1) and "first" or "additional"

        -- (b) author[i].institution
        aut_i.institution = pandoc.MetaList{}

        for j, institute_index in ipairs(aut_i.institute or {}) do
            aut_i.institution[j] = aff[tonumber(stringify(institute_index))]
        end
    end

    return(meta)
end
