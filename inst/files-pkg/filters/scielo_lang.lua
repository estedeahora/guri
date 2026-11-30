-- retener solo primeros dos caracteres de código (si el código es de la forma lang-reg, ej: "es-ES")

local stringify = pandoc.utils.stringify

function Meta(m)
  m.lang = stringify(m.lang):gsub("%-.*", "")
  -- m.journal.lang = m.lang
  m.journal.lang = stringify(m.journal.lang):gsub("%-.*", "")

  return m
end
