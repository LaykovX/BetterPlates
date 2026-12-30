local BP = _G.BetterPlates
local NP = BP:GetModule("NamePlates")

local UnitCreatureFamily = UnitCreatureFamily

local CreateFrame = CreateFrame
local GetTime = GetTime
local UnitCastingInfo = UnitCastingInfo
local UnitChannelInfo = UnitChannelInfo
local UnitExists = UnitExists
local UnitGUID = UnitGUID
local UnitName = UnitName
local UnitBuff = UnitBuff
local FAILED = FAILED or "Failed"
local INTERRUPTED = INTERRUPTED or "Interrupted"
local CANCELED = "Canceled"

local CASTBAR_TEST_DURATION = 30
local CASTBAR_TEST_CAST_TIME = 2.5
local CASTBAR_TEST_PAUSE = 0.25
local CASTBAR_TEST_SPELL = "Test Cast"
local CASTBAR_TEST_ICON = [[Interface\Icons\Spell_Nature_Lightning]]

local PROTECTED_CAST_AURAS = {
    [642] = true, -- Divine Shield
    [54748] = true, -- Burning Determination
}

local AURA_MASTERY = 31821
local CONCENTRATION_AURA = 19746

-- A cast writes its texts on every frame; the client lays a text out again even when it is the same.
local function SetText(region, text)
    if region._bpText == text then return end
    region._bpText = text
    region:SetText(text)
end

local function ResetCast(castBar)
    castBar.casting = nil
    castBar.channeling = nil
    castBar.notInterruptible = nil
    castBar.protectedCast = nil
    castBar.holdState = nil
    castBar.holdTime = 0
    castBar.spellName = nil
    castBar.value = nil
    castBar.max = nil
    castBar.startTime = nil
    castBar.endTime = nil
    castBar.delay = 0
    if castBar.StateText then
        -- Totem-only plates may never configure their unused castbar.
        if castBar.StateText._bpFontKey then SetText(castBar.StateText, "") end
        castBar.StateText:Hide()
    end
end

function NP:Clear_CastBar(frame)
    local castBar = frame.CastBar
    if castBar then
        ResetCast(castBar)
        castBar:Hide()
    end
end

local function HideNativeCastBarParts(frame)
    if not frame then return end

    BP:WipeObject(frame.oldCastBar)
    if frame.oldCastBar then
        BP:WipeObject(frame.oldCastBar.Icon)
        BP:WipeObject(frame.oldCastBar.Shield)
    end
    BP:WipeObject(frame.oldCastBarBorder)
end

-- A bar already at rest is left alone: writing its texts again on every frame is what costs in a crowd.
local function RestCastBar(frame, castBar, hidden)
    if frame.oldCastBar and frame.oldCastBar:IsShown() then HideNativeCastBarParts(frame) end
    if not hidden and castBar:IsShown() or castBar.casting or castBar.channeling or (castBar.holdTime or 0) > 0 then
        ResetCast(castBar)
        castBar:Hide()
    end
end

local function HasProtectedCastAura(unit)
    if not unit or not UnitExists(unit) then return false end

    local hasAuraMastery = false
    local hasConcentrationAura = false

    for i = 1, 40 do
        local name, _, _, _, _, _, _, _, _, _, spellID = UnitBuff(unit, i)
        if not name then break end
        if PROTECTED_CAST_AURAS[spellID] then
            return true
        elseif spellID == AURA_MASTERY then
            hasAuraMastery = true
        elseif spellID == CONCENTRATION_AURA then
            hasConcentrationAura = true
        end
    end

    return hasAuraMastery and hasConcentrationAura
end

local function FormatTime(value)
    value = tonumber(value) or 0
    if value < 0 then value = 0 end
    return string.format("%.1f", value)
end


local IMPORTANT_PET_FAMILIES = {
    Succubus = true,
    Felhunter = true,
    Felguard = true,
    Voidwalker = true,
    Imp = true,
    Doomguard = true,
    Infernal = true,
}

local WARLOCK_PETS = {SUCCUBUS = true, FELHUNTER = true, FELGUARD = true, VOIDWALKER = true, IMP = true}

local function IsPetUnitType(unitType)
    return unitType == "ENEMY_PET" or unitType == "FRIENDLY_PET"
end

local function IsImportantPetCast(frame, unit)
    local minion = NP:GetMinion(frame)
    if minion then return minion == "GARGOYLE" end
    if WARLOCK_PETS[NP:GetPetKind(frame)] then return true end

    if unit and UnitExists(unit) and UnitCreatureFamily then
        local family = UnitCreatureFamily(unit)
        if family and IMPORTANT_PET_FAMILIES[family] then
            return true
        end
    end

    return false
end

