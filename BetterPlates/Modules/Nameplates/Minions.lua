local BP = _G.BetterPlates
local NP = BP:GetModule("NamePlates")
local band = bit.band

-- Temporary summons. spells[1] gives the icon; every spell name is matched against the summon in
-- the combat log, which teaches the creature name in the client's language. names are the English ones.
local MINIONS = {
    {key = "MIRROR_IMAGE", label = "Mirror Image", spells = {55342}, names = {"Mirror Image"}},
    {key = "GARGOYLE", label = "Ebon Gargoyle", spells = {49206}, names = {"Ebon Gargoyle"}},
    {key = "SPIRIT_WOLF", label = "Spirit Wolves", spells = {51533}, names = {"Spirit Wolf"}},
    {key = "ARMY", label = "Army of the Dead", spells = {42650}, names = {"Army of the Dead Ghoul"}},
    {key = "BLOODWORM", label = "Bloodworms", spells = {50452}, names = {"Bloodworm"}},
    {key = "RUNE_WEAPON", label = "Dancing Rune Weapon", spells = {49028}, names = {"Rune Weapon", "Dancing Rune Weapon"}},
    {key = "TREANT", label = "Treants", spells = {33831}, names = {"Treant"}},
    {key = "SHADOWFIEND", label = "Shadowfiend", spells = {34433}, names = {"Shadowfiend"}},
    {key = "WATER_ELEMENTAL", label = "Water Elemental", spells = {31687}, names = {"Water Elemental"}},
    {key = "SNAKES", label = "Snake Trap", spells = {34600, 57879}, names = {"Viper", "Venomous Snake"}},
    {key = "INFERNAL", label = "Infernal", spells = {1122}, names = {"Infernal"}},
    {key = "ELEMENTALS", label = "Totem Elementals", spells = {2894, 2062}, names = {"Greater Fire Elemental", "Greater Earth Elemental"}},
}
NP.MinionList = MINIONS

-- Permanent pets carry a name of their own, so the plate does not tell what they are. The kind is learned
-- from a unit (family, English client) or from the log: the spell that summons them, or one only they cast.
local PET_KINDS = {
    {key = "HUNTER_PET", label = "Hunter pets", summon = 883, casts = {2649, 17253, 49966}},   -- Growl, Bite, Smack
    {key = "FELHUNTER", label = "Felhunter", family = "Felhunter", spellIcon = true, summon = 691, casts = {54049, 19244, 19505}},   -- Shadow Bite, Spell Lock, Devour Magic
    {key = "SUCCUBUS", label = "Succubus", family = "Succubus", spellIcon = true, summon = 712, casts = {7814, 6358}},   -- Lash of Pain, Seduction
    {key = "FELGUARD", label = "Felguard", family = "Felguard", summon = 30146, casts = {30213, 30151}},   -- Cleave, Intercept
    {key = "IMP", label = "Imp", family = "Imp", summon = 688, casts = {3110}},   -- Firebolt
    {key = "VOIDWALKER", label = "Voidwalker", family = "Voidwalker", summon = 697, casts = {3716}},   -- Torment
    {key = "GHOUL", label = "Ghoul", family = "Ghoul", summon = 46584, casts = {47481, 47482}},   -- Gnaw, Leap
}
local kindByFamily, kindBySummon, kindByCast, kindByName = {}, {}, {}, {}
local iconByKind = {}   -- the pets that show their summoning spell instead of the paw
NP.PetList = {}   -- everything the options let you hide
for _, info in ipairs(PET_KINDS) do
    local name, _, icon = GetSpellInfo(info.summon)
    info.icon = icon or [[Interface\Icons\INV_Misc_QuestionMark]]
    if name then kindBySummon[name] = info.key end
    if info.spellIcon then iconByKind[info.key] = info.icon end
    if info.family then kindByFamily[info.family] = info.key end
    for _, id in ipairs(info.casts) do
        local cast = GetSpellInfo(id)
        if cast then kindByCast[cast] = info.key end
    end
    table.insert(NP.PetList, info)
end
for _, info in ipairs(MINIONS) do table.insert(NP.PetList, info) end

function NP:LearnPetKind(unit)
    local name = UnitExists(unit) and UnitName(unit)
    if not name then return end
    local kind = kindByFamily[UnitCreatureFamily(unit) or ""] or UnitCreatureType(unit) == "Beast" and "HUNTER_PET"
    if kind then kindByName[name] = kind end
end

function NP:GetPetKind(frame) return kindByName[frame.UnitName] end

-- A pet of unknown kind is shown.
function NP:IsPetShown(frame)
    local isPet = frame.UnitType == "ENEMY_PET" or frame.UnitType == "FRIENDLY_PET"
    local minion = self:GetMinion(frame)
    if not isPet and not minion then return true end
    local db, friendly = self.db, string.find(frame.UnitType or "", "^FRIENDLY")
    local hide, shown = db.petHideInstances, db.petShown
    if friendly then hide, shown = db.allyPetHideInstances, db.allyPetShown end
    if self.inDungeon and hide then return false end
    local key = minion or kindByName[frame.UnitName]
    return not key or shown[key] ~= false
end

-- Hides the whole plate, click area included, and brings it back.
function NP:UpdatePetFilter(frame)
    local filtered = not self:IsPetShown(frame) or nil
    if frame._bpFiltered == filtered then return end
    frame._bpFiltered = filtered
    if filtered then frame:Hide() else frame:Show() end
    self:SetSize(frame:GetParent())
