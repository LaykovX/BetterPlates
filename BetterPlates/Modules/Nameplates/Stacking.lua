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
    if not frame._bpStack then return end
    local plate = frame:GetParent()
    plate:SetClampRectInsets(0, 0, 0, 0)
    plate:SetClampedToScreen(false)
    frame._bpStack.offset, frame._bpStack.clamped = 0, nil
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
    if not active and not self.stackingActive then return end
    self.stackingActive = active

    for i = #list, 1, -1 do list[i] = nil end
    for i = #placed, 1, -1 do placed[i] = nil end
    for frame in pairs(self.VisiblePlates) do
        local x, y
        if active and Stacks(frame) then x, y = Bottom(frame:GetParent()) end
        if y then
            local s = frame._bpStack
            if not s then s = {offset = 0, plateID = frame.plateID, frame = frame}; frame._bpStack = s end
            -- The bar hangs from the top of the plate, and plates have different heights.
            s.x, s.y, s.top = x, y, y + frame:GetParent():GetHeight()
            s.key = s.top + (s.offset > 1 and STICKY or 0)
            s.width, s.height = PlateRoom(frame)
            list[#list + 1] = s
        else
            self:ResetStacking(frame)
        end
    end
    table.sort(list, ByHeight)

    local top = WorldFrame:GetHeight()
    local ease = math.min(1, (elapsed or 0) * SPEED)
    for i, s in ipairs(list) do
        -- placed is sorted from low to high, so one pass finds the first free place above.
        local y, at = s.top, #placed + 1
        for j, other in ipairs(placed) do
            local near = math.abs(s.x - other.x) < (s.width + other.width) / 2 * db.stackH
            local gap = (s.height + other.height) / 2 * db.stackV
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
        if goal == 0 and s.offset < 0.5 then
            if s.clamped then self:ResetStacking(s.frame) else s.offset = 0 end
        elseif s.offset > 0 then
            local half = plate:GetWidth() / 2
            plate:SetClampRectInsets(half, -half, 0, -(s.y + s.offset))
            if not s.clamped then plate:SetClampedToScreen(true); s.clamped = true end
        end
    end
end