local function PetCastBarAllowed(rootDB, frame, unit)
    local petDB = rootDB and rootDB.petCastBars or nil
    if petDB and petDB.enable == false then
        return false
    end

    if petDB and petDB.importantOnly == false then
        return true
    end

    return IsImportantPetCast(frame, unit)
end

local function CastBarAllowedByMode(rootDB, unitType)
    local mode = rootDB and rootDB.castbarMode or "ENEMY"

    if IsPetUnitType(unitType) then
        return true
    end

    if mode == "BOTH" then
        return unitType == "ENEMY_PLAYER" or unitType == "FRIENDLY_PLAYER" or unitType == "ENEMY_NPC" or unitType == "FRIENDLY_NPC"
    elseif mode == "FRIENDLY" then
        return unitType == "FRIENDLY_PLAYER" or unitType == "FRIENDLY_NPC"
    end

    return unitType == "ENEMY_PLAYER" or unitType == "ENEMY_NPC"
end

local function GetCastBarDB(rootDB, unitType)
    local units = rootDB and rootDB.units
    if not units then return nil end

    -- Pets borrow the player castbar settings on purpose.
    -- Keeps pet casts visually tied to the Cast Bars page.
    if unitType == "ENEMY_PET" then
        return units.ENEMY_PLAYER and units.ENEMY_PLAYER.castbar
    elseif unitType == "FRIENDLY_PET" then
        return units.FRIENDLY_PLAYER and units.FRIENDLY_PLAYER.castbar
    end

    return units[unitType] and units[unitType].castbar
end

local function GetCastBarDBForFrame(rootDB, frame)
    local layoutType = NP.GetLayoutUnitType and NP:GetLayoutUnitType(frame) or (frame and frame.UnitType)
    return GetCastBarDB(rootDB, layoutType), layoutType
end

local function SetCastBarIconTexture(icon, texture)
    if texture and icon._bpCastIconTexture == texture then return end
    icon.texture:SetTexture(texture)
    icon._bpCastIconTexture = texture
    if icon._bpRoundedIcon then
        BP:ApplyRoundedIcon(icon, icon.texture, true, texture, unpack(BP.TexCoords))
    end
end

local function ApplyCastBarIconVisibility(castBar, db)
    if not castBar or not castBar.Icon then return end

    if db and db.showIcon then
        castBar.Icon:Show()
    else
        castBar.Icon:Hide()
    end
end


function NP:Update_CastBarOnUpdate(elapsed)
    if self._bpCastBarTest then
        NP:UpdateCastBarTestBar(self, elapsed)
        return
    end

    if self.casting or self.channeling then
        if self.casting then
            self.value = (self.value or 0) + elapsed
            if self.max and self.value >= self.max then
                ResetCast(self)
                self:Hide()
                return
            end
            SetText(self.Time, FormatTime((self.max or 0) - (self.value or 0)))
        else
            self.value = (self.value or 0) - elapsed
            if self.value <= 0 then
                ResetCast(self)
                self:Hide()
                return
            end
            SetText(self.Time, FormatTime(self.value))
        end

        self:SetValue(self.value or 0)
    elseif self.holdTime and self.holdTime > 0 then
        self.holdTime = self.holdTime - elapsed
    else
        ResetCast(self)
        self:Hide()
    end
end

function NP:SetCastBarColor(castBar, state)
    local colors = self.db.colors or {}
    local color

    if state == "INTERRUPTED" then
        color = colors.castInterruptedColor or {r = 1.00, g = 0.12, b = 0.05}
    elseif state == "CANCELED" then
        color = colors.castCanceledColor or {r = 0.55, g = 0.55, b = 0.55}
    elseif state == "PROTECTED" then
        color = colors.castProtectedColor or {r = 0.35, g = 0.70, b = 1.00}
    else
        color = colors.castColor or {r = 1, g = 0.72, b = 0.1}
    end

    local r, g, b = color.r or 1, color.g or 0.72, color.b or 0.1

    if castBar._bpR ~= r or castBar._bpG ~= g or castBar._bpB ~= b then
        castBar:SetStatusBarColor(r, g, b)
        castBar._bpR, castBar._bpG, castBar._bpB = r, g, b
    end

    if castBar.Icon and castBar.Icon.texture and castBar.Icon.texture.SetDesaturated then
        castBar.Icon.texture:SetDesaturated(false)
    end
end

local function NormalizeGUID(guid)
    if not guid then return nil end
    return string.lower(tostring(guid))
end

local function NormalizeName(name)
    if not name or name == "" then return nil end
    return string.lower(tostring(name))
end

-- Keep name-only combat-log records usable when a GUID is unavailable.
function NP:FindInterruptRecord(byGUID, byName, guid, name)
    local guidKey = NormalizeGUID(guid)
    local info = guidKey and byGUID and byGUID[guidKey]
    if info then return info end
    local nameKey = NormalizeName(name)
    info = nameKey and byName and byName[nameKey]
    if info and (not guidKey or not info.destGUID or guidKey == NormalizeGUID(info.destGUID)) then
        return info
    end
