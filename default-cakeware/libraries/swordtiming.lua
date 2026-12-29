local SwordTiming = {
    SafeSpacing = 0.296,
    HighSpacing = 0.2925,
    HitFloor = 0.285,
    GapFloor = 0.2915,
    ArrivalFloor = 0.2747,
    CooldownCorrection = (0.017999999225139618 / 10) + 0.013412,
    MaxHits = 36
}

function SwordTiming.NormalizeHits(Hits: any): number
    local Value: number? = tonumber(Hits)
    if not Value or Value ~= Value or Value == math.huge or Value == -math.huge then
        return 35
    end
    return math.clamp(math.floor(Value), 1, SwordTiming.MaxHits)
end

function SwordTiming.GetSpacing(Hits: any): number
    local Count: number = SwordTiming.NormalizeHits(Hits)
    return 10 / math.max(Count - 1, 1)
end
local WeaponSpacing: {[number]: number} = {
    [0.21] = 0.229,
    [0.25] = 0.249,
    [0.35] = 0.345,
    [0.4] = 0.341,
    [0.6] = 0.63
}

function SwordTiming.Calculate(Speed: number, Fury: number, High: boolean, Budget: number, Hits: number?)
    local Stock: boolean = Speed == 0.3
    local Normal: number = High and SwordTiming.HighSpacing or SwordTiming.SafeSpacing
    local Spacing: number = Stock and Normal or WeaponSpacing[Speed] or Speed + 0.03
    local RequestedHits: number? = Hits and SwordTiming.NormalizeHits(Hits) or nil
    if RequestedHits then
        local RequestedSpacing: number = SwordTiming.GetSpacing(RequestedHits)
        if Stock then
            -- A numeric hitreg request is exact for the stock sword.
            Spacing = RequestedSpacing
        else
            Spacing = RequestedHits > 35 and math.min(Spacing, RequestedSpacing) or math.max(Spacing, RequestedSpacing)
        end
    end
    Spacing = math.max(Spacing * Fury, Budget)
    if Stock and RequestedHits and RequestedHits > 35 then
        -- Keep high-rate claims at or above the floor, scaled by fury when active.
        Spacing = math.max(Spacing, SwordTiming.HitFloor * math.min(Fury, 1))
    end
    local Scale: number = Spacing / (Stock and Normal or SwordTiming.SafeSpacing)
    local Gap: number = (Scale < 1 and SwordTiming.GapFloor or SwordTiming.HitFloor) * Scale
    if Stock and High then Gap = math.max(Gap, SwordTiming.GapFloor * Fury, Budget) end
    if Stock and RequestedHits then
        -- Neither the gap nor the floor may cancel the requested spacing.
        Gap = math.min(math.max(Gap, math.min(SwordTiming.HitFloor * Fury, Spacing)), Spacing)
    end
    return Spacing, Scale, Gap, math.max(Speed * Fury - SwordTiming.CooldownCorrection, 0), Stock
end

return SwordTiming