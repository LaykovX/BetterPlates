local BP = _G.BetterPlates
local Config = BP.Config
local L = BP.L
local live = BP:GetModule("NamePlates")

-- Sample plates drawn by the real code: what shows here is what shows in the world.
-- They never enter the list of live plates nor use a unit.
local renderer = setmetatable({
    TotemSwipeActive = false,
    AbsorptionActive = false,
    inDungeon = false,   -- the samples stay in sight there
    BumpPerf = function() end,
    UnitLevel = function() return 80, 1, 1, 0 end,
    UpdateArenaCastbarUnit = function() end,
    -- Example auras, one place for each group, with the size and position of the settings.
    Update_Auras = function(self, frame)
        local render = frame.UnitType == "FRIENDLY_PLAYER" and self.RenderFriendlyTestAuras or self.RenderTestAuras
        if Config.currentKey ~= "auras" or not render(self, frame) then self:Clear_Auras(frame) end
        self:Update_FriendlyCC(frame)
    end,
    FindFriendlyCC = function()
        if Config.currentKey ~= "auras" then return nil end
        local _, _, icon = GetSpellInfo(118)
        return {icon = icon, duration = 10, expiration = GetTime() + 10}
    end,
    Update_CastBar = function(self, frame)
        local bar, unitDB = frame.CastBar, self:GetLayoutUnitDB(frame)
        if Config.currentKey ~= "cast" or not unitDB.castbar.enable or not frame.Health:IsShown() then bar:Hide() return end
        local name, _, icon = GetSpellInfo(42842)
        bar.Icon.texture:SetTexture(icon)
        bar:SetMinMaxValues(0, 1)
        bar:SetValue(0.6)
        self:SetCastBarColor(bar, frame.previewCast)
        bar.Name:SetText(name)
        bar.Time:SetText("0.8")
        bar:Show()
    end,
}, {__index = live})

local MAGE = {name = "Jaina", type = "ENEMY_PLAYER", reaction = 2, class = "MAGE"}
local PRIEST = {name = "Anduin", type = "FRIENDLY_PLAYER", reaction = 5, class = "PRIEST"}
local HOSTILE = {name = "Kor'kron Guard", type = "ENEMY_NPC", reaction = 2}
local PET = {name = "Broken Tooth", type = "ENEMY_PET", reaction = 2}

local SAMPLES = {
    general = {MAGE, PRIEST, HOSTILE},
    enemy = {MAGE, {name = "Garrosh", type = "ENEMY_PLAYER", reaction = 2, class = "WARRIOR"}},
    friendly = {PRIEST, {name = "Innkeeper", type = "FRIENDLY_NPC", reaction = 5}},
    raid = {{name = "Anduin", type = "FRIENDLY_PLAYER", reaction = 5, class = "PRIEST", nameOnly = true, health = 1},
        {name = "Uther", type = "FRIENDLY_PLAYER", reaction = 5, class = "PALADIN", nameOnly = true, health = 0.4},
        {name = "Valeera", type = "FRIENDLY_PLAYER", reaction = 5, class = "ROGUE", nameOnly = true, health = 0.7}},
    npc = {HOSTILE, {name = "The Lich King", type = "ENEMY_NPC", reaction = 2, boss = true}, {name = "Boar", type = "ENEMY_NPC", reaction = 4}, {name = "Innkeeper", type = "FRIENDLY_NPC", reaction = 5}},
    tank = {{name = "On you", type = "ENEMY_NPC", reaction = 2}, {name = "On the healer", type = "ENEMY_NPC", reaction = 2, lost = true}},
    pets = {PET, {name = "Ebon Gargoyle", type = "ENEMY_NPC", reaction = 2}, {name = "Mirror Image", type = "ENEMY_NPC", reaction = 2},
        {name = "Spirit Wolf", type = "ENEMY_NPC", reaction = 2}},
    petsAllies = {{name = "Broken Tooth", type = "FRIENDLY_PET", reaction = 5}, {name = "Ebon Gargoyle", type = "FRIENDLY_NPC", reaction = 5},
        {name = "Mirror Image", type = "FRIENDLY_NPC", reaction = 5}, {name = "Spirit Wolf", type = "FRIENDLY_NPC", reaction = 5}},
    totems = {{name = "Tremor Totem", type = "ENEMY_NPC", reaction = 2}, {name = "Grounding Totem", type = "ENEMY_NPC", reaction = 2},
        {name = "Mana Tide Totem", type = "FRIENDLY_NPC", reaction = 5}},
    auras = {MAGE, PRIEST, {name = "Broken Tooth", type = "FRIENDLY_PET", reaction = 5}, HOSTILE},
    profile = {MAGE, PRIEST, HOSTILE},
    cast = {MAGE, {name = "Garrosh", type = "ENEMY_PLAYER", reaction = 2, class = "WARRIOR", cast = "PROTECTED"}},
}

