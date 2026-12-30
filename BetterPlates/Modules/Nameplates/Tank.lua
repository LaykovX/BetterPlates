local BP = _G.BetterPlates
local NP = BP:GetModule("NamePlates")

-- For tanks: another color for the enemies that fight somebody else. A plate has no unit to ask, but the client
-- keeps the red glow of its own plate up to date: hidden, no threat; yellow, somebody else has the mob; orange
-- and red, you have it.
local TANK_FORMS = {}   -- Defensive Stance, Bear Form, Dire Bear Form, Frost Presence
for _, id in ipairs({71, 5487, 9634, 48263}) do
    local name = GetSpellInfo(id)
    if name then TANK_FORMS[name] = true end
end
local RIGHTEOUS_FURY = GetSpellInfo(25780)

local function IsTanking()
    for i = 1, GetNumShapeshiftForms() do
        local _, name, active = GetShapeshiftFormInfo(i)
        if active and TANK_FORMS[name] then return true end
    end
    return RIGHTEOUS_FURY and UnitBuff("player", RIGHTEOUS_FURY) ~= nil or false
end

local nextCheck = 0
function NP:UpdateTankMode()
    local now = GetTime()
    if now < nextCheck then return end
    nextCheck = now + 0.25
    local db = self.db.tank
    self.tankActive = db.enable and UnitAffectingCombat("player") and (not db.stanceOnly or IsTanking()) or false
end

function NP:IsAggroLost(frame)
    if frame.UnitType ~= "ENEMY_NPC" or (frame.UnitReaction or 2) > 4 or frame.isTotemPlate or self:GetMinion(frame) then return false end
    local unit = frame.unit
    if unit and UnitExists(unit) then
        local status = UnitThreatSituation("player", unit)
        if status then return status < 2 end
        return UnitAffectingCombat(unit) and true or false
    end
    if frame.Threat:IsShown() then
        local _, green = frame.Threat:GetVertexColor()
        return green > 0.7
    end
    -- No threat of yours: it only counts when the mob is fighting. The client writes its name in red then.
    local red, green = frame.oldName:GetTextColor()
    if red > 0.5 and green < 0.5 then return true end
    local _, maximum = frame.oldHealthBar:GetMinMaxValues()
    return frame.oldHealthBar:GetValue() < maximum
end

function NP:UpdateAggro(frame)
    local lost = self.tankActive and self:IsAggroLost(frame) or nil
    if frame._bpAggroLost == lost then return end
    frame._bpAggroLost = lost
    self:Update_HealthColor(frame)
    self:Update_Name(frame)
end

function NP:GetAggroColor(frame)
    local db = self.db.tank
    return frame._bpAggroLost and db.enable and db.color or nil
end
