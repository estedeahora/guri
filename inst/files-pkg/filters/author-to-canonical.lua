--- author-to-canonical - Convert guri author and affiliation metadata.
--- Implements the canonical author/institute format of ScholarlyMeta
--- (scholarly-metadata.lua) for guri's affiliation metadata.
--- ScholarlyMeta: Copyright (c) 2017-2021 Albert Krewinkel and Robert Winkler.
--- Original source and ISC license notice:
--- https://github.com/pandoc/lua-filters/blob/master/scholarly-metadata/scholarly-metadata.lua
---
--- Guri implementation: Copyright (c) 2024 Pablo Santiago SERRATI.
--- License for the guri implementation: CC-BY-NC-SA, as for the package.

-- Summary:
-- The author-to-canonical.lua is a Pandoc Lua filter that changes authors and organization
-- information to "canonical form", as achieved with the 'scholarly-metadata.lua' filter.
-- This allows the use of 'author-info-blocks.lua'.

local stringify = pandoc.utils.stringify

-- Meta(m) --------------------------------------------------------------------------------------
-- Description: [en] Changes authors and organization information to "canonical form", as achieved 
--                     with the 'scholarly-metadata.lua' filter (https://github.com/pandoc/lua-filters/tree/master/scholarly-metadata).
--                     This allows the use of 'author-info-blocks.lua' (https://github.com/pandoc/lua-filters/tree/master/author-info-blocks).
--				[es] Cambia autores y organizaciones a "forma canónica", como se consigue con el 
--                     filtro 'scholarly-metadata.lua' (https://github.com/pandoc/lua-filters/tree/master/scholarly-metadata).
--                     Esto permite utilizar 'author-info-blocks.lua' (https://github.com/pandoc/lua-filters/tree/master/author-info-blocks).
-- Return: [en] Metadata modified. See <https://github.com/pandoc/lua-filters/tree/master/scholarly-metadata>
--		   [es] Metadata modificado. Ver <https://github.com/pandoc/lua-filters/tree/master/scholarly-metadata>

function Meta(meta)

    if(meta.affiliation) then
        
        -- meta.affiliation --> to meta.institute (con sólo 'index' y 'name')
        local inst = {}
        local inst_dict = {}

        for k, v in ipairs(meta.affiliation) do
            inst[k] = {}
            inst[k].index = k
            inst[k].name = v.organization

            -- Add meta.affiliation[i].id and meta.affiliation[i].name
            v.index = k
            v.name = v.organization

            local id = stringify(v.id)
            if inst_dict[id] then
                error("Duplicate affiliation id in metadata: " .. id)
            end
            inst_dict[id] = k
        end

        -- Modifies meta.author
        local aut = meta.author
        for i = 1, #aut do

            -- Add meta.aut[i].id and meta.aut[i].name
            aut[i].name = stringify(aut[i]["given-names"]) .. " " .. stringify(aut[i]["surname"]) 
            aut[i].name = pandoc.MetaInlines{pandoc.Str(aut[i].name)}
            aut[i].id = aut[i].name

            -- Add to meta.author[i].institute a table with 'institute indexes' 
            aut[i].institute = pandoc.MetaList{}
            for _, aff in ipairs(aut[i].affiliation or {}) do
                local target_id = stringify(aff)
                local idx = inst_dict[target_id]
                if idx then
                    aut[i].institute:insert(idx)
                else
                    pandoc.log.warn("Affiliation id not found in metadata: " .. target_id)
                end
            end

        end

        meta.author = aut
        meta.institute = inst
        
        return meta
    end
end