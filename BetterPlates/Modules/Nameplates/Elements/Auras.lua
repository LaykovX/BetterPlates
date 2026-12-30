local BP = _G.BetterPlates
local NP = BP:GetModule("NamePlates")

local CreateFrame = CreateFrame
local GetTime = GetTime
local UnitAffectingCombat = UnitAffectingCombat
local UnitBuff = UnitBuff
local UnitDebuff = UnitDebuff
local UnitExists = UnitExists
local UnitGUID = UnitGUID
local UnitName = UnitName
local UnitIsUnit = UnitIsUnit
local UnitIsPlayer = UnitIsPlayer

local swipePath = [[Interface\AddOns\BetterPlates\Media\Auras\swipe]]

local timeMinute = 60
local timeHour = 3600
local timeDay = 86400
local aboutMinute = 59.5
local aboutHour = 60 * 59.5
local aboutDay = 3600 * 23.5

local INTERRUPT_LOCKOUT_DURATIONS = {
    [57994] = 2, -- Wind Shear
    [6552] = 4, -- Pummel
    [1766] = 5, -- Kick
    [72] = 6, -- Shield Bash
    [47528] = 4, -- Mind Freeze
    [2139] = 8, -- Counterspell
    [19647] = 6, -- Spell Lock
    [19675] = 4, -- Feral Charge - Bear interrupt effect
}

local function NormalizeGUID(guid)
    if not guid then return nil end
    return string.lower(tostring(guid))
end

local function NormalizeName(name)
    if not name or name == "" then return nil end
    return string.lower(tostring(name))
end

local function ClearTable(tbl)
    if wipe then return wipe(tbl) end
    for k in pairs(tbl) do tbl[k] = nil end
end

local function Round(value)
    return math.floor((tonumber(value) or 0) + 0.5)
end

local function FormatTime(seconds, showDecimals)
    seconds = tonumber(seconds) or 0
    if seconds < 1 and showDecimals then
        return string.format("%.1f", seconds)
    elseif seconds < aboutMinute then
        local rounded = Round(seconds)
        if rounded ~= 0 then return tostring(rounded) end
        return ""
    elseif seconds < aboutHour then
        return tostring(Round(seconds / timeMinute)) .. "m"
    elseif seconds < aboutDay then
        return tostring(Round(seconds / timeHour)) .. "h"
    end
    return tostring(Round(seconds / timeDay)) .. "d"
end

local function TimeColor(seconds)
    seconds = tonumber(seconds) or 0
    if seconds <= 1 then
        return 1, seconds, seconds
    end
    return 1, 1, 1
end

local function IsNPCUnitType(unitType)
    return unitType == "ENEMY_NPC" or unitType == "FRIENDLY_NPC"
end

local function UnitGroup(unitType)
    if unitType == "ENEMY_PLAYER" then return "enemyPlayer" end
    if unitType == "ENEMY_PET" then return "enemyPet" end
    if IsNPCUnitType(unitType) then return "npcTarget" end
    return nil
end

local function GetUnitDB(db, unitType)
    local group = UnitGroup(unitType)
    return group and db and db.units and db.units[group] or nil
end

-- Friendly players have a row of chosen spells. Friendly pets show the groups of the enemies (crowd control,
-- interrupts, defensives, your own). The NPCs, and the pets and summons of each side, have a switch of their own
-- that needs neither of the two main ones.
local function GetAuraSettings(settings, unitType, isMinion)
    local friendly = unitType == "FRIENDLY_PET" or isMinion and unitType == "FRIENDLY_NPC"
    if friendly or isMinion or unitType == "ENEMY_PET" then
        local unitDB = friendly and settings.friendlyAuras.units.friendlyPet or settings.auras.units.enemyPet
        return settings.auras, unitDB, unitDB.enable ~= false
    end
    if IsNPCUnitType(unitType) then
        local unitDB = settings.auras.units.npcTarget
        return settings.auras, unitDB, unitDB.enable ~= false
    end
    local db = unitType == "FRIENDLY_PLAYER" and settings.friendlyAuras or settings.auras
    local unitDB = unitType == "FRIENDLY_PLAYER" and db.units.friendlyPlayer or GetUnitDB(db, unitType)
    return db, unitDB, db.enable ~= false and unitDB ~= nil and unitDB.enable ~= false
end

function NP:AreNPCOrPetAurasOn()
    return self.db.auras.units.npcTarget.enable ~= false or self.db.auras.units.enemyPet.enable ~= false or self.db.friendlyAuras.units.friendlyPet.enable ~= false
end

local function IsFriendlyAuraWhitelisted(db, name, spellID)
    local whitelist = db and db.whitelist
    if not whitelist then return false end

    if spellID and whitelist.spells and whitelist.spells[spellID] then
        return true
    end

    if name and whitelist.names then
        local key = string.lower(tostring(name))
        if whitelist.names[key] then return true end
    end

    return false
end

local function AuraAllowed(frame, unit, unitDB, db)
    if not frame or not unit or not unitDB or unitDB.enable == false then return false end
    if UnitIsUnit(unit, "player") then return false end

    if IsNPCUnitType(frame.UnitType) then
        -- NPC auras are hard-target only. Reuse the same physical target proof
        -- used by NPC castbars, so same-name mob clusters do not inherit target auras.
        if unit ~= "target" then return false end
        if not NP.IsNativeTargetNPCPlate or not NP:IsNativeTargetNPCPlate(frame) then return false end
        local targetType = NP.GetUnitTypeFromUnit and NP:GetUnitTypeFromUnit("target") or nil
        if not IsNPCUnitType(targetType) then return false end
    elseif frame.UnitType ~= "ENEMY_PLAYER" and frame.UnitType ~= "ENEMY_PET" and frame.UnitType ~= "FRIENDLY_PET" then
        return false
    end

    if db.showOnlyInCombat and not UnitAffectingCombat("player") then return false end
    if db.showUnitInCombat and not UnitAffectingCombat(unit) then return false end
    return true
end

local function FriendlyAuraAllowed(frame, unit, unitDB, db)
    if not frame or not unit or not unitDB or unitDB.enable == false then return false end
    if frame.UnitType ~= "FRIENDLY_PLAYER" then return false end
    if UnitIsUnit(unit, "player") then return false end
    return db and db.enable ~= false
end

