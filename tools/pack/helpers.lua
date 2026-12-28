-- read the bundled files
local B64CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64LOOKUP = {}
for CharIndex = 1, #B64CHARS do
	B64LOOKUP[B64CHARS:sub(CharIndex, CharIndex)] = CharIndex - 1
end

local function PureDecode(Data: string): string
	Data = Data:gsub("[^%w%+/=]", "")
	local Out, Buffer, Bits = {}, 0, 0
	for CharIndex = 1, #Data do
		local Char = Data:sub(CharIndex, CharIndex)
		if Char ~= "=" then
			Buffer = Buffer * 64 + (B64LOOKUP[Char] or 0)
			Bits = Bits + 6
			if Bits >= 8 then
				Bits = Bits - 8
				Out[#Out + 1] = string.char(math.floor(Buffer / (2 ^ Bits)) % 256)
				Buffer = Buffer % (2 ^ Bits)
			end
		end
	end
	return table.concat(Out)
end

local ExecutorDecode = nil
pcall(function()
	local Crypt = (typeof(crypt) == "table" and (crypt.base64decode or crypt.base64)) or (typeof(base64) == "table" and base64.decode) or base64_decode
	if type(Crypt) == "function" then
		ExecutorDecode = Crypt
	end
end)

-- verify the executor decoder against the pure one on a small sample;
-- some executors mangle binary base64, so trust only a proven match
local DecodeVerified = false
do
	local Sample = "AAECAwQFBgcICQ==" -- bytes 0x00..0x09
	local Pure = PureDecode(Sample)
	if ExecutorDecode then
		local OkExec, Exec = pcall(ExecutorDecode, Sample)
		if OkExec and Exec == Pure then
			DecodeVerified = true
		end
	end
end

local function Decode(B64: string): string
	if DecodeVerified and ExecutorDecode then
		local Ok, Result = pcall(ExecutorDecode, B64)
		if Ok and type(Result) == "string" then
			return Result
		end
	end
	return PureDecode(B64)
end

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