end

local byKey, byName, bySpell = {}, {}, {}
for _, info in ipairs(MINIONS) do
    byKey[info.key] = info
    info.icon = select(3, GetSpellInfo(info.spells[1])) or [[Interface\Icons\INV_Misc_QuestionMark]]
    for _, id in ipairs(info.spells) do
        local name = GetSpellInfo(id)
        if name then bySpell[name] = info.key end
    end
    for _, name in ipairs(info.names) do byName[name] = info.key end
end

function NP:GetMinionInfo(key) return byKey[key] end

-- Mirror images carry the name of their mage. A mage counts as an owner while the images can be alive.
local MIRROR_TIME = 40
local MIRROR_MAX_HEALTH = 10000
local mirrorOwners = {}

local function IsPlayerType(unitType)
    return unitType == "ENEMY_PLAYER" or unitType == "FRIENDLY_PLAYER"
end

function NP:IsMirrorImage(frame)
    local expires = mirrorOwners[frame.UnitName or ""]
    if not expires or GetTime() > expires then return false end
    -- The health tells them apart, not the type: a mage who comes back from Invisibility may look like an NPC
    -- until its unit is known. 100 or less is a percentage, not hit points: only then does the type decide.
    local health = self:GetPlateMaxHealth(frame)
    if not health or health <= 100 then return not IsPlayerType(frame.UnitType) end
    return health < MIRROR_MAX_HEALTH
end

function NP:GetMinion(frame)
    local name = frame and frame.UnitName
    if not name then return nil end
    if mirrorOwners[name] and self:IsMirrorImage(frame) then return "MIRROR_IMAGE" end
    if not IsPlayerType(frame.UnitType) then return byName[name] end
end

local IS_PET = 0x1000 + 0x100   -- TYPE_PET, CONTROL_PLAYER

local IS_PLAYER = 0x400

function NP:LearnFromLog(eventType, sourceName, sourceFlags, destName, spellName, destFlags)
    if sourceName and not self.PlayerNames[sourceName] and band(sourceFlags or 0, IS_PLAYER) ~= 0 then self.PlayerNames[string.match(sourceName, "^[^-]+")] = true end
    if destName and not self.PlayerNames[destName] and band(destFlags or 0, IS_PLAYER) ~= 0 then self.PlayerNames[string.match(destName, "^[^-]+")] = true end
    if eventType == "SPELL_SUMMON" or eventType == "SPELL_CAST_SUCCESS" then
        local key = spellName and bySpell[spellName]
        if key == "MIRROR_IMAGE" and sourceName then
            mirrorOwners[string.match(sourceName, "^[^-]+")] = GetTime() + MIRROR_TIME
        end
        -- Images are named like their mage: learning that name would take the mage for one all session.
        if key and key ~= "MIRROR_IMAGE" and eventType == "SPELL_SUMMON" and destName and destName ~= sourceName
            and not self:GetTotemInfoByName(destName) then
            byName[destName] = key
        end
    end
    -- Without a unit token a pet looks like any NPC: the log says who is a player's pet.
    if not sourceName or not sourceFlags or byName[sourceName] then return end
    local side = band(sourceFlags, 0x40) ~= 0 and "ENEMY_PET" or band(sourceFlags, 0x10) ~= 0 and "FRIENDLY_PET" or nil
    if band(sourceFlags, IS_PET) == IS_PET then
        self.PetNameToType[sourceName] = side or self.PetNameToType[sourceName]
        kindByName[sourceName] = spellName and kindByCast[spellName] or kindByName[sourceName]
    elseif eventType == "SPELL_SUMMON" and destName and spellName and kindBySummon[spellName] then
        self.PetNameToType[destName] = side or self.PetNameToType[destName]
        kindByName[destName] = kindBySummon[spellName]
    end
end

-- Size: every kind of plate has its own scale, and each minion replaces it with its own.
function NP:GetPlateScale(frame)
    if self:GetTotemInfoByName(frame.UnitName) then return 1 end
    local minion = self:GetMinion(frame)
    local scale = minion and self.db.minions[minion] or self:IsBoss(frame) and self.db.scale.BOSS or self.db.scale[frame.UnitType] or 1
    return math.max(0.3, math.min(2, scale))
end

function NP:ApplyScale(frame)
    local scale = self:GetPlateScale(frame)
    if frame._bpScale == scale then return end
    frame._bpScale = scale
    frame:SetScale(scale)
    local plate = frame:GetParent()
    if (plate._bpLift or 0) > 0 then self:SetPlateLift(plate, plate._bpLift) end   -- its offset is in the scale of the frame
    if frame.plateID then self:SetSize(frame:GetParent()) end
end

-- Icon at the side of the plate: the spell for a minion, a felhunter or a succubus, the paw for any other pet.
local PAW = [[Interface\AddOns\BetterPlates\Media\Pets\PET.tga]]

function NP:GetPetIcon(frame)
    local db = self.db.icons
    if db.enable == false or db.classIcons.pet == false then return nil end
    if self:GetLayoutUnitType(frame) == "NAME_ONLY" then return nil end
    local minion = self:GetMinion(frame)
    if minion then return byKey[minion].icon end
    if frame.UnitType == "ENEMY_PET" or frame.UnitType == "FRIENDLY_PET" then
        return iconByKind[kindByName[frame.UnitName]] or PAW
    end
end
