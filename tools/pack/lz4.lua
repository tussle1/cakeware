-- LZ4 block decompression (raw block format, no frame header).
-- Paired with tools/pack/bundle.py, which stores each bundled file as one
-- high-compression LZ4 block so cakeware-full.lua stays small.
local function LZ4Block(Source: string, Size: number): string
	local Pieces, Ends = {}, {}
	local Total = 0

	local function Push(Piece: string)
		local Length = #Piece
		if Length == 0 then
			return
		end
		local Count = #Pieces + 1
		Pieces[Count] = Piece
		Total += Length
		Ends[Count] = Total
	end

	-- first piece whose end offset is at or past Pos
	local function PieceAt(Pos: number): number
		local Low, High = 1, #Ends
		while Low < High do
			local Mid = (Low + High) // 2
			if Ends[Mid] < Pos then
				Low = Mid + 1
			else
				High = Mid
			end
		end
		return Low
	end

	-- copy Len bytes starting Distance bytes back from the current end
	local function CopyBack(Distance: number, Len: number)
		local Remaining = Len
		while Remaining > 0 do
			local Pos = Total - Distance + 1
			local Index = PieceAt(Pos)
			local Piece = Pieces[Index]
			local Offset = Pos - ((Ends[Index - 1] or 0) + 1)
			local Available = #Piece - Offset
			-- never read past the bytes already produced (overlapping runs)
			local Take = math.min(Remaining, Available, Distance)
			Push(Piece:sub(Offset + 1, Offset + Take))
			Remaining -= Take
		end
	end

	local Pos = 1
	while Pos <= #Source do
		local Token = string.byte(Source, Pos)
		Pos += 1

		local Literals = Token // 16
		if Literals == 15 then
			while true do
				local Extra = string.byte(Source, Pos) or 0
				Pos += 1
				Literals += Extra
				if Extra ~= 255 then
					break
				end
			end
		end

		if Literals > 0 then
			Push(Source:sub(Pos, Pos + Literals - 1))
			Pos += Literals
		end

		if Pos > #Source then
			break
		end

		local Distance = string.byte(Source, Pos) + string.byte(Source, Pos + 1) * 256
		Pos += 2

		local Match = Token % 16
		if Match == 15 then
			while true do
				local Extra = string.byte(Source, Pos) or 0
				Pos += 1
				Match += Extra
				if Extra ~= 255 then
					break
				end
			end
		end

		CopyBack(Distance, Match + 4)
	end

	local Result = table.concat(Pieces)
	if Size and #Result ~= Size then
		error(`lz4: expected {Size} bytes, decoded {#Result}`, 0)
	end

	return Result
end