end

function NP:ForgetInterruptRecord(byGUID, byName, info)
    local guidKey, nameKey = NormalizeGUID(info.destGUID), NormalizeName(info.destName)
    if guidKey and byGUID and byGUID[guidKey] == info then byGUID[guidKey] = nil end
    if nameKey and byName and byName[nameKey] == info then byName[nameKey] = nil end
end

local function PruneInterruptIndex(index, now)
    if not index then return end
    for key, info in pairs(index) do
        if info.expiration < now then index[key] = nil end
    end
end

function NP:GetRecentInterrupt(guid, name)
    local info = self:FindInterruptRecord(self.CastInterrupts, self.CastInterruptsByName, guid, name)
    if info and GetTime() > info.expiration then
        self:ForgetInterruptRecord(self.CastInterrupts, self.CastInterruptsByName, info)
        return nil
    end
    return info
end

function NP:BeginCastHold(castBar, state, db)
    if not castBar then return end

    castBar.casting = nil
    castBar.channeling = nil
    castBar.holdState = state
    castBar.holdTime = db.timeToHold or 0.4
    castBar.Spark:Hide()

    if db.showStateText ~= false and castBar.StateText then
        SetText(castBar.StateText, state == "INTERRUPTED" and "Interrupted" or "Canceled!")
        castBar.StateText:Show()
    elseif castBar.StateText then
        SetText(castBar.StateText, "")
        castBar.StateText:Hide()
    end

    if db.hideSpellName then
        SetText(castBar.Name, "")
        castBar.Name:Hide()
    else
        SetText(castBar.Name, "")
    end

    SetText(castBar.Time, "")

    if state == "INTERRUPTED" and castBar.Icon then
        castBar.Icon:Hide()
    end

    castBar:SetValue(castBar.value or castBar.max or 1)
    self:SetCastBarColor(castBar, state)
    castBar:Show()
end

-- The client only tells what a unit with a token casts (target, arenapet1...). For any other pet the log says
-- when a cast begins and ends. A plate has no GUID, so a cast belongs to a name and a side.
-- shortcut: two pets with the same name and side (two gargoyles) both show the bar, and a cast cut short without
-- an interrupt (stun, movement) runs to its end, because the log does not tell; needs a client that names the plate's unit.
local band = bit.band
local PET_OR_GUARDIAN, FRIENDLY_FLAG = 0x3000, 0x10
local petCasts, castTimes = {}, {}

local function PetCastKey(name, friendly) return (friendly and "F:" or "E:") .. name end

local function LoggedPetCast(frame)
    local key = frame.UnitName and PetCastKey(frame.UnitName, (frame.UnitReaction or 0) > 4)
    local cast = key and petCasts[key]
    if cast and GetTime() >= cast.stop then petCasts[key] = nil; cast = nil end
    return cast
end

function NP:LogPetCast(eventType, sourceGUID, sourceName, sourceFlags, destGUID, spellID)
    if eventType == "SPELL_INTERRUPT" or eventType == "UNIT_DIED" then
        for key, cast in pairs(petCasts) do
            if cast.guid == destGUID then
                petCasts[key] = nil
                for frame in pairs(self.VisiblePlates) do
                    local db = GetCastBarDBForFrame(self.db, frame)
                    if db and eventType == "SPELL_INTERRUPT" and frame.CastBar.loggedCast == cast and frame.CastBar:IsShown() then
                        self:BeginCastHold(frame.CastBar, "INTERRUPTED", db)
                    end
                end
            end
        end
        return
    end
    if eventType ~= "SPELL_CAST_START" and eventType ~= "SPELL_CAST_SUCCESS" then return end
    if not sourceName or band(sourceFlags or 0, PET_OR_GUARDIAN) == 0 then return end

    local now, key = GetTime(), PetCastKey(sourceName, band(sourceFlags, FRIENDLY_FLAG) ~= 0)
    if eventType == "SPELL_CAST_SUCCESS" then
        local cast = petCasts[key]
        if cast and cast.guid == sourceGUID and cast.spellID == spellID then
            castTimes[key .. spellID] = now - cast.start   -- with its haste: the next one is exact
            petCasts[key] = nil
        end
        return
    end
    local name, _, icon, _, _, _, castTime = GetSpellInfo(spellID)
    local seconds = castTimes[key .. spellID] or (castTime or 0) / 1000
    if name and seconds > 0 then
        petCasts[key] = {guid = sourceGUID, spellID = spellID, name = name, icon = icon, start = now, stop = now + seconds}
    end
end