local function RecycleAuraRecords(records, pool)
    if not records then return end
    pool = pool or {}
    for i = #records, 1, -1 do
        local record = records[i]
        records[i] = nil
        if record then
            ClearTable(record)
            pool[#pool + 1] = record
        end
    end
    return pool
end

local function AcquireAuraRecord(records, pool)
    local record = pool and pool[#pool] or nil
    if record then
        pool[#pool] = nil
    else
        record = {}
    end
    records[#records + 1] = record
    return record
end

-- Auras of units without a token (not targeted, not in the group, not an arena opponent), from the combat log.
-- The log tells the start and the end of an aura, not how long it lasts: that is learned from every unit that can
-- be asked, and these are the ones known beforehand, on players.
-- shortcut: diminishing returns are not counted, so a second crowd control may show too much time until the log
-- ends it, and a mob nobody has targeted takes the auras of another of its name while only one of them is in sight;
-- needs a client that names the unit of a plate.
local PLAYER_DURATIONS = {}
for seconds, ids in pairs({
    [3] = {30283, 30413, 30414, 47846, 47847, 6789, 17925, 17926, 27223, 47859, 47860, 1330, 47481, 24394, 34490, 64044, 853},
    [4] = {1776, 1833, 19503, 46968, 5588, 55021, 8983},
    [5] = {5589, 44572, 31661, 33041, 33042, 33043, 42949, 42950, 12809, 47476, 15487, 48707, 31224, 19263},
    [6] = {33786, 8643, 10308, 5484, 46924},
    [8] = {8122, 8124, 10888, 10890, 122, 865, 6131, 10230, 27088, 42917, 5246, 17928, 33206},
    [10] = {118, 12824, 12825, 12826, 28271, 28272, 61305, 61721, 61780, 5782, 6213, 6215, 2094, 51514, 6770, 2070, 11297, 51724,
        3355, 14308, 14309, 60210, 6358, 339, 1062, 5195, 5196, 9852, 9853, 26989, 53308, 676, 51722, 64058, 45524, 1715, 45438, 10278},
    [12] = {642, 48792, 22812, 871},
    [15] = {26669},
    [20] = {31884, 12472},
}) do
    for _, id in ipairs(ids) do PLAYER_DURATIONS[id] = seconds end
end

local UNKNOWN_TIME = 60   -- an aura of unknown length goes by then, if the log did not say it ended
local IS_PLAYER = 0x400
local logged, loggedByName, nextLogPrune = {}, {}, 0

local function LearnedDurations(isPlayer)
    BetterPlatesDB.durations = BetterPlatesDB.durations or {player = {}, other = {}}
    return BetterPlatesDB.durations[isPlayer and "player" or "other"]
end

local function LearnDuration(unit, spellID, duration)
    duration = tonumber(duration)
    if not spellID or not duration then return end
    local known = LearnedDurations(UnitIsPlayer(unit))
    if duration > (known[spellID] or -1) then known[spellID] = duration end
end

local function DurationOf(spellID, isPlayer)
    local known, given = LearnedDurations(isPlayer)[spellID], isPlayer and PLAYER_DURATIONS[spellID] or nil
    if known and given then return math.max(known, given) end
    return known or given
end

function NP:ResetLoggedAuras()
    ClearTable(logged)
    ClearTable(loggedByName)
end

local function ForgetLogged(guid)
    local entry = logged[guid]
    if not entry then return end
    logged[guid] = nil
    loggedByName[entry.name][guid] = nil
    if not next(loggedByName[entry.name]) then loggedByName[entry.name] = nil end
end

local function PruneLogged(guid, now)
    local entry, changed = logged[guid], false
    for i = #entry.list, 1, -1 do
        if entry.list[i].stop <= now then table.remove(entry.list, i); changed = true end
    end
    if #entry.list == 0 then ForgetLogged(guid) end
    return changed
end

local mobPlates = {}   -- the plate of each GUID already told apart, see BindMob

-- A mob told apart changes its own plate only; the plates of the others do not depend on it.
function NP:RefreshLoggedPlates(name, guid)
    local own = guid and mobPlates[guid]
    if own then
        if not self:GetAuraUnit(own) then self:Update_Auras(own, "log") end
        return
    end
    for frame in pairs(self.VisiblePlates) do
        if frame.UnitName == name and not frame._bpMobGUID and not self:GetAuraUnit(frame) then self:Update_Auras(frame, "log") end
    end
end

function NP:LogAura(eventType, sourceGUID, destGUID, destName, destFlags, spellID, auraType, amount)
    if self.db.auras.fromLog == false or not destGUID then return end
    local now = GetTime()
    if now >= nextLogPrune then
        nextLogPrune = now + 10
        for guid, entry in pairs(logged) do
            if PruneLogged(guid, now) then self:RefreshLoggedPlates(entry.name, guid) end
        end
    end

    local entry = logged[destGUID]
    if eventType == "UNIT_DIED" or eventType == "UNIT_DESTROYED" then
        if entry then ForgetLogged(destGUID); self:RefreshLoggedPlates(entry.name, destGUID) end
        return
    end
    local lockout = eventType == "SPELL_INTERRUPT" and INTERRUPT_LOCKOUT_DURATIONS[spellID] or nil
    local removed = eventType == "SPELL_AURA_REMOVED"
    local fewer = eventType == "SPELL_AURA_REMOVED_DOSE"
    if not removed and not fewer and not lockout and eventType ~= "SPELL_AURA_APPLIED"
        and eventType ~= "SPELL_AURA_REFRESH" and eventType ~= "SPELL_AURA_APPLIED_DOSE" then return end
    if (removed or fewer) and not entry then return end

    local at
    for i, aura in ipairs(entry and entry.list or {}) do
        if aura.spellID == spellID and aura.source == sourceGUID then at = i; break end
    end
    if removed then
        if not at then return end
        table.remove(entry.list, at)
        if #entry.list == 0 then ForgetLogged(destGUID) end
        self:RefreshLoggedPlates(entry.name, destGUID)
        return
    end
    if fewer and not at then return end

    local isPlayer = bit.band(destFlags or 0, IS_PLAYER) ~= 0
    local aura = at and entry.list[at]
    if not aura then
        local name, _, icon = GetSpellInfo(spellID)
        local mine = sourceGUID == UnitGUID("player")
        if not name or not destName then return end
        if not mine and not BP.AuraRules[spellID] and not IsFriendlyAuraWhitelisted(self.db.friendlyAuras, name, spellID) then return end
        local duration = lockout or DurationOf(spellID, isPlayer)
        -- The log is full of buffs that never end; one of unknown length is most likely one of them.
        if auraType == "BUFF" and not duration then return end
        if not entry then
            entry = {name = string.match(destName, "^[^-]+"), isPlayer = isPlayer, list = {}}
            logged[destGUID] = entry
            loggedByName[entry.name] = loggedByName[entry.name] or {}
            loggedByName[entry.name][destGUID] = entry
        end
        aura = {spellID = spellID, source = sourceGUID, name = name, icon = icon, type = auraType == "BUFF" and "HELPFUL" or "HARMFUL",
            mine = mine, duration = duration or false}
        entry.list[#entry.list + 1] = aura
    end
    aura.count = tonumber(amount) or aura.count or 0
    if not fewer then
        if not lockout then aura.duration = DurationOf(spellID, isPlayer) or false end
        local seconds = aura.duration
        aura.stop = now + (not seconds and UNKNOWN_TIME or seconds == 0 and 3600 or seconds)
        aura.expiration = seconds and seconds > 0 and aura.stop or 0
    end
    self:RefreshLoggedPlates(entry.name, destGUID)
end

-- Mobs of one name are told apart from the moment each is the target or under the mouse: its plate is its own until
-- it hides. A target is the better proof of the two.
local candidate, candidateGUID, candidateSince, nextIdentify = nil, nil, 0, 0

function NP:ForgetMob(frame)
    if frame._bpMobGUID then mobPlates[frame._bpMobGUID] = nil end
    frame._bpMobGUID, frame._bpMobByTarget = nil, nil
end

local function SameHealth(frame, unit)
    local _, top = frame.oldHealthBar:GetMinMaxValues()
    local maximum = UnitHealthMax(unit)
    return top > 0 and maximum > 0 and math.abs(frame.oldHealthBar:GetValue() / top - UnitHealth(unit) / maximum) < 0.02
end

function NP:BindMob(frame, unit)
    local guid, byTarget = UnitGUID(unit), unit == "target"
    local old = guid and mobPlates[guid]
    if not guid or not SameHealth(frame, unit) then return end
    if old == frame then frame._bpMobByTarget = frame._bpMobByTarget or byTarget return end
    if not byTarget and (frame._bpMobByTarget or old and old._bpMobByTarget) then return end
    if old then self:ForgetMob(old); self:Update_Auras(old, "identified") end
    self:ForgetMob(frame)
    frame._bpMobGUID, frame._bpMobByTarget = guid, byTarget
    mobPlates[guid] = frame
    self:Update_Auras(frame, "identified")
end

-- The client dims every plate but the one of the target, some frames after the target changes: one plate alone must
-- stand out, twice in a row.
function NP:IdentifyTarget()
    local now = GetTime()
    if now < nextIdentify then return end
    nextIdentify = now + 0.1
    local guid = self.db.auras.fromLog ~= false and UnitExists("target") and UnitGUID("target")
    local known = guid and mobPlates[guid]
    if not guid or known and known._bpMobByTarget then candidate = nil return end
    local found
    for frame in pairs(self.VisiblePlates) do
        if self:IsNativeTargetNPCPlate(frame) then
            if found then candidate = nil return end
            found = frame
        end
    end
    if not found or found ~= candidate or guid ~= candidateGUID then
        candidate, candidateGUID, candidateSince = found, guid, now
    elseif now - candidateSince >= 0.1 then
        self:BindMob(found, "target")
    end
end

-- What the log knows of the unit of a plate: of that very mob if it is known, or when its name leaves no doubt.
function NP:GetLoggedAuras(frame)
    local byGUID = self.db.auras.fromLog ~= false and loggedByName[frame.UnitName or ""]
    if not byGUID then return nil end
    local own = frame._bpMobGUID
    if own then
        if byGUID[own] then PruneLogged(own, GetTime()) end
        return byGUID[own] and #byGUID[own].list > 0 and byGUID[own] or nil
    end
    local function IsPlayer(plate)
        return (plate.UnitType == "ENEMY_PLAYER" or plate.UnitType == "FRIENDLY_PLAYER") and not self:IsMirrorImage(plate)
    end
    local isPlayer = IsPlayer(frame)
    for other in pairs(self.VisiblePlates) do
        if other ~= frame and other.UnitName == frame.UnitName and IsPlayer(other) == isPlayer then return nil end
    end
    local found, foundGUID
    for guid, entry in pairs(byGUID) do
        if entry.isPlayer == isPlayer then
            if found then return nil end
            found, foundGUID = entry, guid
        end
    end
    if not found then return nil end
    PruneLogged(foundGUID, GetTime())
    return #found.list > 0 and found or nil
end

-- Same answers as UnitDebuff and UnitBuff; the duration is false when nobody knows it.
local function LoggedAura(entry, auraType, index)
    for _, aura in ipairs(entry.list) do
        if aura.type == auraType then
            index = index - 1
            if index == 0 then
                return aura.name, "", aura.icon, aura.count, nil, aura.duration, aura.expiration, aura.mine and "player" or nil, nil, nil, aura.spellID
            end
        end
    end
end

-- unit: a token, or what the log knows.
local function ReadAura(unit, auraType, index)
    if type(unit) == "table" then return LoggedAura(unit, auraType, index) end
    return (auraType == "HARMFUL" and UnitDebuff or UnitBuff)(unit, index)
end

local function AddAuraRecord(records, pool, frame, unit, db, auraType, index)
    local name, _, icon, count, debuffType, duration, expiration, caster, _, _, spellID = ReadAura(unit, auraType, index)
    if not name then return false end
    if type(unit) == "string" then LearnDuration(unit, spellID, duration) end
    local unknown = duration == false

    if BP:IsEnemyAuraBlacklisted(db, spellID, name) then return true end
    duration = tonumber(duration) or 0
    expiration = tonumber(expiration) or 0
    if db.hidePermanent ~= false and duration == 0 and not unknown then return true end

    local mine = caster == "player"
    local priorityEntry = BP.AuraRules[spellID]

    if priorityEntry and (priorityEntry.group == "blacklist" or priorityEntry.group == "hidden") then return true end
    if priorityEntry and priorityEntry.onlyMine == true and not mine then return true end

    -- Only personal, unassigned auras can fall through to the bottom row.
    if not priorityEntry and (not mine or (db.manager and db.manager.autoMine == false)) then return true end

    local record = AcquireAuraRecord(records, pool)
    record.name = name
    record.spellID = spellID
    record.type = auraType
    record.icon = icon
    record.count = tonumber(count) or 0
    record.debuffType = debuffType
    record.duration = duration
    record.expiration = expiration
    record.mine = mine
    record.index = index
    record.group = priorityEntry and priorityEntry.group or "bottom"
    record.priority = priorityEntry and (priorityEntry.priority or 100) or 200
    record.highlight = priorityEntry and priorityEntry.highlight or nil
    record.effect = priorityEntry and priorityEntry.effect or (not priorityEntry and db.manager and db.manager.autoEffect)

    return true
end

local function ScanAuras(frame, unit, db, records, pool, harmfulOnly)
    RecycleAuraRecords(records, pool)

    local index = 1
    while AddAuraRecord(records, pool, frame, unit, db, "HARMFUL", index) do
        index = index + 1
    end
    if harmfulOnly then return end

    index = 1
    while AddAuraRecord(records, pool, frame, unit, db, "HELPFUL", index) do
        index = index + 1
    end
end

local function AddFriendlyAuraRecord(records, pool, frame, unit, db, auraType, index)
    local name, _, icon, count, debuffType, duration, expiration, caster, _, _, spellID = ReadAura(unit, auraType, index)
    if not name then return false end
    if type(unit) == "string" then LearnDuration(unit, spellID, duration) end
    local unknown = duration == false

    if BP:IsFriendlyAuraBlacklisted(db, spellID, name) then return true end
    if not IsFriendlyAuraWhitelisted(db, name, spellID) then return true end
    duration = tonumber(duration) or 0
    expiration = tonumber(expiration) or 0
    if db.hidePermanent ~= false and duration == 0 and not unknown then return true end

    local record = AcquireAuraRecord(records, pool)
    record.name = name
    record.spellID = spellID
    record.type = auraType
    record.icon = icon
    record.count = tonumber(count) or 0
    record.debuffType = debuffType
    record.duration = duration
    record.expiration = expiration
    record.mine = caster == "player"
    record.index = index
    local rule = BP:GetFriendlyAuraRule(db, spellID, name)
    record.priority = rule and rule.priority or 9
    record.effect = rule and rule.effect or nil

    return true
end

local function ScanFriendlyAuras(frame, unit, db, records, pool)
    RecycleAuraRecords(records, pool)

    local index = 1
    while AddFriendlyAuraRecord(records, pool, frame, unit, db, "HARMFUL", index) do
        index = index + 1
    end

    index = 1
    while AddFriendlyAuraRecord(records, pool, frame, unit, db, "HELPFUL", index) do
        index = index + 1
    end
end

local function SetIconText(region, text)
    if region._bpText == text then return end
    region._bpText = text
    region:SetText(text)
end

local function ConfigureIcon(icon, db)
    if icon._bpAuraConfigured then return end
    icon._bpAuraConfigured = true

    icon.Icon:SetAllPoints(icon)
    icon.Icon:SetTexCoord(unpack(BP.TexCoords))
    icon.Icon:SetVertexColor(1, 1, 1, 1)

    icon.Swipe:SetAllPoints(icon)
    icon.Swipe:SetTexture(swipePath)
    icon.Swipe:SetVertexColor(0, 0, 0, 1)
    icon.Swipe:Hide()

    BP:CreateBorder(icon)

    icon.Duration:SetPoint("TOP", icon, "BOTTOM", 0, -1)
    icon.Duration:SetTextColor(1, 1, 1, 1)

    icon.Count:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", -1, 1)
    icon.Count:SetTextColor(0.20, 0.95, 0.70, 1)

    icon:EnableMouse(false)
end

local function ResetIconVisuals(icon)
    if not icon then return end
    if BP.HideAuraGlow then BP:HideAuraGlow(icon) end
    icon.Icon:SetVertexColor(1, 1, 1, 1)
    if icon.Swipe then icon.Swipe:Hide() end

    local border = BP.media and BP.media.bordercolor or {0, 0, 0, 1}
    BP:SetBorderColor(icon, border[1] or 0, border[2] or 0, border[3] or 0, border[4] or 1)
    if icon.customOutline then icon.customOutline:Hide() end
end

local function AuraOption(db, slot, key)
    if slot and slot[key]~=nil then return slot[key]~=false end
    return db[key]~=false
end

local function UpdateAuraSwipe(icon, remaining, db)
    if not icon or not icon.Swipe then return end

    if not db or not AuraOption(db,icon._bpAuraSlot,"showSwipe") or not icon.duration or icon.duration <= 0 or not remaining or remaining <= 0 then
        icon.Swipe:Hide()
        return
    end

    local progress = remaining / math.max(icon.duration, 0.001)
    if progress < 0 then progress = 0 elseif progress > 1 then progress = 1 end

    -- 8x8 swipe spritesheet. Higher remaining time uses later frames;
    -- horizontal coords are flipped so the sweep matches the bundled texture.
    if db.swipeDirection == "REVERSE" then progress = 1 - progress end
    local frameIndex = math.floor(progress * 63)
    if icon._bpSwipeIndex ~= frameIndex then
        local row = math.floor(frameIndex / 8)
        local col = frameIndex - row * 8
        icon.Swipe:SetTexCoord((col + 1) / 8, col / 8, row / 8, (row + 1) / 8)
        icon._bpSwipeIndex = frameIndex
    end
    local alpha = tonumber(db.swipeAlpha) or 0.55
    if icon._bpSwipeAlpha ~= alpha then
        icon.Swipe:SetAlpha(alpha)
        icon._bpSwipeAlpha = alpha
    end
    icon.Swipe:Show()
end

local function IconOnUpdate(self, elapsed)
    if not self.expiration or self.expiration <= 0 then return end
    self.elapsed = (self.elapsed or 0) + elapsed
    if self.elapsed < 0.07 then return end
    self.elapsed = 0

    local remaining = self.expiration - GetTime()
    if remaining <= 0 then
        self:Hide()
        local container = self:GetParent()
        if container and container.Owner then
            NP:Update_Auras(container.Owner, "expired")
        end
        return
    end

    local db = self._bpAuraDB or NP.db and NP.db.auras or {}
    UpdateAuraSwipe(self, remaining, db)

    if AuraOption(db,self._bpAuraSlot,"showDuration") and self.Duration then
        SetIconText(self.Duration, FormatTime(remaining, db.showDecimals ~= false))
        if db.colorTransition ~= false then
            self.Duration:SetTextColor(TimeColor(remaining))
        end
    end
end

local function ConstructIcon(parent)
    local icon = CreateFrame("Frame", nil, parent)
    icon.Icon = icon:CreateTexture(nil, "ARTWORK")
    icon.Swipe = icon:CreateTexture(nil, "OVERLAY")
    -- Keep duration legible when it overlaps the stack count.
    icon.Count = icon:CreateFontString(nil, "ARTWORK")
    icon.Duration = icon:CreateFontString(nil, "OVERLAY")

    -- On 3.3.5a even clearing text requires a font.
    BP:FontTemplate(icon.Duration, nil, 10, "OUTLINE")
    BP:FontTemplate(icon.Count, nil, 10, "OUTLINE")
    icon._bpDurationFontKey = "10|OUTLINE"
    icon._bpStackFontKey = "10|OUTLINE"

    if icon.Count.SetDrawLayer then icon.Count:SetDrawLayer("ARTWORK", 7) end
    if icon.Duration.SetDrawLayer then icon.Duration:SetDrawLayer("OVERLAY", 7) end

    if icon.Swipe.SetDrawLayer then icon.Swipe:SetDrawLayer("OVERLAY", 1) end

    icon:SetScript("OnUpdate", IconOnUpdate)
    icon:SetScript("OnHide", function(self)
        if BP.HideAuraGlow then BP:HideAuraGlow(self) end
        self.expiration = nil
        self.duration = nil
        self.elapsed = nil
        SetIconText(self.Duration, "")
        SetIconText(self.Count, "")
        self._bpAuraDB = nil
        self._bpAuraSlot = nil
        if self.Swipe then self.Swipe:Hide() end
    end)
    icon:Hide()
    return icon
end

function NP:Construct_Auras(frame)
    local auras = CreateFrame("Frame", nil, frame)
    auras.Owner = frame
    auras.priorityRightIcons = {}
    auras.priorityBottomIcons = {}
    auras.friendlyIcons = {}
    auras.records = {}
    auras.recordPool = {}
    auras.priorityRightRecords = {}
    auras.priorityCenterRecords = {}
    auras.priorityLeftRecords = {}
    auras.priorityCenterIcons = {}
    auras.priorityLeftIcons = {}
    auras.priorityOther = {}
    auras:SetWidth(1)
    auras:SetHeight(1)
    auras:Hide()
    return auras
end

function NP:Configure_Auras(frame)
    if frame and frame.isTotemPlate then return end
    if not frame or not frame.Auras then return end

    local _, _, enabled = GetAuraSettings(self.db, frame.UnitType, self:GetMinion(frame))
    if not enabled then
        frame.Auras:Hide()
        return
    end

    local auras = frame.Auras
    local parent = frame.Health or frame
    local baseLevel = (parent.GetFrameLevel and parent:GetFrameLevel()) or frame:GetFrameLevel() or 1
    local auraLevel = baseLevel + 24
    if frame.UnitType == "FRIENDLY_PLAYER" or frame.UnitType == "FRIENDLY_PET" then
        auraLevel = baseLevel + 90
    end

    if auras._bpAnchor ~= "PRIORITY"
        or auras._bpParent ~= parent
        or auras._bpLevel ~= auraLevel then
        auras:SetParent(frame)
        auras:ClearAllPoints()
        auras:SetPoint("CENTER", parent, "CENTER", 0, 0)
        if auras.SetFrameLevel then auras:SetFrameLevel(auraLevel) end
        auras._bpAnchor = "PRIORITY"
        auras._bpParent = parent
        auras._bpLevel = auraLevel
    end
end

function NP:GetAuraUnit(frame)
    if not frame or not frame.UnitType then return nil end

    -- 3.3.5 recycles nameplate frames, so visible name alone is not enough.
    -- No trusted token means no aura. Missing an aura is safer than showing it on the wrong plate.
    local unit = frame.unit
    if unit and UnitExists(unit) then
        if unit == "target" then
            local targetType = self.GetUnitTypeFromUnit and self:GetUnitTypeFromUnit("target") or nil
            if IsNPCUnitType(targetType) or IsNPCUnitType(frame.UnitType) then
                if self.IsNativeTargetNPCPlate and self:IsNativeTargetNPCPlate(frame) then return unit end
                return nil
            end
            if self:IsUnitPlate(frame, unit) then return unit end
            return nil
        elseif unit == "mouseover" then
            if self:IsUnitPlate(frame, unit) then return unit end
            return nil
        end
        return unit
    end

    unit = frame.castbarUnit
    if unit and UnitExists(unit) then
        return unit
    end

    -- Do not bind target or mouseover from here.
    -- Aura rendering only consumes tokens the resolver has already trusted.
    return nil
end

local function HidePriorityAuraIcons(auras)
    for _, icon in ipairs(auras.priorityCenterIcons) do icon:Hide() end
    for _, icon in ipairs(auras.priorityLeftIcons) do icon:Hide() end
    for i = 1, #auras.priorityRightIcons do
        auras.priorityRightIcons[i]:Hide()
    end
    for i = 1, #auras.priorityBottomIcons do
        auras.priorityBottomIcons[i]:Hide()
    end
end

local function HideFriendlyAuraIcons(auras)
    for i = 1, #auras.friendlyIcons do
        auras.friendlyIcons[i]:Hide()
    end
end

function NP:Clear_Auras(frame)
    local auras = frame and frame.Auras
    if not auras then return end

    HidePriorityAuraIcons(auras)
    HideFriendlyAuraIcons(auras)
    if auras.records then RecycleAuraRecords(auras.records, auras.recordPool) end
    if auras.priorityRightRecords then ClearTable(auras.priorityRightRecords) end
    ClearTable(auras.priorityCenterRecords)
    ClearTable(auras.priorityLeftRecords)
    if auras.priorityOther then ClearTable(auras.priorityOther) end
    auras._bpAuraUnit = nil
    auras._bpAuraUnitType = nil
    auras._bpTestMode = nil
    auras._bpTestEnd = nil
    auras._bpFriendlyTestMode = nil
    auras._bpFriendlyTestEnd = nil
    auras:Hide()
end

local function AddTestAuraRecord(records, pool, spellID, icon, auraType, priorityType, priority, highlight, duration, count)
    local now = GetTime()
    local record = AcquireAuraRecord(records, pool)
    record.name = GetSpellInfo and GetSpellInfo(spellID) or ("Test " .. tostring(spellID))
    record.spellID = spellID
    record.icon = icon
    record.count = count or 0
    record.debuffType = nil
    record.duration = duration or 30
    record.expiration = now + (duration or 30)
    record.caster = "player"
    record.mine = true
    record.type = auraType or "HARMFUL"
    record.priorityType = priorityType
    record.priority = priority or 1
    record.highlight = highlight
    record.index = spellID or 0
end

local function BuildAuraTestRecords(auras)
    local records = auras and auras.records
    if not records then return end
    RecycleAuraRecords(records, auras.recordPool)

    -- Test records cover each enemy aura area: center, left lockout,
    -- right priority icons, and the bottom row.
    AddTestAuraRecord(records, auras.recordPool, 33786, [[Interface\Icons\Spell_Nature_EarthBind]], "HARMFUL", "cc", 1, 3, 30, 0) -- Cyclone-style center
    local _, _, pummelIcon = GetSpellInfo and GetSpellInfo(6552)
    AddTestAuraRecord(records, auras.recordPool, 6552, pummelIcon or [[Interface\Icons\INV_Gauntlets_04]], "HARMFUL", "lockout", 1, 3, 4, 0) -- Pummel-style left lockout
    AddTestAuraRecord(records, auras.recordPool, 48707, [[Interface\Icons\Spell_Shadow_AntiMagicShell]], "HELPFUL", "immunities", 1, 1, 30, 1) -- AMS-style right
    AddTestAuraRecord(records, auras.recordPool, 642, [[Interface\Icons\spell_holy_divineintervention]], "HELPFUL", "immunities", 2, nil, 30, 1) -- Divine Shield-style second right icon
    AddTestAuraRecord(records, auras.recordPool, 47486, [[Interface\Icons\Ability_Warrior_SavageBlow]], "HARMFUL", "other", 1, 4, 30, 0) -- Mortal Strike-style bottom
    AddTestAuraRecord(records, auras.recordPool, 772, [[Interface\Icons\Ability_Gouge]], "HARMFUL", "other", 2, nil, 30, 0) -- Rend-style bottom
    AddTestAuraRecord(records, auras.recordPool, 1715, [[Interface\Icons\Ability_ShockWave]], "HARMFUL", "other", 3, nil, 30, 0) -- Hamstring-style bottom
end

local function BuildFriendlyAuraTestRecords(auras)
    local records = auras and auras.records
    if not records then return end
    RecycleAuraRecords(records, auras.recordPool)

    -- Friendly preview uses the real single-row renderer.
    -- Skip the whitelist for test mode so a fresh profile still has a visible preview.
    AddTestAuraRecord(records, auras.recordPool, 53563, [[Interface\Icons\Ability_Paladin_BeaconofLight]], "HELPFUL", "friendly", 1, nil, 30, 0)
    AddTestAuraRecord(records, auras.recordPool, 48066, [[Interface\Icons\Spell_Holy_PowerWordShield]], "HELPFUL", "friendly", 2, nil, 18, 0)
    AddTestAuraRecord(records, auras.recordPool, 774, [[Interface\Icons\Spell_Nature_Rejuvenation]], "HELPFUL", "friendly", 3, nil, 12, 0)
    AddTestAuraRecord(records, auras.recordPool, 6788, [[Interface\Icons\Spell_Holy_AshesToAshes]], "HARMFUL", "friendly", 4, nil, 8, 0)
end


function NP:RegisterInterruptLockout(destGUID, destName, spellID, spellName)
    local duration = INTERRUPT_LOCKOUT_DURATIONS[tonumber(spellID)]
    if not duration or duration <= 0 then return end

    local now = GetTime()
    local info = {
        time = now,
        duration = duration,
        expiration = now + duration,
        spellID = tonumber(spellID),
        spellName = spellName,
        destGUID = destGUID,
        destName = destName,
    }

    self.AuraLockouts = self.AuraLockouts or {}
    self.AuraLockoutsByName = self.AuraLockoutsByName or {}

    local guidKey = NormalizeGUID(destGUID)
    local nameKey = NormalizeName(destName)
    if guidKey then self.AuraLockouts[guidKey] = info end
    if nameKey then self.AuraLockoutsByName[nameKey] = info end

    for frame in pairs(self.VisiblePlates or {}) do
        local unit = frame and (frame.unit or frame.castbarUnit)
        local unitGUID = unit and UnitExists(unit) and UnitGUID(unit) or nil
        local unitName = unit and UnitExists(unit) and UnitName(unit) or nil
        local frameGUID = NormalizeGUID(unitGUID or frame.guid)
        local frameName = NormalizeName(unitName or frame.UnitName)

        if (guidKey and frameGUID == guidKey) or (not guidKey and nameKey and frameName == nameKey) then
            self:Update_Auras(frame, "interrupt-lockout", unit)
        end
    end
end

function NP:GetActiveInterruptLockout(unit)
    if not self.AuraLockouts or not unit or not UnitExists(unit) then return nil end
    local info = self:FindInterruptRecord(self.AuraLockouts, self.AuraLockoutsByName, UnitGUID(unit), UnitName(unit))
    if info and info.expiration <= GetTime() then
        self:ForgetInterruptRecord(self.AuraLockouts, self.AuraLockoutsByName, info)
        return nil
    end
    return info
end

function NP:ClearInterruptLockout(unit)
    if not self.AuraLockouts or not unit or not UnitExists(unit) then return false end
    local info = self:FindInterruptRecord(self.AuraLockouts, self.AuraLockoutsByName, UnitGUID(unit), UnitName(unit))
    if not info then return false end
    self:ForgetInterruptRecord(self.AuraLockouts, self.AuraLockoutsByName, info)
    return true
end

local function AddLockoutRecord(records, pool, info)
    if not info then return false end
    local name, _, icon = GetSpellInfo(info.spellID)
    local record = AcquireAuraRecord(records, pool)
    record.name = name or info.spellName or "Interrupt"
    record.spellID = info.spellID
    record.icon = icon or [[Interface\Icons\INV_Misc_QuestionMark]]
    record.count = 0
    record.debuffType = nil
    record.duration = info.duration
    record.expiration = info.expiration
    record.caster = nil
    record.mine = false
    record.type = "HARMFUL"
    record.priorityType = "lockout"
    record.group = "left"
    record.priority = 1
    record.highlight = 3
    record.index = info.spellID or 0
    record.syntheticLockout = true
    return true
end

local function GetPrioritySlotDB(db, key)
    local priority = db and db.priority or {}
    local slot = priority[key] or {}
    return slot
end

local function SortPriorityAuras(a, b)
    if (a.syntheticLockout==true) ~= (b.syntheticLockout==true) then return a.syntheticLockout==true end
    if (a.priority or 100) ~= (b.priority or 100) then return (a.priority or 100) < (b.priority or 100) end
    local ae = a.expiration and a.expiration > 0 and a.expiration or 5000000
    local be = b.expiration and b.expiration > 0 and b.expiration or 5000000
    if ae ~= be then return ae < be end
    return (a.index or 0) < (b.index or 0)
end

local function SelectPriorityAuras(records, auras)
    local center, left, right, bottom = auras.priorityCenterRecords, auras.priorityLeftRecords, auras.priorityRightRecords, auras.priorityOther
    ClearTable(center); ClearTable(left); ClearTable(right); ClearTable(bottom)
    for i = 1, #records do
        local record = records[i]
        local group = record.group
        if not group then -- Existing test records are synthetic.
            local rule = BP.AuraRules and BP.AuraRules[record.spellID]
            if record.priorityType == "lockout" then group="left"; record.priority=1
            elseif rule then group=rule.group; record.priority=rule.priority; record.highlight=rule.highlight; record.effect=rule.effect
            else group="bottom" end
        end
        local list = group=="center" and center or group=="left" and left or group=="right" and right or group=="bottom" and bottom
        if list then list[#list+1]=record end
    end
    if #center > 1 then table.sort(center,SortPriorityAuras) end
    if #left > 1 then table.sort(left,SortPriorityAuras) end
    if #right > 1 then table.sort(right,SortPriorityAuras) end
    if #bottom > 1 then table.sort(bottom,SortPriorityAuras) end
    return center,left,right,bottom
end

local function ApplyIconFont(icon, objectKey, cacheKey, size, flags)
    size = tonumber(size) or 10
    flags = flags or "OUTLINE"
    local key = tostring(size) .. "|" .. flags
    if icon[cacheKey] ~= key then
        BP:FontTemplate(icon[objectKey], nil, size, flags)
        icon[cacheKey] = key
    end
end

local function ConfigurePriorityText(icon, slotDB, db)
    ApplyIconFont(icon, "Duration", "_bpDurationFontKey", slotDB.durationSize or db.durationSize or 10, "OUTLINE")
    ApplyIconFont(icon, "Count", "_bpStackFontKey", slotDB.stackSize or db.stackSize or 10, "OUTLINE")
    icon.Duration:ClearAllPoints()
    icon.Duration:SetPoint(slotDB.textAnchor or "CENTER", icon, slotDB.textAnchor or "CENTER", tonumber(slotDB.textX) or 0, tonumber(slotDB.textY) or 0)
    icon.Duration:SetTextColor(1, 1, 1, 1)
    icon.Count:ClearAllPoints()
    icon.Count:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", -1, 1)
end

local function ApplyRecordToIcon(icon, record, db, size, slotDB)
    ConfigureIcon(icon, db)
    ResetIconVisuals(icon)
    icon:SetWidth(size)
    icon:SetHeight(size)
    icon.Icon:SetTexture(record.icon)

    ConfigurePriorityText(icon, slotDB, db)

    local time, count = "", ""
    icon.type = record.type
    icon.duration = record.duration
    icon.expiration = record.expiration
    icon.elapsed = 1
    icon._bpAuraDB = db
    icon._bpAuraSlot = slotDB

    if AuraOption(db,slotDB,"showDuration") and record.expiration and record.expiration > 0 then
        local remaining = record.expiration - GetTime()
        if remaining > 0 then
            time = FormatTime(remaining, db.showDecimals ~= false)
            if db.colorTransition ~= false then icon.Duration:SetTextColor(TimeColor(remaining)) end
        end
    end
    if AuraOption(db,slotDB,"showStacks") and record.count and record.count > 1 then
        count = tostring(record.count)
    end
    SetIconText(icon.Duration, time)
    SetIconText(icon.Count, count)

    if record.expiration and record.expiration > 0 and record.duration and record.duration > 0 then
        UpdateAuraSwipe(icon, record.expiration - GetTime(), db)
    elseif icon.Swipe then
        icon.Swipe:Hide()
    end
end

local function ApplyPriorityHighlight(icon, highlight, db, effect)
    if effect then
        local c = effect.color or {1,1,1}
        local size = math.max(.1,math.min(2.5,tonumber(effect.size) or 1))
        if effect.kind=="glow" then
            BP:ShowAuraGlow(icon, 1, c, size)
        elseif effect.kind=="outline" then
            if not icon.customOutline then
                icon.customOutline=CreateFrame("Frame",nil,icon)
                icon.customOutline:SetFrameLevel(icon:GetFrameLevel()+1)
            end
            local f=icon.customOutline
            if f._size~=size then
                f._size=size
                f:ClearAllPoints(); f:SetPoint("TOPLEFT",icon,"TOPLEFT",-size,size); f:SetPoint("BOTTOMRIGHT",icon,"BOTTOMRIGHT",size,-size)
                f:SetBackdrop({edgeFile=[[Interface\Buttons\WHITE8x8]],edgeSize=size})
            end
            f:SetBackdropBorderColor(c[1],c[2],c[3],c[4] or 1); f:Show()
        end
        return
    end
    if not highlight then return end

    if (highlight == 1 or highlight == 2) and db.priority and db.priority.useGlow ~= false and BP.ShowAuraGlow then
        BP:ShowAuraGlow(icon, highlight)
        return
    end

    local color
    if highlight == 1 then
        color = {1, 0.90, 0.35, 1}
    elseif highlight == 2 or highlight == 4 then
        color = {0.70, 0.20, 1, 1}
    elseif highlight == 3 then
        color = {1, 0.60, 0, 1}
    elseif highlight == 5 then
        color = {0, 0.35, 1, 1}
    end
    if color then BP:SetBorderColor(icon, color[1], color[2], color[3], color[4]) end
end

local function RenderGroup(auras, parent, records, db, key, icons, places)
    local slot=GetPrioritySlotDB(db,key)
    local maxIcons=math.max(1,math.min(10,math.floor(tonumber(slot.maxIcons) or (key=="bottom" and 6 or key=="right" and 2 or 1))))
    local place=places and places[key] or slot
    local shown=place.enable~=false and math.min(#records,maxIcons) or 0
    local size,spacing=tonumber(place.size) or 20,tonumber(slot.spacing) or 2
    local x,y=tonumber(place.xOffset) or 0,tonumber(place.yOffset) or 0
    local growth=slot.growth or (key=="left" and "LEFT" or key=="right" and "RIGHT" or "CENTER")
    local anchor=key=="left" and "RIGHT" or key=="right" and "LEFT" or "CENTER"
    local relative=key=="left" and "LEFT" or key=="right" and "RIGHT" or "TOP"
    for i=1,shown do
        local icon=icons[i]
        if not icon then icon=ConstructIcon(auras); icons[i]=icon end
        local record=records[i]
        ApplyRecordToIcon(icon,record,db,size,slot)
        ApplyPriorityHighlight(icon,record.highlight,db,record.effect)
        local dx,dy=0,0
        local step=(i-1)*(size+spacing)
        if growth=="LEFT" then dx=-step elseif growth=="RIGHT" then dx=step
        elseif growth=="UP" then dy=step elseif growth=="DOWN" then dy=-step
        else dx=(i-(shown+1)/2)*(size+spacing) end
        icon:ClearAllPoints(); icon:SetPoint(anchor,parent,relative,x+dx,y+dy); icon:Show()
    end
    for i=shown+1,#icons do icons[i]:Hide() end
    return shown
end

local function SortFriendlyAuras(a, b)
    local ap,bp = a.priority or 9,b.priority or 9
    if ap ~= bp then return ap < bp end
    local ae = a.expiration and a.expiration > 0 and a.expiration or 5000000
    local be = b.expiration and b.expiration > 0 and b.expiration or 5000000
    if ae ~= be then return ae < be end
    return (a.index or 0) < (b.index or 0)
end

local function RenderFriendlyRow(auras, parent, records, db)
    local row = db and db.row or {}
    if row.enable == false then
        HideFriendlyAuraIcons(auras)
        return 0
    end

    if #records > 1 then table.sort(records, SortFriendlyAuras) end

    local maxIcons = tonumber(row.maxIcons) or 6
    local size = tonumber(row.size) or 30
    local spacing = tonumber(row.spacing) or 2
    local shown = math.min(#records, maxIcons)
    local growth = row.growth or "CENTER"

    for i = 1, shown do
        local icon = auras.friendlyIcons[i]
        if not icon then
            icon = ConstructIcon(auras)
            auras.friendlyIcons[i] = icon
        end

        ApplyRecordToIcon(icon, records[i], db, size, row)
        ApplyPriorityHighlight(icon, nil, db, records[i].effect)
        local dx,dy = 0,0
        local step = (i-1)*(size+spacing)
        if growth=="LEFT" then dx=-step elseif growth=="RIGHT" then dx=step
        elseif growth=="UP" then dy=step elseif growth=="DOWN" then dy=-step
        else dx=(i-(shown+1)/2)*(size+spacing) end
        icon:ClearAllPoints()
        icon:SetPoint("CENTER", parent, "TOP", dx + (tonumber(row.xOffset) or 0), dy + (tonumber(row.yOffset) or 18))
        icon:Show()
    end

    for i = shown + 1, #auras.friendlyIcons do
        auras.friendlyIcons[i]:Hide()
    end

    return shown
end

function NP:Update_Auras_Friendly(frame, records, db, unitDB, unit)
    local auras = frame.Auras
    HidePriorityAuraIcons(auras)

    local parent = frame.Health or frame
    local shown = RenderFriendlyRow(auras, parent, records, db)
    if shown == 0 then
        self:Clear_Auras(frame)
        return
    end

    auras:SetWidth(1)
    auras:SetHeight(1)
    auras._bpAuraUnit = unit
    auras._bpAuraUnitType = frame.UnitType
    auras:Show()
end

function NP:Update_Auras_Priority(frame, records, db, unitDB, unit)
    local auras = frame.Auras
    HideFriendlyAuraIcons(auras)

    -- Enemy auras use the priority PvP renderer only.
    local center, left, right, other = SelectPriorityAuras(records, auras)
    local parent = frame.Health or frame
    local isPet = frame.UnitType == "ENEMY_PET" or frame.UnitType == "FRIENDLY_PET" or self:GetMinion(frame)
    local places = isPet and db.petPlaces or IsNPCUnitType(frame.UnitType) and db.npcPlaces or nil
    local shown = 0
    shown = shown + RenderGroup(auras,parent,center,db,"center",auras.priorityCenterIcons,places)
    shown = shown + RenderGroup(auras,parent,left,db,"left",auras.priorityLeftIcons,places)
    shown = shown + RenderGroup(auras,parent,right,db,"right",auras.priorityRightIcons,places)
    shown = shown + RenderGroup(auras,parent,other,db,"bottom",auras.priorityBottomIcons,places)

    if shown == 0 then
        self:Clear_Auras(frame)
        return
    end

    auras:SetWidth(1)
    auras:SetHeight(1)
    auras._bpAuraUnit = unit
    auras._bpAuraUnitType = frame.UnitType
    auras:Show()
end

-- Crowd control on a friendly player: one icon, in a place of its own or over the class icon. It has its own
-- frame because it does not depend on the row of chosen spells.
local ccRecords, ccPool, ccCount = {}, {}, 0

function NP:FindFriendlyCC(frame)
    local source = self:GetAuraUnit(frame) or self:GetLoggedAuras(frame)
    if not source then return nil end
    ScanAuras(frame, source, self.db.auras, ccRecords, ccPool, true)   -- a raider has thirty buffs
    local best
    for _, record in ipairs(ccRecords) do
        if record.group == "center" and (not best or SortPriorityAuras(record, best)) then best = record end
    end
    return best
end

function NP:Update_FriendlyCC(frame)
    local cc = frame.CrowdControl
    local on = self.db.friendlyAuras.cc.enable and frame.UnitType == "FRIENDLY_PLAYER"
    local record = on and self:FindFriendlyCC(frame)
    if not record then
        if cc then cc.icon:Hide(); cc.active = nil end
        return
    end
    if not cc then
        cc = CreateFrame("Frame", nil, frame)
        cc:SetAllPoints(frame)
        cc.Owner = frame
        cc.icon = ConstructIcon(cc)
        ccCount = ccCount + 1
        local name = "BetterPlatesCrowdControl" .. ccCount   -- SetPortraitToTexture asks for a name
        cc.round = cc.icon:CreateTexture(name, "ARTWORK")
        cc.round:SetAllPoints(cc.icon)
        cc.roundName = name
        frame.CrowdControl = cc
    end
    local db = self.db.auras
    ApplyRecordToIcon(cc.icon, record, db, self.db.friendlyAuras.cc.size, db.priority.center)
    ApplyPriorityHighlight(cc.icon, record.highlight, db, record.effect)
    cc.texture, cc.active, cc.place = record.icon, true, nil
    cc.icon:Show()
    self:Place_FriendlyCC(frame)
end

-- Runs with the class icon too: it may come and go while the crowd control lasts.
function NP:Place_FriendlyCC(frame)
    local cc = frame.CrowdControl
    if not cc or not cc.active then return end
    local db, class, icon = self.db.friendlyAuras.cc, frame.ClassIcon, cc.icon
    local place = db.inClassIcon and class:IsShown() and class._bpStyle or not self:IsNameOnly(frame) and "OWN" or "NONE"
    if cc.place == place then return end
    cc.place = place
    cc:SetAlpha(place == "NONE" and 0 or 1)   -- hidden it would lose its time
    if place == "NONE" then return end

    local round = place == "CIRCLE" and pcall(SetPortraitToTexture, cc.roundName, cc.texture)
    icon:ClearAllPoints()
    if place == "OWN" then
        icon:SetWidth(db.size)
        icon:SetHeight(db.size)
        icon:SetPoint("CENTER", frame.Health, "TOP", db.xOffset, db.yOffset)
    else
        local inset = place == "CIRCLE" and class:GetWidth() * 0.08 or 0   -- the ring stays in sight
        icon:SetPoint("TOPLEFT", class, "TOPLEFT", inset, -inset)
        icon:SetPoint("BOTTOMRIGHT", class, "BOTTOMRIGHT", -inset, inset)
    end
    icon:SetFrameLevel(class:GetFrameLevel() + 5)
    self.SetIconBorder(icon, not round)
    local slot = self.db.auras.priority.center
    if round then
        ResetIconVisuals(icon)   -- outline, glow and swipe are square
        slot = {showSwipe = false, showDuration = slot.showDuration}
        cc.round:Show()
        icon.Icon:Hide()
    else
        cc.round:Hide()
        icon.Icon:Show()
    end
    icon._bpAuraSlot = slot
end

function NP:Update_Auras(frame, reason, eventUnit)
    if frame and frame.isTotemPlate then return end
    if not frame or not frame.Auras then return end
    if frame.previewAuras then frame.previewAuras:Update_Auras(frame) return end
    self:Update_FriendlyCC(frame)
    if self:IsNameOnly(frame) then self:Clear_Auras(frame) return end

    if self.AuraTestEnabled and self.AuraTestFrame == frame then
        self:UpdateAuraTest()
        return
    end
    if self.FriendlyAuraTestEnabled and self.FriendlyAuraTestFrame == frame then
        self:UpdateFriendlyAuraTest()
        return
    end

    local isFriendlyAuraPlate = frame.UnitType == "FRIENDLY_PLAYER"
    local db, unitDB, enabled = GetAuraSettings(self.db, frame.UnitType, self:GetMinion(frame))
    if not enabled then
        self:Clear_Auras(frame)
        return
    end

    local unit = self:GetAuraUnit(frame)
    -- A mob is only asked as the target; under the mouse it keeps what the log knows.
    if unit ~= "target" and IsNPCUnitType(frame.UnitType) then unit = nil end
    local source = unit or self:GetLoggedAuras(frame)
    local allowed
    if unit then
        allowed = isFriendlyAuraPlate and FriendlyAuraAllowed(frame, unit, unitDB, db) or AuraAllowed(frame, unit, unitDB, db)
    else
        allowed = source and (isFriendlyAuraPlate or not db.showOnlyInCombat or UnitAffectingCombat("player"))
    end
    if not allowed then
        self:Clear_Auras(frame)
        return
    end

    if unit and eventUnit and UnitExists(eventUnit) and not UnitIsUnit(unit, eventUnit) then
        return
    end

    local auras = frame.Auras
    if auras._bpAuraUnit and not (unit and UnitIsUnit(auras._bpAuraUnit, unit)) then
        self:Clear_Auras(frame)
    end
    if auras._bpAuraUnitType and auras._bpAuraUnitType ~= frame.UnitType then
        self:Clear_Auras(frame)
    end

    self:Configure_Auras(frame)
    if isFriendlyAuraPlate then
        ScanFriendlyAuras(frame, source, db, auras.records, auras.recordPool)
        local lockout = self:GetActiveInterruptLockout(unit)
        if lockout then
            local name = GetSpellInfo(lockout.spellID) or lockout.spellName
            if IsFriendlyAuraWhitelisted(db, name, lockout.spellID)
                and not BP:IsFriendlyAuraBlacklisted(db, lockout.spellID, name) then
                for i = #auras.records, 1, -1 do
                    if auras.records[i].spellID == lockout.spellID then
                        local old = table.remove(auras.records, i)
                        ClearTable(old)
                        auras.recordPool[#auras.recordPool + 1] = old
                    end
                end
                AddLockoutRecord(auras.records, auras.recordPool, lockout)
                local record = auras.records[#auras.records]
                local rule = BP:GetFriendlyAuraRule(db, record.spellID, record.name)
                record.priority = rule and rule.priority or 9
                record.effect = rule and rule.effect or nil
            end
        end
    else
        ScanAuras(frame, source, db, auras.records, auras.recordPool)
        AddLockoutRecord(auras.records, auras.recordPool, self:GetActiveInterruptLockout(unit))
    end

    local records = auras.records
    if #records == 0 then
        self:Clear_Auras(frame)
        return
    end

    if isFriendlyAuraPlate then
        self:Update_Auras_Friendly(frame, records, db, unitDB, unit)
    else
        self:Update_Auras_Priority(frame, records, db, unitDB, unit)
    end
end

function NP:RenderTestAuras(frame)
    if not frame or not frame.Auras then return false end

    local db, unitDB, enabled = GetAuraSettings(self.db,
        (frame.UnitType == "FRIENDLY_PET" or frame.previewAuras and frame.UnitType == "ENEMY_NPC") and frame.UnitType or "ENEMY_PLAYER")
    if not enabled then return false end

    local auras = frame.Auras
    local parent = frame.Health or frame
    local baseLevel = (parent.GetFrameLevel and parent:GetFrameLevel()) or frame:GetFrameLevel() or 1

    -- Test mode bypasses unit-type checks so any visible plate can host the preview.
    -- This keeps layout tuning possible on dummies, neutral NPCs, or city plates.
    auras:SetParent(frame)
    auras:ClearAllPoints()
    auras:SetPoint("CENTER", parent, "CENTER", 0, 0)
    if auras.SetFrameLevel then auras:SetFrameLevel(baseLevel + 24) end

    BuildAuraTestRecords(auras)

    if #auras.records == 0 then return false end

    self:Update_Auras_Priority(frame, auras.records, db, unitDB, "betterplates-test")
    auras._bpTestMode = true
    auras._bpTestEnd = GetTime() + 30
    return true
end

function NP:StartAuraTest()
    if self.FriendlyAuraTestEnabled and self.StopFriendlyAuraTest then
        self:StopFriendlyAuraTest()
    end

    self.AuraTestEnabled = true
    self.AuraTestEnd = GetTime() + 30

    -- Run one normal scan first so the preview has a current plate to attach to.
    if self.ScanNameplates then self:ScanNameplates() end

    local preferred
    local fallback

    for frame in pairs(self.VisiblePlates) do
        if frame and frame.Auras then
            fallback = fallback or frame

            if UnitExists("target") and self.IsUnitPlate and self:IsUnitPlate(frame, "target") then
                preferred = frame
                break
            end

            if not preferred and UnitExists("mouseover") and self.IsUnitPlate and self:IsUnitPlate(frame, "mouseover") then
                preferred = frame
            end
        end
    end

    preferred = preferred or fallback

    if preferred then
        self.AuraTestFrame = preferred
        self:RenderTestAuras(preferred)
    end
end

function NP:StopAuraTest()
    self.AuraTestEnabled = nil
    self.AuraTestEnd = nil

    if self.AuraTestFrame then
        self:Clear_Auras(self.AuraTestFrame)
        self.AuraTestFrame = nil
    end

    for frame in pairs(self.VisiblePlates) do
        if frame and frame.Auras and frame.Auras._bpTestMode then
            self:Clear_Auras(frame)
        end
    end
end

function NP:UpdateAuraTest()
    if not self.AuraTestEnabled then return end

    if self.AuraTestEnd and GetTime() >= self.AuraTestEnd then
        self:StopAuraTest()
        return
    end

    local frame = self.AuraTestFrame
    if not frame or not frame.Auras then
        self:StartAuraTest()
        return
    end

    self:RenderTestAuras(frame)
end

function NP:RenderFriendlyTestAuras(frame)
    if not frame or not frame.Auras then return false end

    local db = self.db and self.db.friendlyAuras
    if not db or db.enable == false then return false end

    local auras = frame.Auras
    local parent = frame.Health or frame
    local baseLevel = (parent.GetFrameLevel and parent:GetFrameLevel()) or frame:GetFrameLevel() or 1

    -- Friendly test mode previews only the Friendly Buffs&Debuffs row.
    -- It bypasses token and whitelist checks so layout tuning works even without a trusted friendly unit.
    auras:SetParent(frame)
    auras:ClearAllPoints()
    auras:SetPoint("CENTER", parent, "CENTER", 0, 0)
    if auras.SetFrameLevel then auras:SetFrameLevel(baseLevel + 90) end

    BuildFriendlyAuraTestRecords(auras)

    if #auras.records == 0 then return false end

    local unitDB = db.units.friendlyPlayer
    self:Update_Auras_Friendly(frame, auras.records, db, unitDB, "betterplates-friendly-test")
    auras._bpFriendlyTestMode = true
    auras._bpFriendlyTestEnd = GetTime() + 30
    return true
end

function NP:StartFriendlyAuraTest()
    if self.AuraTestEnabled and self.StopAuraTest then
        self:StopAuraTest()
    end

    self.FriendlyAuraTestEnabled = true
    self.FriendlyAuraTestEnd = GetTime() + 30

    -- Run one normal scan first so the preview has a current plate to attach to.
    if self.ScanNameplates then self:ScanNameplates() end

    local preferred
    local fallback

    for frame in pairs(self.VisiblePlates) do
        if frame and frame.Auras then
            fallback = fallback or frame

            if UnitExists("target") and self.IsUnitPlate and self:IsUnitPlate(frame, "target") then
                preferred = frame
                break
            end

            if not preferred and UnitExists("mouseover") and self.IsUnitPlate and self:IsUnitPlate(frame, "mouseover") then
                preferred = frame
            end
        end
    end

    preferred = preferred or fallback

    if preferred then
        self.FriendlyAuraTestFrame = preferred
        self:RenderFriendlyTestAuras(preferred)
    end
end

function NP:StopFriendlyAuraTest()
    self.FriendlyAuraTestEnabled = nil
    self.FriendlyAuraTestEnd = nil

    if self.FriendlyAuraTestFrame then
        self:Clear_Auras(self.FriendlyAuraTestFrame)
        self.FriendlyAuraTestFrame = nil
    end

    for frame in pairs(self.VisiblePlates) do
        if frame and frame.Auras and frame.Auras._bpFriendlyTestMode then
            self:Clear_Auras(frame)
        end
    end
end

function NP:UpdateFriendlyAuraTest()
    if not self.FriendlyAuraTestEnabled then return end

    if self.FriendlyAuraTestEnd and GetTime() >= self.FriendlyAuraTestEnd then
        self:StopFriendlyAuraTest()
        return
    end

    local frame = self.FriendlyAuraTestFrame
    if not frame or not frame.Auras then
        self:StartFriendlyAuraTest()
        return
    end

    self:RenderFriendlyTestAuras(frame)
end


function NP:RefreshAurasForUnit(eventUnit)
    if not eventUnit or not UnitExists(eventUnit) then return end

    local guid = UnitGUID(eventUnit)
    for frame in pairs(self.VisiblePlates) do
        local own, cast = frame.unit, frame.castbarUnit
        local same
        if frame.isGroupUnit and frame.guid and guid then same = frame.guid == guid   -- a raid: no need to ask for each
        else same = own and UnitIsUnit(own, eventUnit) or cast and UnitIsUnit(cast, eventUnit) end
        local unit = same and self:GetAuraUnit(frame)
        if unit and UnitIsUnit(unit, eventUnit) then
            self:Update_Auras(frame, "UNIT_AURA", eventUnit)
        end
    end
end
