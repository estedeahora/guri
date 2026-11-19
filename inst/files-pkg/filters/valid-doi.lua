--- check-doi.lua –
--- Copyright: © 2023 Pablo Santiago SERRATI
--- License: CC-by-nc-sa

local stringify = pandoc.utils.stringify

function Meta(meta)

  if meta.references == nil then
    return meta
  end

  for _, ref in pairs(meta.references) do
    if ref.DOI then
      local doi = stringify(ref.DOI)

      --- Normalizar doi (quitar prefijo https://doi.org/ o http://doi.org/ o www.doi.org/)
      local normalized = doi:gsub("^https?://", "")
        :gsub("^www%.doi%.org/", "doi.org/")
        :match("^doi%.org/(.*)$") or doi
      if not normalized:match("^10%.%d+/.+") then
        error("Invalid DOI: " .. normalized)
      end
      if normalized ~= doi then
        pandoc.log.warn(string.format(
          "Normalized DOI from %q to %q. Please correct the value in the original reference.",
          doi, normalized
        ))
        ref.DOI = normalized
      end
    end
  end

  return meta
end