function NP:COMBAT_LOG_EVENT_UNFILTERED(event, ...)
    local timestamp, eventType,
        sourceGUID, sourceName, sourceFlags,
        destGUID, destName, destFlags,
        spellID, spellName, spellSchool,
        extraSpellID, extraSpellName, extraSpellSchool = ...

    self:LearnFromLog(eventType, sourceName, sourceFlags, destName, spellName, destFlags)
    self:LogPetCast(eventType, sourceGUID, sourceName, sourceFlags, destGUID, spellID)
    self:LogAura(eventType, sourceGUID, destGUID, destName, destFlags, spellID, extraSpellID, eventType ~= "SPELL_INTERRUPT" and extraSpellName or nil)
    if eventType ~= "SPELL_INTERRUPT" then return end

    -- All interrupts matter for castbar state color. Do not filter to mine.
    local guidKey = NormalizeGUID(destGUID)
    local nameKey = NormalizeName(destName)
    if not guidKey and not nameKey then return end

    -- Most combat-log destinations never acquire a visible plate to expire their record.
    local now = GetTime()
    if not self.nextInterruptPrune or now >= self.nextInterruptPrune then
        PruneInterruptIndex(self.CastInterrupts, now)
        PruneInterruptIndex(self.CastInterruptsByName, now)
        PruneInterruptIndex(self.AuraLockouts, now)
        PruneInterruptIndex(self.AuraLockoutsByName, now)
        self.nextInterruptPrune = now + 10
    end

    local info = {
        time = now, expiration = now + 1,
        sourceGUID = sourceGUID,
        sourceName = sourceName,
        destGUID = destGUID,
        destName = destName,
        spellID = spellID,
        spellName = spellName,
        extraSpellID = extraSpellID,
        extraSpellName = extraSpellName,
    }

    self.CastInterrupts = self.CastInterrupts or {}
    self.CastInterruptsByName = self.CastInterruptsByName or {}

    if guidKey then self.CastInterrupts[guidKey] = info end
    if nameKey then self.CastInterruptsByName[nameKey] = info end
    if self.db.auras.enable ~= false or self:AreNPCOrPetAurasOn() then
        self:RegisterInterruptLockout(destGUID, destName, spellID, spellName)
    end

    -- A late combat-log event can correct a cast already shown as canceled.
    for frame in pairs(self.VisiblePlates or {}) do
        local unit = frame and (frame.unit or frame.castbarUnit)
        local unitGUID = unit and UnitExists(unit) and UnitGUID(unit) or nil
        local unitName = unit and UnitExists(unit) and UnitName(unit) or nil
        local frameGUID = NormalizeGUID(unitGUID or frame.guid)
        local frameName = NormalizeName(unitName or frame.UnitName)
        local castBar = frame and frame.CastBar

        if castBar and castBar:IsShown() and ((guidKey and frameGUID == guidKey) or (not guidKey and nameKey and frameName == nameKey)) then
            if castBar.casting or castBar.channeling or castBar.holdState == "CANCELED" then
                local db = GetCastBarDBForFrame(self.db, frame)
                if db then self:BeginCastHold(castBar, "INTERRUPTED", db) end
            end
        end
    end
end

