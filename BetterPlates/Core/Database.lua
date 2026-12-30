local BP = _G.BetterPlates

-- "where" was the only choice before each place had its own switch.
function BP:UpgradeProfile(nameplates)
    local db = nameplates.nameOnly
    if db.where == "ALWAYS" then
        for place in pairs(db.places) do db.places[place] = true end
    end
    db.where = nil
end

-- The allies used the list of the enemies before they had their own.
local function SplitPetLists(nameplates)
    nameplates.allyPetHideInstances = nameplates.petHideInstances
    for key, shown in pairs(nameplates.petShown) do nameplates.allyPetShown[key] = shown end
end

-- The same for a text from before the pets had switches for their auras.
local function SplitAuraSwitches(auras)
    for key, place in pairs(auras.petPlaces) do place.enable = auras.priority[key].enable end
    if auras.enable == false then auras.units.enemyPet.enable = false end
end

-- The NPCs used the switches, places and sizes of the enemy players.
local function SplitNPCAuras(auras)
    for key, place in pairs(auras.npcPlaces) do
        for field in pairs(place) do place[field] = auras.priority[key][field] end
    end
    if auras.enable == false then auras.units.npcTarget.enable = false end
end

function BP:InitializeDatabase()
    if type(BetterPlatesDB) ~= "table" then BetterPlatesDB = {} end
    local saved = BetterPlatesDB.profile
    saved = type(saved) == "table" and type(saved.nameplates) == "table" and saved.nameplates
    local older = saved
    local oneList = saved and saved.allyPetShown == nil
    saved = saved and saved.auras
    local sharedNPCs = type(saved) == "table" and saved.npcPlaces == nil
    -- The pets used the switches, places and sizes of the enemies: what they have not got of their own starts from there.
    local shared = {}
    local hadSwitches = type(saved) == "table" and type(saved.petPlaces) == "table" and type(saved.petPlaces.center) == "table"
        and saved.petPlaces.center.enable ~= nil
    if type(saved) == "table" then
        for key, place in pairs(self.Defaults.nameplates.auras.petPlaces) do
            local own = type(saved.petPlaces) == "table" and saved.petPlaces[key]
            for field in pairs(place) do
                if type(own) ~= "table" or own[field] == nil then shared[#shared + 1] = {key, field} end
            end
        end
    end
    -- A profile already in use keeps its look: what it lacks comes from the defaults it was made with.
    if older then self:MergeDefaults(self.SecondDefaults, older) end
    BetterPlatesDB.profile = self:MergeDefaults(self.Defaults, BetterPlatesDB.profile)
    self.db = BetterPlatesDB.profile
    local auras = self.db.nameplates.auras
    for _, at in ipairs(shared) do auras.petPlaces[at[1]][at[2]] = auras.priority[at[1]][at[2]] end
    -- "Show on enemies" switched the pets too, before their groups had switches.
    if type(saved) == "table" and saved.enable == false and not hadSwitches then auras.units.enemyPet.enable = false end
    if sharedNPCs then SplitNPCAuras(auras) end
    if oneList then SplitPetLists(self.db.nameplates) end
    self:UpgradeProfile(self.db.nameplates)
    if self.CompileAuraRules then self:CompileAuraRules() end
    self.debug = self.db.debug and true or false
end

-- Two addons drawing the same plates fight each other: offer to switch the others off.
local RIVALS = {"FruitPlates", "TidyPlates", "Kui_Nameplates", "Aloft"}

function BP:CheckRivals()
    local found = {}
    for _, name in ipairs(RIVALS) do
        if IsAddOnLoaded(name) then found[#found + 1] = name end
    end
    if #found == 0 then return end
    StaticPopupDialogs["BETTERPLATES_RIVALS"] = {
        text = self.L["%s also draws nameplates. Disable it and reload the interface?"],
        button1 = YES, button2 = NO,
        OnAccept = function()
            for _, name in ipairs(found) do DisableAddOn(name) end
            ReloadUI()
        end,
        timeout = 0, whileDead = 1, hideOnEscape = 1,
    }
    StaticPopup_Show("BETTERPLATES_RIVALS", table.concat(found, ", "))
end

BP:RegisterEvent("PLAYER_LOGIN", function() BP:CheckRivals() end)

local floor = math.floor

-- A profile as text: what differs from the defaults, in the format of LaykovUI/Serialize.lua.
-- The text comes from other people: it is parsed, never run.
-- A change of the defaults needs a new prefix, and the old values for the texts already out there.
-- BPP2 had one list of pets for both sides, and one set of switches for the auras of enemies and pets.
-- BPP3 had the second defaults, like both before it.
-- BPP4 had one set of switches and places for the auras of enemy players and NPCs, like all before it.
local PREFIX, NPC_PREFIX, SECOND_PREFIX, SHARED_PREFIX, FIRST_PREFIX = "BPP5:", "BPP4:", "BPP3:", "BPP2:", "BPP1:"

local function Write(v, out)
    local kind = type(v)
    if kind == "string" then out[#out + 1] = "s" .. #v .. ":" .. v
    elseif kind == "number" then out[#out + 1] = "n" .. string.format("%.10g", v) .. ";"
    elseif kind == "boolean" then out[#out + 1] = v and "T" or "F"
    elseif kind == "table" then
        out[#out + 1] = "{"
        for key, value in pairs(v) do Write(key, out); Write(value, out) end
        out[#out + 1] = "}"
    end
end

local function Read(s, i, depth)
    if depth > 12 then error("depth") end
    local c = s:sub(i, i)
    if c == "T" then return true, i + 1 end
    if c == "F" then return false, i + 1 end
    if c == "n" then
        local stop = s:find(";", i, true)
        local v = stop and tonumber(s:sub(i + 1, stop - 1))
        if not v or v ~= v or math.abs(v) == math.huge then error("number") end
        return v, stop + 1
    elseif c == "s" then
        local length, start = s:match("^(%d+):()", i + 1)
        length = tonumber(length)
        if not length or start + length - 1 > #s then error("string") end
        return s:sub(start, start + length - 1), start + length
    elseif c == "{" then
        local t = {}
        i = i + 1
        while s:sub(i, i) ~= "}" do
            local key, value
            key, i = Read(s, i, depth + 1)
            if type(key) == "table" then error("key") end
            value, i = Read(s, i, depth + 1)
            t[key] = value
        end
        return t, i + 1
    end
    error("token")   -- the end of a cut text too
end

local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local VALUE = {}
for i = 1, 64 do VALUE[B64:sub(i, i)] = i - 1 end

local function Encode(data)
    local out = {}
    for i = 1, #data, 3 do
        local a, b, c = data:byte(i, i + 2)
        local n = a * 65536 + (b or 0) * 256 + (c or 0)
        local function Char(at) return B64:sub(at + 1, at + 1) end
        out[#out + 1] = Char(floor(n / 262144)) .. Char(floor(n / 4096) % 64)
            .. (b and Char(floor(n / 64) % 64) or "=") .. (c and Char(n % 64) or "=")
    end
    return table.concat(out)
end

local function Decode(s)
    local out = {}
    for a, b, c, d in s:gsub("[^%w%+/=]", ""):gmatch("(.)(.)(.)(.)") do
        if not VALUE[a] or not VALUE[b] then error("base64") end
        local n = VALUE[a] * 262144 + VALUE[b] * 4096 + (VALUE[c] or 0) * 64 + (VALUE[d] or 0)
        out[#out + 1] = string.char(floor(n / 65536), floor(n / 256) % 256, n % 256):sub(1, c == "=" and 1 or d == "=" and 2 or 3)
    end
    return table.concat(out)
end

local function Difference(values, defaults)
    local out = {}
    for key, value in pairs(values) do
        local default = defaults[key]
        if type(value) == "table" and type(default) == "table" then
            value = Difference(value, default)
            if next(value) ~= nil then out[key] = value end
        elseif value ~= default then
            out[key] = value
        end
    end
    return out
end

-- A value of another type than the default would break the plates: the default stays.
local function DropWrongTypes(values, defaults)
    for key, value in pairs(values) do
        local default = defaults[key]
        if default ~= nil and type(value) ~= type(default) then
            values[key] = nil
        elseif type(default) == "table" then
            DropWrongTypes(value, default)
        end
    end
end

-- Rules of single spells have no default to compare with.
local RULE = {group = "string", priority = "number", effect = "table"}
local function DropBadRules(rules)
    for id, rule in pairs(rules) do
        if type(rule) ~= "table" then
            rules[id] = nil
        else
            for field, kind in pairs(RULE) do
                if type(rule[field]) ~= kind then rule[field] = nil end
            end
        end
    end
end

function BP:ExportProfile()
    local changes = Difference(self.db.nameplates, self.Defaults.nameplates)
    changes.enable = nil
    if changes.nameOnly then changes.nameOnly.previous = nil end   -- the state of this client, not a setting
    local out = {}
    Write(changes, out)
    return PREFIX .. Encode(table.concat(out))
end

-- The whole new profile, or nil when the text is not one.
function BP:ReadProfile(text)
    text = string.gsub(text or "", "%s", "")
    local prefix = text:sub(1, #PREFIX)
    if prefix ~= PREFIX and prefix ~= NPC_PREFIX and prefix ~= SECOND_PREFIX and prefix ~= SHARED_PREFIX and prefix ~= FIRST_PREFIX then return nil end
    local ok, profile = pcall(function()
        local raw = Decode(text:sub(#PREFIX + 1))
        local data, stop = Read(raw, 1, 0)
        if type(data) ~= "table" or stop ~= #raw + 1 then error("profile") end
        DropWrongTypes(data, self.Defaults.nameplates)
        if prefix == FIRST_PREFIX then data = self:MergeDefaults(self.FirstDefaults, data) end
        if prefix ~= PREFIX and prefix ~= NPC_PREFIX then data = self:MergeDefaults(self.SecondDefaults, data) end
        data = self:MergeDefaults(self.Defaults.nameplates, data)
        if prefix ~= PREFIX then SplitNPCAuras(data.auras) end
        if prefix == SHARED_PREFIX or prefix == FIRST_PREFIX then
            SplitPetLists(data)
            SplitAuraSwitches(data.auras)
        end
        self:UpgradeProfile(data)
        DropBadRules(data.auras.manager.overrides)
        DropBadRules(data.friendlyAuras.rules)
        return data
    end)
    return ok and profile or nil
end

function BP:UseProfile(profile)
    local current = self.db.nameplates
    profile.enable = current.enable
    profile.nameOnly.previous = current.nameOnly.previous
    self.db.nameplates = profile
    ReloadUI()
end
