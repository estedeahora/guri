local stringify = pandoc.utils.stringify
-- local Str = pandoc.Str
-- local Inlines = pandoc.Inlines

function Meta(m)
    local date = m.date

    if(not date.day or not date.month) then

        for _, v in ipairs(m.history) do
            if(stringify(v.type) == "epub") then
                if(not date.day) then
                    date.day = v.day
                end
                if(not date.month) then
                    date.month = v.month
                end
                v.type = "pub"
            end
        end

        if(not date.day) then
            date.day = os.date("*t").day
        end
        if(not date.month) then
            date.month = os.date("*t").month
        end
    end

    -- a = os.date("*t")
    -- for k, v in pairs(a) do
    --     print(k, v)
    -- end
    -- print(m.history[3].type)
    -- print(pandoc.utils.type(m.date.day))
    -- print(m.date.day, m.date.month, m.date.year)
    return(m)
end