local function CreatePlate(parent)
    local plate = CreateFrame("Frame", nil, parent)
    plate:SetWidth(120)
    plate:SetHeight(50)
    local frame = CreateFrame("Frame", nil, plate)
    frame:SetAllPoints(plate)
    frame.Health = renderer:Construct_HealthBar(frame)
    frame.TextLayer = CreateFrame("Frame", nil, frame)
    frame.TextLayer:SetAllPoints(frame)
    frame.TextLayer:SetFrameLevel(frame:GetFrameLevel() + 20)
    frame.Name = renderer:Construct_Name(frame)
    frame.Level = renderer:Construct_Level(frame)
    frame.ClassIcon = renderer:Construct_ClassIcon(frame)
    frame.CastBar = renderer:Construct_CastBar(frame)
    frame.CastBar:SetScript("OnUpdate", nil)
    frame.Auras = renderer:Construct_Auras(frame)
    frame.previewAuras = renderer   -- an icon that runs out asks the live code for new ones
    frame.Highlight = CreateFrame("Frame", nil, frame)
    frame.oldHealthBar = {
        GetValue = function() return frame.previewHealth * 30000 end,
        GetMinMaxValues = function() return 0, 30000 end,
    }
    frame.UnitClassTrusted, frame.isGroupUnit = true, true
    return plate, frame
end

function Config:CreatePreview(parent, x, y, width, height)
    local box = CreateFrame("Frame", nil, parent)
    box:SetWidth(width)
    box:SetHeight(height)
    box:SetPoint("TOPLEFT", x, y)
    box:SetBackdrop({bgFile = [[Interface\Buttons\WHITE8x8]]})
    box:SetBackdropColor(0.13, 0.20, 0.27, 1)
    self.preview = {box = box, plates = {}}
end

function Config:UpdatePreview()
    if not self.preview or not self.window:IsShown() then return end
    local samples = SAMPLES[self.currentPage] or SAMPLES[self.currentKey]
    local width = self.preview.box:GetWidth() / #samples
    for i = 1, math.max(#samples, #self.preview.plates) do
        local entry = self.preview.plates[i]
        if not entry then
            entry = {}
            entry.plate, entry.frame = CreatePlate(self.preview.box)
            self.preview.plates[i] = entry
        end
        local sample, plate, frame = samples[i], entry.plate, entry.frame
        if sample then
            plate:ClearAllPoints()
            plate:SetPoint("CENTER", self.preview.box, "LEFT", width * (i - 0.5), self.currentKey == "auras" and -44 or -4)
            frame.UnitName, frame.UnitType, frame.UnitReaction, frame.UnitClass = sample.name, sample.type, sample.reaction, sample.class
            frame.previewNameOnly = sample.nameOnly or false
            if self.currentKey == "npc" then frame.previewNameOnly = nil end   -- follows the switches of the page
            frame._bpAggroLost = sample.lost
            frame.previewBoss = sample.boss or false
            frame.previewHealth = sample.health or 0.85
            frame.previewCast = sample.cast
            frame.isTarget = i == 1 and not sample.nameOnly and self.currentKey ~= "npc"
            renderer.db = BP.db.nameplates
            frame._bpNonTotemName = nil
            renderer:UpdateElement_All(frame)
            if renderer:IsPetShown(frame) then plate:Show() else plate:Hide() end
        else
            plate:Hide()
        end
    end
end