function NP:Update_CastBar(frame, event, unit)
    if frame and frame.isTotemPlate then return end
    local castBar = frame and frame.CastBar
    if not castBar or not frame.UnitType then return end

    if castBar._bpCastBarTest and self.CastBarTestEnabled then
        return
    end

    -- Most plates of a crowd: nobody to ask, no cast of a pet in the log, nothing on screen.
    if not unit and not frame.unit and not frame.castbarUnit and not next(petCasts) and not castBar:IsShown() then
        castBar.loggedCast = nil
        RestCastBar(frame, castBar, true)
        return
    end

    local db = GetCastBarDBForFrame(self.db, frame)
    if not CastBarAllowedByMode(self.db, frame.UnitType) or not db or not db.enable or not frame.Health or not frame.Health:IsShown() then
        RestCastBar(frame, castBar)
        return
    end

    unit = unit or frame.unit or frame.castbarUnit

    -- Without a token a summon is still an NPC for the plate.
    local isPet = IsPetUnitType(frame.UnitType) or self:GetMinion(frame) ~= nil
    if isPet and not PetCastBarAllowed(self.db, frame, unit) then
        RestCastBar(frame, castBar)
        return
    end

    if unit and not UnitExists(unit) then unit = nil end
    local logged = not unit and isPet and LoggedPetCast(frame) or nil
    castBar.loggedCast = logged
    if not unit and not logged then
        if not castBar.holdTime or castBar.holdTime <= 0 then
            RestCastBar(frame, castBar)
        end
        return
    end

    local name, texture, startTime, endTime, notInterruptible, _
    local channeling = false

    if logged then
        name, texture, startTime, endTime = logged.name, logged.icon, logged.start * 1000, logged.stop * 1000
    else
        name, _, _, texture, startTime, endTime, _, _, notInterruptible = UnitCastingInfo(unit)
    end

    if not name then
        name, _, _, texture, startTime, endTime, _, notInterruptible = UnitChannelInfo(unit)
        channeling = name and true or false
    end

    if not name or not startTime or not endTime then
        if castBar:IsShown() and (castBar.casting or castBar.channeling) then
            local recentInterrupt = self:GetRecentInterrupt(UnitGUID(unit), UnitName(unit))
            if recentInterrupt or event == "UNIT_SPELLCAST_INTERRUPTED" then
                self:BeginCastHold(castBar, "INTERRUPTED", db)
            elseif event == "UNIT_SPELLCAST_FAILED" then
                self:BeginCastHold(castBar, "CANCELED", db)
            elseif castBar.max and castBar.value and castBar.value < (castBar.max - 0.05) then
                -- If the same unit starts another cast, the live path clears this hold.
                self:BeginCastHold(castBar, "CANCELED", db)
            else
                ResetCast(castBar)
                castBar:Hide()
            end
        elseif not castBar.holdTime or castBar.holdTime <= 0 then
            RestCastBar(frame, castBar)
        end
        return
    end

    startTime = startTime / 1000
    endTime = endTime / 1000

    if unit and self.ClearInterruptLockout and self:ClearInterruptLockout(unit) then
        if self.Update_Auras then self:Update_Auras(frame, "new-cast-cleared-lockout", unit) end
    end

    castBar.max = endTime - startTime
    if castBar.max <= 0 then castBar.max = 0.01 end
    castBar.startTime = startTime
    castBar.endTime = endTime
    castBar.delay = 0
    castBar.casting = not channeling
    castBar.channeling = channeling
    castBar.notInterruptible = notInterruptible
    -- Up to forty buffs to read: for a new cast at once, for the same one ten times a second.
    local now = GetTime()
    if castBar.protectedFor ~= startTime or now >= castBar.nextProtected then
        castBar.protectedFor, castBar.nextProtected = startTime, now + 0.1
        castBar.protectedAura = HasProtectedCastAura(unit)
    end
    castBar.protectedCast = castBar.protectedAura
    castBar.interrupted = nil
    castBar.holdState = nil
    castBar.holdTime = 0
    castBar.spellName = name

    if channeling then
        castBar.value = endTime - GetTime()
    else
        castBar.value = GetTime() - startTime
    end

    if castBar.value < 0 then castBar.value = 0 end
    if castBar.value > castBar.max then castBar.value = castBar.max end

    castBar:SetMinMaxValues(0, castBar.max)
    castBar:SetValue(castBar.value)

    if db.showStateText ~= false and castBar.protectedCast and castBar.StateText then
        SetText(castBar.StateText, "DO NOT KICK")
        castBar.StateText:Show()
    elseif castBar.StateText then
        SetText(castBar.StateText, "")
        castBar.StateText:Hide()
    end

    if db.hideSpellName then
        SetText(castBar.Name, "")
        castBar.Name:Hide()
    else
        SetText(castBar.Name, name)
        castBar.Name:Show()
    end

    SetText(castBar.Time, FormatTime(channeling and castBar.value or (castBar.max - castBar.value)))

    if texture then
        SetCastBarIconTexture(castBar.Icon, texture)
    elseif frame.oldCastBar and frame.oldCastBar.Icon and frame.oldCastBar.Icon.GetTexture then
        SetCastBarIconTexture(castBar.Icon, frame.oldCastBar.Icon:GetTexture())
    else
        SetCastBarIconTexture(castBar.Icon, nil)
    end

    -- A kick hides the icon during the hold bar. If this unit starts another
    -- valid cast right away, restore the icon from the user's setting.
    ApplyCastBarIconVisibility(castBar, db)

    castBar.Spark:Show()
    self:SetCastBarColor(castBar, castBar.protectedCast and "PROTECTED" or nil)
    castBar:Show()
end

local function GetPreferredCastBarTestFrame(self)
    if self.ScanNameplates then self:ScanNameplates() end

    local fallback

    for frame in pairs(self.VisiblePlates or {}) do
        if frame and frame.CastBar and frame.Health and frame.Health:IsShown() then
            fallback = fallback or frame

            if UnitExists("target") and self.IsUnitPlate and self:IsUnitPlate(frame, "target") then
                return frame
            end

            if UnitExists("mouseover") and self.IsUnitPlate and self:IsUnitPlate(frame, "mouseover") then
                fallback = frame
            end
        end
    end

    return fallback
end

