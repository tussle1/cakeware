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

cakeware.Place = 6872274481
local FilePath: string = `{cakeware.Directory}/games/{cakeware.Place}.lua`
local SourcePath: string = `src/games/{cakeware.Place}.lua`
local SourceOk, Source = pcall(readfile, SourcePath)
local CacheOk, Cached = pcall(readfile, FilePath)
local HasSource = SourceOk and type(Source) == "string" and Source ~= "" and Source:sub(1, 1) ~= "<"
local HasCache = CacheOk and type(Cached) == "string" and Cached ~= "" and Cached:sub(1, 1) ~= "<"
local CachePrefix = "-- cakeware cache\n"

if HasSource then
    local CachedSource = HasCache and (Cached:sub(1, #CachePrefix) == CachePrefix and Cached:sub(#CachePrefix + 1) or Cached) or nil
    if CachedSource ~= Source then
        local WriteOk, WriteError = pcall(writefile, FilePath, `{CachePrefix}{Source}`)
        if not WriteOk then
            warn(`[cakeware] could not refresh {FilePath}: {WriteError}`)
        end
    end
    loadstring(Source, "bedwars")()
    return
end

if HasCache then
    loadstring(Cached, "bedwars")()
    return
end
if not SourceOk then
    error(Source, 0)
end
error(`missing or invalid: {FilePath}`, 0)
