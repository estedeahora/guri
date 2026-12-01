local stringify = pandoc.utils.stringify

function Meta(m)
    local date = m.date
    local publication
    local history = pandoc.MetaList{}

    for _, v in ipairs(m.history or {}) do
        if v.type and stringify(v.type) == "epub" then
            publication = v
        else
            history:insert(v)
        end
    end

    publication = publication or date
    if not publication or not (publication.day and publication.month and publication.year) then
        error("SciELO requires a complete publication date. Set day, month and year " ..
              "in the history entry with type: epub, or supply a complete date in _issue.yaml.")
    end
    if not date or not date.year then
        error("SciELO requires the issue year in the date field of _issue.yaml.")
    end

    m["scielo-publication-date"] = publication
    m["scielo-collection-date"] = date
    m.history = #history > 0 and history or nil
    return(m)
    
end
