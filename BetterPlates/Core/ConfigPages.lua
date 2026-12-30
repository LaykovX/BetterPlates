local BP = _G.BetterPlates
local Config = BP.Config
local NP = BP:GetModule("NamePlates")

local UNITS = {"ENEMY_PLAYER", "FRIENDLY_PLAYER", "ENEMY_NPC", "FRIENDLY_NPC", "ENEMY_PET", "FRIENDLY_PET"}

-- The same setting of several units: Each("health.width", "ENEMY_PLAYER") or, with no units, all of them.
local function Each(setting, ...)
    local units, paths = {...}, {}
    if #units == 0 then units = UNITS end
    for _, unit in ipairs(units) do paths[#paths + 1] = "units." .. unit .. "." .. setting end
    return paths
end

local TEXT_FORMATS = {
    {label = "Percent (85)", value = "PERCENT_NUMBER"},
    {label = "Percent (85%)", value = "PERCENT"},
    {label = "Health (20.8k)", value = "SHORT"},
    {label = "Health and percent", value = "CURRENT_PERCENT"},
}
local SIDES = {{label = "Left", value = "LEFT"}, {label = "Right", value = "RIGHT"}, {label = "Above", value = "TOP"}}
local SHAPES = {{label = "Square", value = "SQUARE"}, {label = "Round", value = "CIRCLE"}}

Config:AddPage("general", "General", function(p)
    p:Check("Enable BetterPlates", "enable")
    p:Break()
    p:Check("Show enemy nameplates", "cvar:nameplateShowEnemies")
    p:Check("Show friendly nameplates", "cvar:nameplateShowFriends")

    p:Header("Look")
    local textures = {}
    for i, info in ipairs(BP.StatusbarTextureOptions) do textures[i] = {label = info.label, value = info.value} end
    local bars = Each("health.statusbar")
    table.insert(bars, 1, "statusbar")
    p:Choice("Bar texture", bars, textures)
    p:Choice("Border", Each("health.style"), {
        {label = "Thin (Retail)", value = "CLASSIC"},
        {label = "Rounded", value = "ROUNDED_CLEAN"},
        {label = "Rounded with shadow", value = "ROUNDED"},
    })

    p:Header("Target")
    p:Check("Border on the target", "targetBorder.enable", "Only with the thin border.")
    p:Color("Border color", "targetBorder.color", "targetBorder.enable")
    p:Slider("Opacity of the other plates", Each("highlight.nonTargetAlpha"), 0.1, 1, 0.05, true)

    p:Header("Overlap", "Retail stacking keeps each plate over its unit and only pushes it up, smoothly, when another one is in the way.")
    p:Choice("When plates collide", "motionType", {
        {label = "Stack upwards (Retail)", value = "RETAIL"},
        {label = "Spread out (3.3.5)", value = "STACKED"},
        {label = "Overlap", value = "OVERLAP"},
    })
    p:Break()
    p:Slider("Vertical distance", "stackV", 0.5, 2, 0.05, true)
    p:Slider("Horizontal distance", "stackH", 0.3, 1.5, 0.05, true, "How much two plates may overlap sideways before one goes up.")

    p:Header("Reset")
    p:Button("Reset all settings", function() Config:Reset() end)
end)

local function PlayerPage(p, side, unit, ...)
    p:Header("Size")
    p:Slider("Width", Each("health.width", unit, ...), 50, 200, 1)
    p:Slider("Height", Each("health.height", unit, ...), 4, 30, 1)
    p:Slider("Scale", "scale." .. unit, 0.3, 2, 0.05, true)

    if side == "enemy" then
        p:Header("Arena")
        p:Check("Arena names as 1, 2, 3", "units.ENEMY_PLAYER.name.arenaNumber", "Each opponent shows its arena number in place of the name, even with the names hidden.")
    end

    p:Header("Text")
    p:Check("Show name", Each("name.enable", unit, ...))
    p:Check("Show level", Each("level.enable", unit, ...))
    p:Slider("Name size", Each("name.fontSize", unit, ...), 6, 20, 1)
    p:Slider("Health text size", Each("health.text.fontSize", unit, ...), 6, 18, 1)
    p:Check("Show health text", Each("health.text.enable", unit, ...))
    p:Break()
    p:Choice("Health text", Each("health.text.format", unit, ...), TEXT_FORMATS, nil, "units." .. unit .. ".health.text.enable")

    p:Header("Color")
    p:Check("Class color on the bar", "units." .. unit .. ".health.useClassColor")
    -- Off, the name is white; on, it follows the bar: class color, or the color without class.
    if side == "friendly" then p:Check("Class color on the name", "units." .. unit .. ".name.inheritPlateColor", "The class of players outside your group is only known after you target or mouse over them.") end
    p:Color("Color without class", "plateColors." .. side .. "Player")

    p:Header("Class icon")
    p:Check("Show class icon", "icons.classIcons." .. side)
    p:Break()
    local needs = "icons.classIcons." .. side
    p:Choice("Position", needs .. "Side", SIDES, side == "friendly" and "Above, it also shows over the friendly players reduced to the name." or nil, needs)
    p:Choice("Shape", needs .. "Style", SHAPES, nil, needs)
    p:Slider("Icon size", needs .. "Size", 8, 40, 1, nil, nil, needs)
end

Config:AddPage("enemy", "Enemies", function(p) PlayerPage(p, "enemy", "ENEMY_PLAYER") end)

Config:AddPage("friendly", "Allies", function(p)
    PlayerPage(p, "friendly", "FRIENDLY_PLAYER", "FRIENDLY_NPC")
    p:Header("Mouse")
    p:Check("Clicks go through friendly plates", "clickThrough.friendly", "Applied out of combat.")
end)

Config:AddPage("raid", "Raid", function(p)
    p:Header("Name only", "Friendly plates show nothing but the name, in class color. Your target keeps its full plate.")
    p:Check("Friendly plates as names", "nameOnly.enable")
    p:Check("Show friendly plates automatically", "nameOnly.autoShow",
        "Turns the friendly nameplates on in those places and back to how you had them when you leave.", "nameOnly.enable")
    p:Check("Gray out the missing health", "nameOnly.shade", "The name loses its color from the right as the unit loses health.")
    p:Check("Hide the class icon", "nameOnly.hideClassIcon", "On allies, in the places checked below. Your target too.", "nameOnly.enable")
    p:Slider("Name size", "units.NAME_ONLY.name.fontSize", 6, 20, 1, nil, "The same setting as on the NPCs page.")

    p:Header("Where", "In an unchecked place the friendly plates are complete.")
    p:Check("Raids", "nameOnly.places.raid", "Raid groups outside an instance too.", "nameOnly.enable")
    p:Check("Dungeons", "nameOnly.places.party", nil, "nameOnly.enable")
    p:Check("Battlegrounds", "nameOnly.places.pvp", nil, "nameOnly.enable")
    p:Check("Arenas", "nameOnly.places.arena", nil, "nameOnly.enable")
    p:Check("Everywhere else", "nameOnly.places.world", nil, "nameOnly.enable")
end)

Config:AddPage("npc", "NPCs", function(p)
    p:Header("Name only", "These NPCs show the name with no bar. Your target keeps its full plate.")
    p:Columns(3)
    p:Check("Hostile", "nameOnly.hostileNPC")
    p:Check("Neutral", "nameOnly.neutralNPC")
    p:Check("Friendly", "nameOnly.friendlyNPC")
    p:Columns(2)
    p:Slider("Name size", "units.NAME_ONLY.name.fontSize", 6, 20, 1, nil, "The same setting as on the Raid page.")
    p:Check("Gray out the missing health", "nameOnly.shade", "The same setting as on the Raid page.")
    p:Check("Bosses keep their bar", "nameOnly.bossBars", "Those with a skull instead of a level.")
    p:Header("Size")
    p:Slider("Bosses", "scale.BOSS", 0.3, 2, 0.05, true, "Those with a skull instead of a level.")
    p:Slider("Enemy NPCs", "scale.ENEMY_NPC", 0.3, 2, 0.05, true)
    p:Slider("Friendly NPCs", "scale.FRIENDLY_NPC", 0.3, 2, 0.05, true)
    p:Header("Color")
    p:Color("Hostile bosses", "plateColors.boss")
    p:Color("Hostile", "plateColors.enemyNPC")
    p:Color("Neutral", "plateColors.neutralNPC")
    p:Color("Friendly", "plateColors.friendlyNPC")
end)

Config:AddPage("tank", "Tank", function(p)
    p:Header("Aggro", "In combat, the enemies that are fighting somebody else change color.")
    p:Check("Color the enemies you do not have", "tank.enable")
    p:Check("Only while tanking", "tank.stanceOnly", "Defensive Stance, Bear Form, Frost Presence or Righteous Fury.", "tank.enable")
    p:Color("Not on you", "tank.color")
end)

-- A row of tabs: the pages reached from one entry of the list.
local function Tabs(p, pages)
    p:Columns(#pages)
    for _, page in ipairs(pages) do
        p:Tab(page[2], function() return Config.currentPage == page[1] end, function() Config:Select(page[1]) end)
    end
    p:Columns(2)
end

local PET_PAGES = {{"pets", "Enemies"}, {"petsAllies", "Allies"}, {"petsLook", "Icon and size"}}

local function PetPage(p, side, shown, hide)
    Tabs(p, PET_PAGES)
    p:Check("Show pets", "cvar:nameplateShow" .. side .. "Pets")
    p:Check("Show summons", "cvar:nameplateShow" .. side .. "Guardians", "Gargoyle, mirror images, spirit wolves...")
    p:Check("Hide in raids and dungeons", hide, "Arenas and battlegrounds do not count.")

    p:Header("Pets and summons to show", "An unchecked one has no plate. The kind of a pet is known once you target it, mouse over it or it uses one of its abilities; until then it is shown.")
    local function SetAll(value)
        return function() for _, info in ipairs(NP.PetList) do BP.db.nameplates[shown][info.key] = value end Config:Changed() end
    end
    p:Button("All", SetAll(true))
    p:Button("None", SetAll(false))
    p:Columns(3)
    for _, info in ipairs(NP.PetList) do p:Check(info.label, shown .. "." .. info.key, nil, nil, info.icon) end
end

Config:AddPage("pets", "Pets", function(p) PetPage(p, "Enemy", "petShown", "petHideInstances") end)
Config:AddPage("petsAllies", "Pets", function(p) PetPage(p, "Friendly", "allyPetShown", "allyPetHideInstances") end, "pets")

Config:AddPage("petsLook", "Pets", function(p)
    Tabs(p, PET_PAGES)
    p:Header("Icon")
    p:Check("Show pet icon", "icons.classIcons.pet", "The spell for the summons, the felhunter and the succubus; a paw for the other pets.")
    p:Break()
    p:Choice("Position", "icons.classIcons.petSide", SIDES, nil, "icons.classIcons.pet")
    p:Slider("Icon size", "icons.classIcons.petSize", 8, 40, 1, nil, nil, "icons.classIcons.pet")
    p:Slider("Position X", "icons.classIcons.petXOffset", -100, 100, 1, nil, nil, "icons.classIcons.pet")
    p:Slider("Position Y", "icons.classIcons.petYOffset", -100, 100, 1, nil, nil, "icons.classIcons.pet")

    p:Header("Size")
    p:Slider("Enemy pets", "scale.ENEMY_PET", 0.3, 2, 0.05, true)
    p:Slider("Friendly pets", "scale.FRIENDLY_PET", 0.3, 2, 0.05, true)
    p:Check("Show name", Each("name.enable", "ENEMY_PET", "FRIENDLY_PET"))

    p:Header("Size of each summon")
    for _, info in ipairs(NP.MinionList) do
        p:Slider(info.label, "minions." .. info.key, 0.3, 2, 0.05, true, nil, nil, info.icon)
    end
end, "pets")

Config:AddPage("totems", "Totems", function(p)
    p:Header("Shown")
    p:Check("Enemy totems", "totems.showEnemy")
    p:Check("Friendly totems", "totems.showFriendly", "Friendly nameplates must be on.")

    p:Header("Look")
    p:Choice("Style", "totems.displayMode", {
        {label = "Icon, name and bar", value = "FULL"},
        {label = "Icon only", value = "ICONS"},
        {label = "Name and bar", value = "NAMEPLATES"},
    })
    p:Choice("Glow color", "totems.colorBy", {
        {label = "Of each totem", value = "TOTEM"},
        {label = "Friend / enemy", value = "SIDE"},
    })
    p:Slider("Icon size", "totems.size", 12, 60, 1)
    p:Slider("Bar width", "totems.nameplate.width", 30, 150, 1)
    p:Slider("Bar height", "totems.nameplate.height", 3, 20, 1)
    p:Slider("Name size", "totems.nameplate.text.fontSize", 6, 18, 1)
    p:Check("Glow", "totems.glow")
    p:Check("Show name", "totems.nameplate.text.enable")
    p:Check("Pulse timer in arena", {"totems.tickSwipe", "totems.tickCountdown", "totems.tickPulse"}, "Time to the next pulse of Tremor, Cleansing, Earthbind...")

    p:Header("Totems to show", "Icon styles only: an unchecked totem has no plate.")
    p:Button("All", function() for _, info in ipairs(NP.TotemList) do BP.db.nameplates.totems.selected[info.key] = true end Config:Changed() end)
    p:Button("None", function() for _, info in ipairs(NP.TotemList) do BP.db.nameplates.totems.selected[info.key] = false end Config:Changed() end)
    for _, group in ipairs({{"EARTH", "Earth"}, {"FIRE", "Fire"}, {"WATER", "Water"}, {"AIR", "Air"}}) do
        p:Header(group[2])
        p:Columns(3)
        for _, info in ipairs(NP.TotemList) do
            if info.element == group[1] then
                p:Check(GetSpellInfo(info.spellID) or info.fallback, "totems.selected." .. info.key, nil, nil, info.icon)
            end
        end
    end
end)

-- Buffs and debuffs: a page for each kind of plate, and one group at a time to place.
local AURA_PAGES = {{"auras", "Enemies"}, {"aurasNPC", "Enemy NPCs"}, {"aurasPets", "Pets and summons"}, {"aurasAllies", "Allies"}}
local AURA_GROUPS = {{"center", "Crowd control"}, {"left", "Interrupts"}, {"right", "Defensives"}, {"bottom", "Your debuffs"}}

local function AuraGroups(p, path)
    p:Header("What to show")
    p:Columns(4)
    for _, group in ipairs(AURA_GROUPS) do p:Check(group[2], path .. group[1] .. ".enable") end
    p:Header("Position and size", "Pick a group to adjust it.")
    p:Columns(4)
    for _, group in ipairs(AURA_GROUPS) do
        p:Tab(group[2], function() return Config.auraGroup == group[1] end, function()
            Config.auraGroup = group[1]
            p:Refresh()
        end)
    end
    p:Columns(3)
    local on = path .. "@.enable"
    p:Slider("Position X", path .. "@.xOffset", -200, 200, 1, nil, nil, on)
    p:Slider("Position Y", path .. "@.yOffset", -150, 200, 1, nil, nil, on)
    p:Slider("Icon size", path .. "@.size", 8, 80, 1, nil, nil, on)
end

local function EditAuras(group) return function() BP.AuraManager:Open(group or Config.auraGroup) end end

Config:AddPage("auras", "Buffs and debuffs", function(p)
    Tabs(p, AURA_PAGES)
    p:Check("Show on enemies", "auras.enable")
    p:Check("Hide the permanent ones", "auras.hidePermanent", "On NPCs, pets and summons too.")
    p:Check("Without targeting them", "auras.fromLog", "From the combat log. The time left is an estimate, and it is missing until the aura has been seen once on a target. Enemies with the same name are told apart once each one has been your target or under the mouse.")
    AuraGroups(p, "auras.priority.")
    p:Button("Spells of this group", EditAuras(), "The same spells count on NPCs, pets and summons.")
    p:Button("Blacklist", EditAuras("blacklist"))
end)

Config:AddPage("aurasNPC", "Buffs and debuffs", function(p)
    Tabs(p, AURA_PAGES)
    p:Check("Show on enemy NPCs", "auras.units.npcTarget.enable", "Friendly NPCs follow this page too.")
    AuraGroups(p, "auras.npcPlaces.")
end, "auras")

Config:AddPage("aurasPets", "Buffs and debuffs", function(p)
    Tabs(p, AURA_PAGES)
    p:Check("On enemy pets and summons", "auras.units.enemyPet.enable")
    p:Check("On friendly pets and summons", "friendlyAuras.units.friendlyPet.enable")
    AuraGroups(p, "auras.petPlaces.")
end, "auras")

Config:AddPage("aurasAllies", "Buffs and debuffs", function(p)
    Tabs(p, AURA_PAGES)
    local cc = "friendlyAuras.cc."
    p:Header("Crowd control", "The position and the size count while it is not inside the class icon.")
    p:Check("Show crowd control", cc .. "enable", "The spells are those of the crowd control group of the enemies.")
    p:Check("Inside the class icon", cc .. "inClassIcon", "It covers the class icon while it lasts. If the ally has no class icon in sight, it goes to its own position.", cc .. "enable")
    p:Columns(3)
    p:Slider("Position X", cc .. "xOffset", -200, 200, 1, nil, nil, cc .. "enable")
    p:Slider("Position Y", cc .. "yOffset", -150, 200, 1, nil, nil, cc .. "enable")
    p:Slider("Icon size", cc .. "size", 8, 80, 1, nil, nil, cc .. "enable")
    p:Header("Spells you choose")
    p:Columns(2)
    p:Check("Show on allies", "friendlyAuras.enable")
    p:Break()
    p:Button("Spells and position", EditAuras("friendly"))
    p:Button("Blacklist", EditAuras("friendlyBlacklist"))
end, "auras")

Config:AddPage("cast", "Cast bar", function(p)
    p:Check("On enemies", Each("castbar.enable", "ENEMY_PLAYER", "ENEMY_NPC"))
    p:Check("On allies", Each("castbar.enable", "FRIENDLY_PLAYER", "FRIENDLY_NPC"))
    p:Check("On pets", "petCastBars.enable")
    p:Check("Only important pets", "petCastBars.importantOnly", "Warlock pets and the gargoyle.", "petCastBars.enable")
    local units = {"ENEMY_PLAYER", "FRIENDLY_PLAYER", "ENEMY_NPC", "FRIENDLY_NPC"}
    p:Header("Look")
    p:Slider("Height", Each("castbar.height", unpack(units)), 4, 24, 1)
    p:Slider("Icon size", Each("castbar.iconSize", unpack(units)), 8, 40, 1)
    p:Check("Show icon", Each("castbar.showIcon", unpack(units)))
    p:Check("Hide spell name", Each("castbar.hideSpellName", unpack(units)))
    p:Check("Hide time", Each("castbar.hideTime", unpack(units)))
    p:Header("Color")
    p:Color("Casting", "colors.castColor")
    p:Color("Cannot be interrupted", "colors.castProtectedColor")
    p:Color("Interrupted", "colors.castInterruptedColor")
end)

Config:AddPage("profile", "Profile", function(p)
    p:Header("Export and import", "Export: copy the text with Ctrl+C. Import: paste a text with Ctrl+V, then press Import. It replaces all your settings.")
    p:Columns(1)
    local edit = p:Edit()
    p:Columns(2)
    p:Button("Export", function()
        edit:SetText(BP:ExportProfile())
        edit:SetFocus()
        edit:HighlightText()
    end)
    p:Button("Import", function() Config:Import(edit:GetText()) end)
end)
