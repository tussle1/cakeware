--!nocheck
-- cakeware with the files and icons from src bundled inside
local Directory = "cakeware"

-- say out loud that we started, so a dead console means the executor never ran this
do
	local Executor = "unknown"
	pcall(function()
		Executor = identifyexecutor and identifyexecutor() or "unknown"
	end)
	print(`[cakeware] boot on {Executor}, file api: {type(writefile) == "function" and "yes" or "no"}`)
end

-- executors with no file api (most phones): keep the files in memory and run anyway.
-- nothing is written to disk, so assets that need getcustomasset just fall back.
if type(writefile) ~= "function" or type(readfile) ~= "function" or type(isfile) ~= "function" then
	local Memory, Folders = {}, { [Directory] = true }
	local function publish(Name, Fn)
		getgenv()[Name] = Fn
		if type(getfenv) == "function" then
			pcall(function()
				getfenv(0)[Name] = Fn
			end)
		end
	end
	publish("writefile", function(Path, Data)
		Memory[Path] = tostring(Data)
	end)
	publish("readfile", function(Path)
		local Data = Memory[Path]
		if Data == nil then
			error("file not found: " .. tostring(Path), 0)
		end
		return Data
	end)
	publish("isfile", function(Path)
		return Memory[Path] ~= nil
	end)
	publish("delfile", function(Path)
		Memory[Path] = nil
	end)
	publish("appendfile", function(Path, Data)
		Memory[Path] = (Memory[Path] or "") .. tostring(Data)
	end)
	publish("makefolder", function(Path)
		Folders[Path] = true
	end)
	publish("isfolder", function(Path)
		return Folders[Path] == true
	end)
	publish("delfolder", function(Path)
		Folders[Path] = nil
	end)
	publish("listfiles", function(Path)
		local Out = {}
		for Key in pairs(Memory) do
			if string.sub(Key, 1, #Path + 1) == Path .. "/" then
				table.insert(Out, Key)
			end
		end
		return Out
	end)
	print("[cakeware] no file api on this executor, running from memory")
end
