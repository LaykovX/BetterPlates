local BP = _G.BetterPlates
local NP = BP:GetModule("NamePlates")

-- Stacking like Retail (nameplateMotion 1): a plate stays over its unit and only goes up, smoothly,
-- when a lower one is in its way. The 3.3.5a client spreads plates in every direction instead, and it
-- places them again on every frame, so SetPoint does not last. The clamp does: with a bottom inset the
-- client itself keeps the plate that much higher, click area included.
local SPEED = 8        -- how fast a plate goes to its place
local STICKY = 4       -- a raised plate stays on top until it is this much lower than the other
local list, placed = {}, {}

local function ByHeight(a, b)
    if a.key ~= b.key then return a.key < b.key end
    return a.plateID < b.plateID
end

local function Bottom(plate)
    local point, _, _, x, y = plate:GetPoint(1)
    if not y then return nil end
    local height = plate:GetHeight()
    if string.find(point, "TOP") then y = y - height
    elseif not string.find(point, "BOTTOM") then y = y - height / 2 end
    return x, y
end

function NP:ResetStacking(frame)
    local plate = frame:GetParent()
    if frame._bpStack then frame._bpStack.offset = 0 end
    if not plate._bpClamped then return end
    plate:SetClampRectInsets(0, 0, 0, 0)
    plate:SetClampedToScreen(false)
    plate._bpClamped = nil
end

-- y: where the client wants the bottom. top: how far the plate may go out of the screen by the top.
local function Raise(plate, y, offset, top)
    local half, bottom = plate:GetWidth() / 2, y + offset
    if plate._bpClamped == bottom and plate._bpClampHalf == half and plate._bpClampTop == top then return end
    plate:SetClampRectInsets(half, -half, -top, -bottom)
    plate:SetClampedToScreen(true)   -- the insets alone wait until the plate moves
    plate._bpClamped, plate._bpClampHalf, plate._bpClampTop = bottom, half, top
end

-- Room the plate takes on the screen: bar and name, not the click area.
local function PlateRoom(frame)
    if frame.showTotemIcon then
        local db = NP.db.totems
        local size = (db.size or 36) + 4
        if db.displayMode == "FULL" then return math.max(size, db.nameplate.width), size + db.nameplate.height + 14 end
        return size, size
    end
    local health = NP:GetLayoutUnitDB(frame).health
    local scale = frame._bpScale or 1
    return health.width * scale, (health.height + 16) * scale
end

local function Stacks(frame)
    if frame._bpFiltered then return false end
    if not frame.UnitType or not frame.UnitReaction then return false end
    if frame.UnitReaction > 4 and NP:IsNameOnly(frame) then return false end   -- a name alone stays over its unit
    return not frame.isTotemPlate or frame.showTotemIcon or frame.showTotemNameplate
end

function NP:UpdateStacking(elapsed)
    local db = self.db
    local active = db.motionType == "RETAIL"
    if not active and not self.stackingActive and not self.anyLift then return end
    self.stackingActive = active

    for i = #list, 1, -1 do list[i] = nil end
    for i = #placed, 1, -1 do placed[i] = nil end
    for frame in pairs(self.VisiblePlates) do
        local x, y
        local plate = frame:GetParent()
        if active and Stacks(frame) then x, y = Bottom(plate) end
        if y then
            local s = frame._bpStack
            if not s then s = {offset = 0, plateID = frame.plateID, frame = frame}; frame._bpStack = s end
            -- The bar hangs from the top of the plate, and plates have different heights.
            s.x, s.y, s.top = x, y, y + plate:GetHeight()
            s.key = s.top + (s.offset > 1 and STICKY or 0)
            s.width, s.height = PlateRoom(frame)
            list[#list + 1] = s
        else
            -- Not stacked, but raised to cover the icon of the pet; its bar may leave the screen like any other.
            local lift = plate._bpLift or 0
            if lift > 0 then x, y = Bottom(plate) end
            if y then
                if frame._bpStack then frame._bpStack.offset = 0 end
                Raise(plate, y, lift, lift + plate:GetHeight())
            else
                self:ResetStacking(frame)
            end
        end
    end
    table.sort(list, ByHeight)

    local top = WorldFrame:GetHeight()
    local abs, stackH, stackV = math.abs, db.stackH, db.stackV
    local ease = math.min(1, (elapsed or 0) * SPEED)
    for i, s in ipairs(list) do
        -- placed is sorted from low to high, so one pass finds the first free place above.
        local y, at = s.top, #placed + 1
        for j, other in ipairs(placed) do
            local near = abs(s.x - other.x) < (s.width + other.width) / 2 * stackH
            local gap = (s.height + other.height) / 2 * stackV
            if near and y > other.final - gap and y < other.final + gap then y = other.final + gap end
        end
        s.final = y
        for j, other in ipairs(placed) do
            if other.final > y then at = j; break end
        end
        table.insert(placed, at, s)

        local plate = s.frame:GetParent()
        local goal = math.max(0, math.min(y, top) - s.top)
        s.offset = s.offset + (goal - s.offset) * ease
        local lift = plate._bpLift or 0
        if goal == 0 and s.offset < 0.5 then s.offset = 0 end
        if s.offset + lift > 0 then Raise(plate, s.y, s.offset + lift, lift) else self:ResetStacking(s.frame) end
    end
end
