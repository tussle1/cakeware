-- cakeware skips server login and sets the premium role locally
local License = ... or {Key = "_key"}
local cakeware = shared.cakeware
local cloneref = cloneref or function(Reference: Instance)
    return Reference
end

getgenv().cakewareuser = "cakeware"
getgenv().cakewarerole = "premium"
getgenv().cakewareispremium = true

if License.Callback then
    task.spawn(License.Callback)
end

print("[cakeware] login skipped and premium set locally")