local function BeginTestCast(self, frame, keepTimer)
    local castBar = frame and frame.CastBar
    if not castBar then return false end

    local db = GetCastBarDBForFrame(self.db, frame)
    if not db or db.enable == false or not frame.Health or not frame.Health:IsShown() then
        return false
    end

    self:Configure_CastBar(frame)

    castBar._bpCastBarTest = true
    castBar._bpCastBarTestFrame = frame
    castBar._bpCastBarTestPause = 0
    castBar._bpCastBarTestEnd = self.CastBarTestEnd
    castBar.max = CASTBAR_TEST_CAST_TIME
    castBar.value = 0
    castBar.startTime = GetTime()
    castBar.endTime = castBar.startTime + CASTBAR_TEST_CAST_TIME
    castBar.delay = 0
    castBar.casting = true
    castBar.channeling = nil
    castBar.notInterruptible = nil
    castBar.protectedCast = nil
    castBar.interrupted = nil
    castBar.holdState = nil
    castBar.holdTime = 0
    castBar.spellName = CASTBAR_TEST_SPELL

    castBar:SetMinMaxValues(0, CASTBAR_TEST_CAST_TIME)
    castBar:SetValue(0)

    if castBar.StateText then
        SetText(castBar.StateText, "")
        castBar.StateText:Hide()
    end

    if db.hideSpellName then
        SetText(castBar.Name, "")
        castBar.Name:Hide()
    else
        SetText(castBar.Name, CASTBAR_TEST_SPELL)
        castBar.Name:Show()
    end

    SetText(castBar.Time, FormatTime(CASTBAR_TEST_CAST_TIME))

    if castBar.Icon and castBar.Icon.texture then
        SetCastBarIconTexture(castBar.Icon, CASTBAR_TEST_ICON)
    end
    ApplyCastBarIconVisibility(castBar, db)

    if castBar.Spark then castBar.Spark:Show() end
    self:SetCastBarColor(castBar, nil)
    castBar:Show()
    return true
end

function NP:UpdateCastBarTestBar(castBar, elapsed)
    if not castBar then return end

    if not self.CastBarTestEnabled then
        castBar._bpCastBarTest = nil
        ResetCast(castBar)
        castBar:Hide()
        return
    end

    if self.CastBarTestEnd and GetTime() >= self.CastBarTestEnd then
        self:StopCastBarTest()
        return
    end

    local frame = castBar._bpCastBarTestFrame or self.CastBarTestFrame
    if not frame or frame.CastBar ~= castBar or not frame.Health or not frame.Health:IsShown() then
        self:StartCastBarTest(true)
        return
    end

    local db = GetCastBarDBForFrame(self.db, frame)
    if not db or db.enable == false then
        self:StopCastBarTest()
        return
    end

    self:Configure_CastBar(frame)

    if castBar._bpCastBarTestPause and castBar._bpCastBarTestPause > 0 then
        castBar._bpCastBarTestPause = castBar._bpCastBarTestPause - elapsed
        if castBar._bpCastBarTestPause <= 0 then
            BeginTestCast(self, frame, true)
        end
        return
    end

    if not castBar.casting then
        BeginTestCast(self, frame, true)
        return
    end

    castBar.value = (castBar.value or 0) + elapsed
    if castBar.value >= (castBar.max or CASTBAR_TEST_CAST_TIME) then
        castBar.casting = nil
        castBar.value = 0
        castBar:SetValue(0)
        SetText(castBar.Time, FormatTime(CASTBAR_TEST_CAST_TIME))
        if castBar.Spark then castBar.Spark:Hide() end
        castBar._bpCastBarTestPause = CASTBAR_TEST_PAUSE
        castBar:Show()
        return
    end

    castBar:SetMinMaxValues(0, castBar.max or CASTBAR_TEST_CAST_TIME)
    castBar:SetValue(castBar.value or 0)
    SetText(castBar.Time, FormatTime((castBar.max or CASTBAR_TEST_CAST_TIME) - (castBar.value or 0)))

    if db.hideSpellName then
        SetText(castBar.Name, "")
        castBar.Name:Hide()
    else
        SetText(castBar.Name, CASTBAR_TEST_SPELL)
        castBar.Name:Show()
    end

    if castBar.StateText then
        SetText(castBar.StateText, "")
        castBar.StateText:Hide()
    end

    if castBar.Spark then castBar.Spark:Show() end
    self:SetCastBarColor(castBar, nil)
    castBar:Show()
end

function NP:StartCastBarTest(keepEndTime)
    if not keepEndTime then
        self.CastBarTestEnd = GetTime() + CASTBAR_TEST_DURATION
    end
    self.CastBarTestEnabled = true

    if self.CastBarTestFrame and self.CastBarTestFrame.CastBar then
        self.CastBarTestFrame.CastBar._bpCastBarTest = nil
        ResetCast(self.CastBarTestFrame.CastBar)
        self.CastBarTestFrame.CastBar:Hide()
    end

    local frame = GetPreferredCastBarTestFrame(self)
    self.CastBarTestFrame = frame

    if frame then
        BeginTestCast(self, frame, false)
    end
end

