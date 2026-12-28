if not game:IsLoaded() then
	game.Loaded:Wait()
end
if shared.cakewareloading and coroutine.status(shared.cakewareloading) ~= "dead" then
	return
end
shared.cakewareloading = coroutine.running()
if shared.cakeware then
	shared.cakeware:Uninject()
end

for _, Folder in {Directory, Directory.."/games", Directory.."/profiles", Directory.."/assets", Directory.."/libraries", Directory.."/guis"} do
	if not isfolder(Folder) then
		makefolder(Folder)
	end
end

-- decide what to write before touching the payload: an untouched install (the
-- common case) never decodes or inflates anything at all
local Writes = {}
for _, Entry in Files do
	local Rel, _, _, Size, Head, Tail = table.unpack(Entry)
	local Dest = Directory .. "/" .. Rel
	local Parent = Dest:match("^(.+)/[^/]+$")
	if Parent and not isfolder(Parent) then
		makefolder(Parent)
	end

	local NeedsWrite = not isfile(Dest)
	if not NeedsWrite and not Rel:find("/profiles/") then
		local Ok, Existing = pcall(readfile, Dest)
		if not Ok or type(Existing) ~= "string" or #Existing ~= Size then
			NeedsWrite = true
		elseif Size > 0 and (Existing:sub(1, #Head) ~= Head or Existing:sub(-#Tail) ~= Tail) then
			NeedsWrite = true
		end
	end
	if NeedsWrite then
		table.insert(Writes, Entry)
	end
end

local Installed = #Files
if #Writes > 0 then
	local Blob = Decode(Payload)
	for _, Entry in Writes do
		local Rel, Offset, Length, Size = table.unpack(Entry)
		local Ok, Content = pcall(function()
			return LZ4Block(Blob:sub(Offset, Offset + Length - 1), Size)
		end)
		if Ok and type(Content) == "string" and #Content == Size then
			writefile(Directory .. "/" .. Rel, Content)
		else
			warn("[cakeware] could not unpack " .. Rel)
		end
	end
end

