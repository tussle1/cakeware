local cakeware = shared.cakeware
local loadstring = function(...)
    local Chunk, Message = loadstring(...)
    if Message and cakeware then
        pcall(function()
            cakeware:CreateNotification("cakeware", `couldnt load {Message}`, 30, "alert")
        end)
    end
    return Chunk
end
local isfile = isfile or function(File: string)
    local Success, Result = pcall(function()
        return readfile(File)
    end)
    return Success and Result ~= nil and Result ~= ""
end
cakeware.Place = 6872274481
local FilePath: string = `{cakeware.Directory}/games/{cakeware.Place}.lua`
if not isfile(FilePath) then
    local Success, Result = pcall(function()
        return (select(2, pcall(function() return readfile(FilePath) end)) or select(2, pcall(function() return readfile(`src/{select(1, FilePath:gsub(`^{cakeware.Directory}/`, ""))}`) end)))
    end)
    if not Success then
        error(Result)
    end

    writefile(FilePath, `-- cakeware cache\n{Result}`)
end
loadstring(readfile(FilePath), "bedwars")()