function NP:StopCastBarTest()
    self.CastBarTestEnabled = nil
    self.CastBarTestEnd = nil

    local frame = self.CastBarTestFrame
    if frame and frame.CastBar then
        frame.CastBar._bpCastBarTest = nil
        frame.CastBar._bpCastBarTestFrame = nil
        frame.CastBar._bpCastBarTestPause = nil
        frame.CastBar._bpCastBarTestEnd = nil
        ResetCast(frame.CastBar)
        frame.CastBar:Hide()
    end
    self.CastBarTestFrame = nil

    for visibleFrame in pairs(self.VisiblePlates or {}) do
        local castBar = visibleFrame and visibleFrame.CastBar
        if castBar and castBar._bpCastBarTest then
            castBar._bpCastBarTest = nil
            castBar._bpCastBarTestFrame = nil
            castBar._bpCastBarTestPause = nil
            castBar._bpCastBarTestEnd = nil
            ResetCast(castBar)
            castBar:Hide()
        end
    end
end

function NP:UpdateCastBarTest()
    if not self.CastBarTestEnabled then return end

    if self.CastBarTestEnd and GetTime() >= self.CastBarTestEnd then
        self:StopCastBarTest()
        return
    end

    local frame = self.CastBarTestFrame
    if not frame or not frame.CastBar or not frame.Health or not frame.Health:IsShown() then
        self:StartCastBarTest(true)
        return
    end

    if not frame.CastBar._bpCastBarTest then
        BeginTestCast(self, frame, true)
    else
        self:Configure_CastBar(frame)
    end
end

function NP:Configure_CastBar(frame)
    if frame and frame.isTotemPlate then return end
    local db, layoutType = GetCastBarDBForFrame(self.db, frame)
    local castBar = frame.CastBar
    if not db or not castBar then return end

    local statusbar = BP:FetchMedia("statusbar", self.db.statusbar)
    local style = BP:GetBarStyle(frame.Health and frame.Health._bpBarStyle)
    local iconPosition = db.iconPosition or "LEFT"
    local width = frame.Health:GetWidth()
    local nameX = db.spellNameOffsetX
    local nameY = db.spellNameOffsetY
    local timeX = db.timeOffsetX
    local timeY = db.timeOffsetY
    if nameX == nil then nameX = 3 end
    if nameY == nil then nameY = 0 end
    if timeX == nil then timeX = -3 end
    if timeY == nil then timeY = 0 end

    local key = (layoutType or frame.UnitType or "") .. "|"
        .. (statusbar or "") .. "|"
        .. style .. "|"
        .. tostring(db.xOffset or 0) .. "|"
        .. tostring(db.yOffset or -3) .. "|"
        .. tostring(width) .. "|"
        .. tostring(db.height or 8) .. "|"
        .. tostring(db.showIcon == true) .. "|"
        .. tostring(db.iconSize or 16) .. "|"
        .. iconPosition .. "|"
        .. tostring(db.iconOffsetX or (iconPosition == "RIGHT" and 3 or -3)) .. "|"
        .. tostring(db.iconOffsetY or 0) .. "|"
        .. tostring(db.textPosition or "ONBAR") .. "|"
        .. tostring(nameX) .. "|"
        .. tostring(nameY) .. "|"
        .. tostring(timeX) .. "|"
        .. tostring(timeY) .. "|"
        .. (db.font or "") .. "|"
        .. tostring(db.spellNameFontSize or db.fontSize or 9) .. "|"
        .. tostring(db.timeFontSize or db.fontSize or 9) .. "|"
        .. (db.fontOutline or "OUTLINE") .. "|"
        .. tostring(db.hideSpellName == true) .. "|"
        .. tostring(db.hideTime == true) .. "|"
        .. tostring(db.showStateText ~= false) .. "|"
        .. tostring(db.stateTextFontSize or db.spellNameFontSize or db.fontSize or 9) .. "|"
        .. tostring(db.stateTextOffsetX or 0) .. "|"
        .. tostring(db.stateTextOffsetY or 0)

    if castBar._bpConfigKey == key then
        return
    end
    castBar._bpConfigKey = key

    castBar:ClearAllPoints()
    castBar:SetPoint("TOP", frame.Health, "BOTTOM", db.xOffset or 0, db.yOffset or -3)
    castBar:SetWidth(width)
    castBar:SetHeight(db.height or 8)
    castBar:SetStatusBarTexture(statusbar, "BORDER")
    BP:ApplyBarStyle(castBar, style, true)

    castBar.Icon:ClearAllPoints()
    castBar.Icon:SetWidth(db.iconSize or 16)
    castBar.Icon:SetHeight(db.iconSize or 16)
    local rounded = style ~= "CLASSIC"
    if rounded or castBar.Icon._bpRoundedIcon then
        BP:SetIconSquareBorder(castBar.Icon, not rounded)
        BP:ApplyRoundedIcon(castBar.Icon, castBar.Icon.texture, rounded,
            castBar.Icon._bpCastIconTexture, unpack(BP.TexCoords))
    end
    if db.showIcon then
        if iconPosition == "RIGHT" then
            castBar.Icon:SetPoint("BOTTOMLEFT", castBar, "BOTTOMRIGHT", db.iconOffsetX or 3, db.iconOffsetY or 0)
        else
            castBar.Icon:SetPoint("BOTTOMRIGHT", castBar, "BOTTOMLEFT", db.iconOffsetX or -3, db.iconOffsetY or 0)
        end
        castBar.Icon:Show()
    else
        castBar.Icon:Hide()
    end

    castBar.Spark:ClearAllPoints()
    castBar.Spark:SetPoint("CENTER", castBar:GetStatusBarTexture(), "RIGHT", 0, 0)
    castBar.Spark:SetHeight((db.height or 8) * 2)

    castBar.Name:ClearAllPoints()
    castBar.Time:ClearAllPoints()

    if db.textPosition == "ABOVE" then
        castBar.Name:SetPoint("BOTTOMLEFT", castBar, "TOPLEFT", nameX, nameY + 1)
        castBar.Time:SetPoint("BOTTOMRIGHT", castBar, "TOPRIGHT", timeX, timeY + 1)
    elseif db.textPosition == "BELOW" then
        castBar.Name:SetPoint("TOPLEFT", castBar, "BOTTOMLEFT", nameX, nameY - 1)
        castBar.Time:SetPoint("TOPRIGHT", castBar, "BOTTOMRIGHT", timeX, timeY - 1)
    else
        castBar.Name:SetPoint("LEFT", castBar, "LEFT", nameX, nameY)
        castBar.Time:SetPoint("RIGHT", castBar, "RIGHT", timeX, timeY)
    end

    if castBar.StateText then
        castBar.StateText:ClearAllPoints()
        castBar.StateText:SetPoint("CENTER", castBar, "CENTER", db.stateTextOffsetX or 0, db.stateTextOffsetY or 0)
    end

    BP:FontTemplate(castBar.Name, BP:FetchMedia("font", db.font), db.spellNameFontSize or db.fontSize or 9, db.fontOutline or "OUTLINE")
    BP:FontTemplate(castBar.Time, BP:FetchMedia("font", db.font), db.timeFontSize or db.fontSize or 9, db.fontOutline or "OUTLINE")
    if castBar.StateText then
        BP:FontTemplate(castBar.StateText, BP:FetchMedia("font", db.font), db.stateTextFontSize or db.spellNameFontSize or db.fontSize or 9, db.fontOutline or "OUTLINE")
        castBar.StateText:SetTextColor(1, 1, 1, 1)
        castBar.StateText:Hide()
    end

    if db.hideSpellName then castBar.Name:Hide() else castBar.Name:Show() end
    if db.hideTime then castBar.Time:Hide() else castBar.Time:Show() end
