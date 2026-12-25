local addonName = ...

local BP = _G.BetterPlates or {}
_G.BetterPlates = BP

BP.name = addonName or "BetterPlates"
BP.version = "1.0.0"
BP.modules = BP.modules or {}
BP.debug = false

BP.myclass = select(2, UnitClass("player"))
BP.mylevel = UnitLevel("player")
BP.myguid = UnitGUID("player")
BP.PixelMode = true
BP.mult = 1

BP.InversePoints = {
    TOP = "BOTTOM",
    BOTTOM = "TOP",
    LEFT = "RIGHT",
    RIGHT = "LEFT",
    TOPLEFT = "BOTTOMLEFT",
    TOPRIGHT = "BOTTOMRIGHT",
    BOTTOMLEFT = "TOPLEFT",
    BOTTOMRIGHT = "TOPRIGHT",
    CENTER = "CENTER",
}

BP.TexCoords = {0.08, 0.92, 0.08, 0.92}

BP.HealingClasses = {
    DRUID = true,
    PALADIN = true,
    PRIEST = true,
    SHAMAN = true,
}

function BP:Print(...)
    local out = {}
    for i = 1, select("#", ...) do
        out[i] = tostring(select(i, ...))
    end
    DEFAULT_CHAT_FRAME:AddMessage("|cff4db2ffBetterPlates:|r " .. table.concat(out, " "))
end

function BP:Debug(...)
    if self.debug then
        self:Print("[debug]", ...)
    end
end

function BP:RegisterModule(name, module)
    self.modules[name] = module
    module.name = name
    module.BP = self
    return module
end

function BP:GetModule(name)
    return self.modules[name]
end

function BP:CopyTable(src, dst)
    if type(src) ~= "table" then return src end
    dst = dst or {}
    for k, v in pairs(src) do
        if type(v) == "table" then
            dst[k] = self:CopyTable(v, type(dst[k]) == "table" and dst[k] or {})
        else
            dst[k] = v
        end
    end
    return dst
end

function BP:MergeDefaults(defaults, db)
    if type(defaults) ~= "table" then return db end
    db = type(db) == "table" and db or {}
    for k, v in pairs(defaults) do
        if type(v) == "table" then
            db[k] = self:MergeDefaults(v, db[k])
        elseif db[k] == nil then
            db[k] = v
        end
    end
    return db
end

BP.EventFrame = BP.EventFrame or CreateFrame("Frame", "BetterPlatesEventFrame")
BP.EventFrame.handlers = BP.EventFrame.handlers or {}

function BP:RegisterEvent(event, func)
    self.EventFrame:RegisterEvent(event)
    self.EventFrame.handlers[event] = self.EventFrame.handlers[event] or {}
    table.insert(self.EventFrame.handlers[event], func)
end

BP.EventFrame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        local loaded = ...
        if loaded == BP.name then
            BP:InitializeDatabase()
            BP:InitializeMedia()
            BP:InitializeSlash()
            if BP.RegisterBlizzardOptions then
                BP:RegisterBlizzardOptions()
            end
            local NP = BP:GetModule("NamePlates")
            if NP and NP.Initialize then
                NP:Initialize()
            end
            BP:Print("loaded. Options: /bplates")
        end
    end

    local list = BP.EventFrame.handlers[event]
    if list then
        for i = 1, #list do
            list[i](event, ...)
        end
    end
end)

BP.EventFrame:RegisterEvent("ADDON_LOADED")
