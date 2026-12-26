local BP = _G.BetterPlates
local NP = BP:GetModule("NamePlates")

-- Friendly plates reduced to the name (the idea of Kui Nameplates). The look is the "NAME_ONLY"
-- layout of the unit settings; the target keeps its full plate.
local FRIENDLY = {FRIENDLY_PLAYER = true, FRIENDLY_PET = true, FRIENDLY_NPC = true}

-- The skull of the client. It is made transparent, but still shown or hidden by the client.
function NP:IsBoss(frame)
    if frame.UnitType ~= "ENEMY_NPC" and frame.UnitType ~= "FRIENDLY_NPC" then return false end   -- a player far above you has it too
    if frame.previewBoss ~= nil then return frame.previewBoss end
    return frame.BossIcon and frame.BossIcon:IsShown()
end

function NP:IsNameOnly(frame)
    if frame.previewNameOnly ~= nil then return frame.previewNameOnly end
    if frame.isTarget then return false end
    if self.nameOnlyActive and FRIENDLY[frame.UnitType] then return true end
    -- NPCs have their own switches, in a raid or not. A gargoyle or an image is a pet, not an NPC.
    if frame.UnitType ~= "ENEMY_NPC" and frame.UnitType ~= "FRIENDLY_NPC" then return false end
    local db, reaction = self.db.nameOnly, frame.UnitReaction or 2
    if db.bossBars and self:IsBoss(frame) then return false end
    local on
    if frame.UnitType == "FRIENDLY_NPC" or reaction > 4 then on = db.friendlyNPC
    elseif reaction == 4 then on = db.neutralNPC
    else on = db.hostileNPC end
    return on and not self:GetMinion(frame) or false
end

-- Arena teams and battlegrounds are raid groups too: the instance goes first.
local function Place(self)
    return self.instanceKind or GetNumRaidMembers() > 0 and "raid" or "world"
end

function NP:UpdateNameOnly()
    local db = self.db.nameOnly
    local active = self.db.enable ~= false and db.enable == true and db.places[Place(self)] == true
    self.nameOnlyActive = active
    -- Friendly plates are switched on in those places and go back to how they were afterwards.
    if active and db.autoShow then
        if db.previous == nil then
            db.previous = GetCVar("nameplateShowFriends") or "0"
            BP:SafeSetCVar("nameplateShowFriends", "1")
        end
    elseif db.previous ~= nil then
        BP:SafeSetCVar("nameplateShowFriends", db.previous)
        db.previous = nil
    end
end

-- The letters that match the missing health turn gray. Cuts between characters, not bytes.
function BP:ShadeName(name, health, maximum)
    if not maximum or maximum <= 0 or health >= maximum then return name end
    local starts = {}
    for i = 1, #name do
        local byte = string.byte(name, i)
        if byte < 128 or byte >= 192 then starts[#starts + 1] = i end
    end
    local alive = math.ceil(#starts * math.max(0, health) / maximum)
    if alive >= #starts then return name end
    local cut = starts[alive + 1]
    return string.sub(name, 1, cut - 1) .. "|cff666666" .. string.sub(name, cut) .. "|r"
end