end

function NP:Construct_CastBar(parent)
    local frame = CreateFrame("StatusBar", nil, parent)
    frame:SetStatusBarTexture(BP:FetchMedia("statusbar", self.db.statusbar), "BORDER")
    frame:SetMinMaxValues(0, 1)
    frame:SetValue(0)
    frame:SetFrameLevel(parent:GetFrameLevel() + 2)
    frame:SetScript("OnUpdate", NP.Update_CastBarOnUpdate)
    BP:CreateBorder(frame)

    frame.Icon = CreateFrame("Frame", nil, frame)
    frame.Icon:SetFrameLevel(frame:GetFrameLevel() + 1)
    BP:CreateBorder(frame.Icon)

    frame.Icon.texture = frame.Icon:CreateTexture(nil, "BORDER")
    frame.Icon.texture:SetAllPoints(frame.Icon)
    frame.Icon.texture:SetTexCoord(unpack(BP.TexCoords))

    frame.Name = frame:CreateFontString(nil, "OVERLAY")
    frame.Name:SetJustifyH("LEFT")
    frame.Name:SetWordWrap(false)

    frame.Time = frame:CreateFontString(nil, "OVERLAY")
    frame.Time:SetJustifyH("RIGHT")
    frame.Time:SetWordWrap(false)

    frame.StateText = frame:CreateFontString(nil, "OVERLAY")
    frame.StateText:SetJustifyH("CENTER")
    frame.StateText:SetWordWrap(false)
    frame.StateText:Hide()

    frame.Spark = frame:CreateTexture(nil, "OVERLAY")
    frame.Spark:SetTexture([[Interface\CastingBar\UI-CastingBar-Spark]])
    frame.Spark:SetBlendMode("ADD")
    frame.Spark:SetWidth(15)
    frame.Spark:SetHeight(15)

    frame.holdTime = 0
    frame.holdState = nil
    frame.protectedCast = nil
    frame.delay = 0
    frame:Hide()

    return frame
end
