"""BetterPlates: the whole addon loaded in a mocked client. Run: py tests/better_plates.py (needs lupa)."""
import re
from pathlib import Path

from lupa.lua51 import LuaRuntime

ROOT = Path(__file__).parent.parent / "BetterPlates"
FILES = [l.strip().replace("\\", "/") for l in (ROOT / "BetterPlates.toc").read_text(encoding="utf-8").splitlines()
         if l.strip() and not l.startswith("#")]

CLIENT = r'''
now, combat, raid, cvars, shown = 100, false, 0, {nameplateShowFriends = "0"}, {}
local F = {}
-- Methods of a 3.3.5a widget; anything else is an error, as in the client.
for name in ([[SetFrameStrata SetToplevel SetClampedToScreen SetMovable RegisterForDrag StartMoving StopMovingOrSizing
    SetBackdrop SetBackdropColor SetBackdropBorderColor SetFont SetTextColor SetJustifyH SetJustifyV SetTexCoord SetVertexColor
    SetGradient SetGradientAlpha SetDesaturated SetBlendMode SetDrawLayer SetOrientation SetValueStep SetThumbTexture SetStatusBarColor
    SetStatusBarTexture EnableMouseWheel UnregisterEvent UnregisterAllEvents SetAutoFocus
    SetMaxLetters SetNormalTexture SetPushedTexture SetHighlightTexture SetDisabledTexture SetCheckedTexture RegisterForClicks Raise Lower
    SetShadowColor SetShadowOffset SetWordWrap SetNonSpaceWrap SetReverse SetCooldown SetTextInsets SetResizable SetMinResize SetMaxResize
    StartSizing SetFontObject SetNormalFontObject SetHighlightFontObject SetHitRectInsets HighlightText SetOwner AddLine SetSpacing
    SetRotatesTexture SetHorizontalScroll SetID SetDrawEdge SetUserPlaced SetNumeric SetFontString SetDisabledFontObject]]):gmatch("%S+") do F[name] = function() end end
local meta = {__index = function(t, k)
    if F[k] then return F[k] end
    if type(k) == "string" and (k:match("^Set%u") or k:match("^Get%u") or k:match("^Enable") or k:match("^Create")) then
        error("no such widget method: " .. k, 2) end
end}
local function New(kind, parent, name)
    local f = setmetatable({kind = kind, parent = parent, name = name, shown = true, scripts = {}, events = {}, kids = {},
        points = {}, w = 0, h = 0, level = parent and (parent.level or 0) + 1 or 0, value = 0, low = 0, high = 1}, meta)
    if parent and parent.kids then parent.kids[#parent.kids + 1] = f end
    if name then _G[name] = f end
    return f
end
function CreateFrame(kind, name, parent) return New(kind, parent, name) end
function F:CreateTexture(name) return New("Texture", self, name) end
function F:CreateFontString(name) return New("FontString", self, name) end
function F:GetObjectType() return self.kind end
function F:IsObjectType(k) return self.kind == k end
function F:GetName() return self.name end
function F:GetParent() return self.parent end
function F:SetParent(p) self.parent = p end
function F:SetScript(k, f) self.scripts[k] = f end
function F:GetScript(k) return self.scripts[k] end
function F:HookScript(k, f) local old = self.scripts[k]; self.scripts[k] = function(...) if old then old(...) end f(...) end end
function F:RegisterEvent(e) self.events[e] = true end
function F:IsEventRegistered(e) return self.events[e] end
function F:Show() if not self.shown then self.shown = true; if self.scripts.OnShow then self.scripts.OnShow(self) end end end
function F:Hide() if self.shown then self.shown = false; if self.scripts.OnHide then self.scripts.OnHide(self) end end end
function F:IsShown() return self.shown and 1 or nil end
function F:IsVisible() return self.shown and (not self.parent or not self.parent.IsVisible or self.parent:IsVisible()) and 1 or nil end
function F:SetWidth(w) assert(type(w) == "number"); self.w = w end
function F:SetHeight(h) assert(type(h) == "number"); self.h = h end
function F:SetSize(w, h) self.w, self.h = w, h end
function F:GetWidth() return self.w end
function F:GetHeight() return self.h end
function F:GetStringWidth() return #(self.text or "") * 6 end
function F:GetStringHeight() return 12 end
function F:SetPoint(...) self.points[#self.points + 1] = {...} end
function F:SetAllPoints() end
function F:ClearAllPoints() self.points = {} end
function F:GetNumPoints() return #self.points end
function F:GetPoint(i) local p = self.points[i or 1]; if p then return unpack(p) end end
function F:GetCenter() return 0, 0 end
function F:GetLeft() return 0 end
function F:GetRight() return 0 end
function F:GetTop() return 0 end
function F:GetBottom() return 0 end
function F:SetClampRectInsets(...) self.insets = {...} end
function F:SetClampedToScreen(v) self.clamp = v end
function F:SetFrameLevel(l) self.level = l end
function F:GetFrameLevel() return self.level end
function F:GetFrameStrata() return "BACKGROUND" end
function F:SetAlpha(a) self.alpha = a end
function F:GetAlpha() return self.alpha or 1 end
function F:SetScale(s) assert(s > 0); self.scale = s end
function F:GetScale() return self.scale or 1 end
F.GetEffectiveScale = F.GetScale
function F:EnableMouse(v) self.mouse = v end
function F:IsMouseEnabled() return self.mouse end
function F:Enable() self.disabled = nil end
function F:Disable() self.disabled = true end
function F:IsEnabled() return not self.disabled end
function F:SetText(t) self.text = t; if self.kind == "EditBox" and self.scripts.OnTextChanged then self.scripts.OnTextChanged(self) end end
function F:GetText() return self.text end
function F:SetFormattedText(f, ...) self.text = f:format(...) end
function F:GetFont() return "font", 12, "" end
function F:GetTextColor() return 1, 1, 1, 1 end
function F:SetTexture(t) self.tex = t end
function F:GetTexture() return self.tex end
function F:GetVertexColor() return 1, 1, 1, 1 end
function F:GetTexCoord() return 0, 1, 0, 1 end
function F:GetThumbTexture() self.thumb = self.thumb or New("Texture", self); return self.thumb end
function F:GetStatusBarTexture() self.sb = self.sb or New("Texture", self); return self.sb end
function F:GetStatusBarColor() return self.r or 1, self.g or 0, self.b or 0, 1 end
function F:SetStatusBarColor(r, g, b) self.r, self.g, self.b = r, g, b end
function F:SetMinMaxValues(a, b) self.low, self.high = a, b end
function F:GetMinMaxValues() return self.low, self.high end
function F:SetValue(v) self.value = v; if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, v) end end
function F:GetValue() return self.value end
function F:SetChecked(v) self.checked = v end
function F:GetChecked() return self.checked end
function F:HasFocus() return false end
function F:SetFocus() self.focus = true; if self.scripts.OnEditFocusGained then self.scripts.OnEditFocusGained(self) end end
function F:ClearFocus() if self.focus then self.focus = nil; if self.scripts.OnEditFocusLost then self.scripts.OnEditFocusLost(self) end end end
function F:SetScrollChild(c) self.child = c end
function F:GetScrollChild() return self.child end
function F:SetVerticalScroll(v) self.scrolled = v end
function F:GetVerticalScroll() return self.scrolled or 0 end
function F:GetRegions() local r = {}; for _, k in ipairs(self.kids) do if k.kind == "Texture" or k.kind == "FontString" then r[#r + 1] = k end end return unpack(r) end
function F:GetChildren() local r = {}; for _, k in ipairs(self.kids) do if k.kind ~= "Texture" and k.kind ~= "FontString" then r[#r + 1] = k end end return unpack(r) end
function F:GetNumChildren() return select("#", self:GetChildren()) end
function F:GetNumRegions() return select("#", self:GetRegions()) end

UIParent, WorldFrame = New("Frame", nil, "UIParent"), New("Frame", nil, "WorldFrame")
UIParent.w, UIParent.h, WorldFrame.w, WorldFrame.h = 1365, 768, 1365, 768
DEFAULT_CHAT_FRAME = {AddMessage = function() end}
GameTooltip, ColorPickerFrame, InterfaceOptionsFrame = New("GameTooltip"), New("Frame"), New("Frame")
function ColorPickerFrame:GetColorRGB() return self.cr, self.cg, self.cb end
function ColorPickerFrame:SetColorRGB(r, g, b) self.cr, self.cg, self.cb = r, g, b; if self.func then self.func() end end
UISpecialFrames, SlashCmdList, StaticPopupDialogs, YES, NO = {}, {}, {}, "Yes", "No"
function InterfaceOptions_AddCategory(p) category = p end
popups = {}
function StaticPopup_Show(which) popup = which; popups[which] = true end
function CloseDropDownMenus() end
function IsMouseButtonDown() return false end
function MouseIsOver() return false end
function ReloadUI() reloaded = true end
function IsAddOnLoaded(n) return n == rival end
function DisableAddOn(n) disabled = n end
tinsert, tremove, wipe = table.insert, table.remove, function(t) for k in pairs(t) do t[k] = nil end return t end
floor, ceil, min, max, abs, format, strmatch, strlower, strfind, strsub, gsub = math.floor, math.ceil, math.min, math.max, math.abs, string.format, string.match, string.lower, string.find, string.sub, string.gsub
sort = table.sort
hooksecurefunc = function() end
local function Bits(f) return function(a, b) local r, p = 0, 1; while a > 0 or b > 0 do if f(a % 2, b % 2) then r = r + p end; a, b, p = math.floor(a / 2), math.floor(b / 2), p * 2 end return r end end
bit = {band = Bits(function(a, b) return a + b == 2 end), bor = Bits(function(a, b) return a + b > 0 end)}
function GetTime() return now end
function GetLocale() return locale end
function InCombatLockdown() return combat end
function GetNumRaidMembers() return raid end
function GetNumPartyMembers() return 0 end
function GetCVar(n) return cvars[n] or "0" end
function SetCVar(n, v) cvars[n] = v end
function GetSpellInfo(id) if type(id) == "number" then return (spells[id] or "spell" .. id), "", "icon" .. id, 0, false, 0, castTime[id] or 0 end end
castTime = {[51963] = 2000, [6358] = 1500, [116] = 2500}
spells = {[55342] = "Mirror Image", [51533] = "Feral Spirit"}
function GetSpellTexture() return "tex" end
function UnitClass() return "Mage", "MAGE" end
function UnitLevel() return 80 end
function UnitGUID(u) return "0x1" .. tostring(u) end
function IsInInstance() if instance then return 1, instance end return next(arena) and 1, next(arena) and "arena" or "none" end
function GetRealZoneText() return "x" end
function IsResting() return nil end
-- target: {name, player, reaction}. The files keep these functions in locals: they must be complete from the start.
arena = {}   -- arena1 = name...
function UnitExists(u) return (u == "target" and target or u == "player" or arena[u]) and 1 or nil end
function UnitName(u) if u == "player" then return "Me" elseif u == "target" and target then return target.name end return arena[u] end
function UnitIsPlayer(u) if u == "target" and target then return target.player end return arena[u] and 1 end
function UnitReaction(_, u) if u == "target" and target then return target.reaction end return arena[u] and 2 end
function UnitHealth(u) return u == "target" and target and 20000 or 0 end
UnitHealthMax = UnitHealth
function UnitIsFriend(_, u) return (UnitReaction(_, u) or 0) >= 5 and 1 or nil end
function GetPlayerFacing() return 0 end
for name in ([[UnitIsUnit UnitAffectingCombat UnitCanAttack UnitAura UnitBuff UnitDebuff
    UnitCastingInfo UnitChannelInfo UnitClassification UnitCreatureType UnitCreatureFamily UnitIsFriend UnitIsEnemy UnitInRaid UnitInParty
    UnitPlayerControlled GetRaidTargetIndex SetRaidTargetIconTexture GetBattlefieldStatus GetNumArenaOpponents GetQuestDifficultyColor
    IsActiveBattlefieldArena UnitIsDead UnitPlayerOrPetInParty UnitPlayerOrPetInRaid GetGuildInfo GetMouseFocus GetSpellLink]]):gmatch("%S+") do _G[name] = _G[name] or function() end end
RAID_CLASS_COLORS = {}
for _, c in ipairs{"MAGE", "PRIEST", "WARRIOR", "PALADIN", "ROGUE", "DRUID", "SHAMAN", "WARLOCK", "HUNTER", "DEATHKNIGHT"} do RAID_CLASS_COLORS[c] = {r = .1, g = .2, b = .3} end
CLASS_ICON_TCOORDS = {}
function RunScript() end
'''


def client(locale="enUS", before=""):
    lua = LuaRuntime()
    lua.execute("locale = '%s'" % locale)
    lua.execute(CLIENT)
    lua.execute(before)
    load = lua.eval("function(src, name) return assert(loadstring(src, '@' .. name)) end")
    for name in FILES:
        load((ROOT / name).read_text(encoding="utf-8-sig"), name)("BetterPlates", lua.table())
    lua.execute(r'''
BP = BetterPlates; NP = BP:GetModule("NamePlates")
function fire(event, ...) BP.EventFrame.scripts.OnEvent(BP.EventFrame, event, ...) end
fire("ADDON_LOADED", "BetterPlates"); fire("PLAYER_LOGIN")
db = BP.db.nameplates; Config = BP.Config
''')
    return lua


# Every file named in the toc and every picture named in the code exist.
for name in FILES:
    assert (ROOT / name).is_file(), name
media = {p.relative_to(ROOT).as_posix().lower() for p in (ROOT / "Media").rglob("*") if p.is_file()}
for path in re.findall(r"BetterPlates\\(Media\\[\w\\]+\.\w+)", "".join((ROOT / f).read_text(encoding="utf-8-sig") for f in FILES)):
    assert path.replace("\\", "/").lower() in media, path

# --- Options: every page builds, every widget reads a real setting and writes it back.
lua = client()
lua.execute(r'''
local get = Config.Get
function Config:Get(path) local v = get(self, path); assert(v ~= nil or path:match("arenaNumber"), "no such setting: " .. path); return v end
SlashCmdList.BETTERPLATES("")
assert(Config.window:IsShown())
for _, info in ipairs(Config.order) do
    Config:Select(info.key)
    local page = Config.current
    assert(#page.widgets > 0 and page.body.h > 0)
    for _, w in ipairs(page.widgets) do
        if w.slider then
            w.slider.scripts.OnValueChanged(w.slider, w.slider.low); w.slider.scripts.OnValueChanged(w.slider, w.slider.high)
        elseif w.kind == "Button" and w.scripts.OnClick then w.scripts.OnClick(w); w.scripts.OnClick(w)
            if ColorPickerFrame.func then ColorPickerFrame:SetColorRGB(.5, .6, .7); ColorPickerFrame.cancelFunc(); ColorPickerFrame.func = nil end
        elseif w.button then
            assert(w.button.label.text ~= "", info.key .. ": a choice with an unknown value")
            w.button.scripts.OnClick(w.button)
            local menu = BP.AuraManager.menu
            if menu and menu:IsShown() then menu.rows[1].scripts.OnClick(menu.rows[1]) end
        end
    end
end
assert(popups.BETTERPLATES_RESET and popups.BETTERPLATES_IMPORT and not Config.window:IsShown())
BetterPlatesDB.x = 1; StaticPopupDialogs.BETTERPLATES_RESET.OnAccept(); assert(BetterPlatesDB == nil and reloaded)
''')

# A switch that is off dims what depends on it.
lua = client()
lua.execute(r'''
Config:Toggle(); Config:Select("raid")
local size; for _, w in ipairs(Config.current.widgets) do if w.needs and w.button then size = w end end
assert(size.alpha < 1 and size.button.mouse == false)
Config:Set("nameOnly.enable", true); assert(size.alpha == 1 and size.button.mouse == true)
''')

# The name of the allies in class color, seen on the preview.
lua.execute(r'''
Config:Select("friendly")
local name, class = Config.preview.plates[1].frame.Name, RAID_CLASS_COLORS.PRIEST
assert(name._bpR == 1 and name._bpG == 1, "white by default")
Config:Set("units.FRIENDLY_PLAYER.name.inheritPlateColor", true)
assert(name._bpR == class.r and name._bpG == class.g and name._bpB == class.b)
Config:Set("units.FRIENDLY_PLAYER.name.inheritPlateColor", false); assert(name._bpR == 1)
''')

# --- Profiles as text.
lua = client()
text = lua.eval(r'''(function()
    db.scale.ENEMY_NPC, db.totems.showFriendly, db.enable, db.nameOnly.previous = 0.55, false, false, "1"
    db.friendlyAuras.blacklist.names["ñ|;:{}"] = true
    BP:EditAuraRules({12345}, {group = "left", priority = 7, effect = {kind = "glow", size = 1, color = {1, 0.5, 0}}})
    return BP:ExportProfile()
end)()''')
assert len(text) < 600, "only what was changed"
lua = client()
lua.globals().text = text
lua.globals().encode = lambda raw: "BPP1:" + __import__("base64").b64encode(raw.encode()).decode()
lua.execute(r'''
Config:Toggle(); Config:Select("profile")
local edit, export, import = unpack(Config.current.widgets)
local before = db
for _, bad in ipairs({"", "hello", "BPP1:", "BPP1:????", text:sub(1, -9), "BPP1:" .. text, encode("T"), encode("{s1:an1e999;}"), encode(("{T"):rep(5000))}) do
    edit:SetText(bad); import.button.scripts.OnClick(); assert(popup == nil, "taken as a profile: " .. bad:sub(1, 20))
end
edit:SetText(" " .. text:sub(1, 50) .. "\n" .. text:sub(51)); import.button.scripts.OnClick()
assert(popup == "BETTERPLATES_IMPORT" and BP.db.nameplates == before, "nothing changes before the answer")
db.nameOnly.previous = "0"
StaticPopupDialogs[popup].OnAccept(); assert(reloaded)
db = BetterPlatesDB.profile.nameplates
assert(db.scale.ENEMY_NPC == 0.55 and db.scale.ENEMY_PET == 0.8 and db.totems.showFriendly == false)
assert(db.enable == true and db.nameOnly.previous == "0", "the state of this client is kept")
assert(db.friendlyAuras.blacklist.names["ñ|;:{}"])
BP:CompileAuraRules(); assert(BP.AuraRules[12345].group == "left" and BP.AuraRules[12345].effect.color[2] == 0.5)
assert(BP:ExportProfile() ~= "" and BP:ReadProfile(BP:ExportProfile()).scale.ENEMY_NPC == 0.55)
local odd = BP:ReadProfile(encode("{s5:scaleT" .. "s6:stackVs1:x" .. "s13:friendlyAuras{s5:rules{n1;Tn2;{s6:effectT}}}}"))
assert(odd.scale.ENEMY_NPC == BP.Defaults.nameplates.scale.ENEMY_NPC and odd.stackV == 1.1, "wrong types fall back")
assert(odd.friendlyAuras.rules[1] == nil and odd.friendlyAuras.rules[2].effect == nil)
''')

# --- Example auras on the preview.
lua = client()
lua.execute(r'''
Config:Toggle(); Config:Select("pets")
local paw = Config.preview.plates[1].frame.ClassIcon
local _, _, _, x, y = paw:GetPoint()
Config:Set("icons.classIcons.petXOffset", 7); Config:Set("icons.classIcons.petYOffset", -5)
local _, _, _, x2, y2 = paw:GetPoint(); assert(x2 - x == 7 and y2 - y == -5, "the pet icon moves")
Config:Select("auras")
local enemy, ally, pet = Config.preview.plates[1].frame.Auras, Config.preview.plates[2].frame.Auras, Config.preview.plates[3].frame.Auras
local function count(icons) local n = 0; for _, icon in ipairs(icons) do if icon:IsVisible() then n = n + 1 end end return n end
local function groups() return count(enemy.priorityCenterIcons) .. count(enemy.priorityLeftIcons) .. count(enemy.priorityRightIcons) .. count(enemy.priorityBottomIcons) .. count(ally.friendlyIcons) end
assert(groups() == "11130", groups())
Config:Set("friendlyAuras.enable", true); assert(groups() == "11134", groups())
Config:Set("auras.priority.center.enable", false); assert(groups() == "01134"); Config:Set("auras.priority.center.enable", true)
local kick = enemy.priorityLeftIcons[1]
for key, icons in pairs({center = enemy.priorityCenterIcons, left = enemy.priorityLeftIcons, right = enemy.priorityRightIcons, bottom = enemy.priorityBottomIcons}) do
    local path = "auras.priority." .. key .. "."
    local _, _, _, x, y = icons[1]:GetPoint()
    Config:Set(path .. "xOffset", Config:Get(path .. "xOffset") + 7); Config:Set(path .. "yOffset", Config:Get(path .. "yOffset") - 5)
    local _, _, _, x2, y2 = icons[1]:GetPoint(); assert(x2 - x == 7 and y2 - y == -5, key .. " moves")
end
now = now + 5; kick.scripts.OnUpdate(kick, 1); assert(groups() == "11134" and kick.expiration > now, "starts again when it runs out")
assert(count(pet.priorityCenterIcons) == 1 and count(pet.priorityBottomIcons) == 3 and count(pet.friendlyIcons) == 0)
Config:Set("friendlyAuras.units.friendlyPet.enable", false); assert(count(pet.priorityCenterIcons) == 0)
Config:Set("friendlyAuras.units.friendlyPet.enable", true)
Config:Set("auras.enable", false); assert(groups():sub(1, 4) == "0000" and count(pet.priorityCenterIcons) == 1); Config:Set("auras.enable", true)
Config:Select("general"); assert(groups() == "00000", "only on its page"); Config:Select("auras"); assert(groups() == "11134")
''')

STOCK = r'''
local function stock(name, r, g, b, x, health)
    local p = CreateFrame("Frame", nil, WorldFrame); p.w, p.h = 120, 40; p:SetPoint("CENTER", WorldFrame, "BOTTOMLEFT", x, 300)
    local bar, cast = CreateFrame("StatusBar", nil, p), CreateFrame("StatusBar", nil, p); cast.shown = false
    bar:SetStatusBarColor(r, g, b); bar.low, bar.high, bar.value = 0, health or 20000, health or 20000
    for i = 1, 11 do
        local kind = (i == 7 or i == 8) and "CreateFontString" or "CreateTexture"
        local region = p[kind](p)
        if i == 1 then region.tex = [[Interface\TargetingFrame\UI-TargetingFrame-Flash]] end
        if i == 1 or i == 6 or i >= 9 then region.shown = false end
        if i == 7 then region.text = name elseif i == 8 then region.text = "80" end
    end
    return p
end
local function frames(n) for _ = 1, n or 40 do now = now + 0.05; NP.Driver.scripts.OnUpdate(NP.Driver, 0.05) end end
'''

# --- Auras on your own pet, not targeted, with "Show on allies" off.
lua = client(before=r'''
petAuras = {{"Polymorph", 118}, {"Fortitude", 1}}
local exists, name = UnitExists, UnitName
function UnitExists(u) if u == "pet" then return 1 end return exists(u) end
function UnitName(u) if u == "pet" then return "Rex" end return name(u) end
function UnitIsUnit(a, b) return a == b end
function UnitDebuff(u, i) local a = u == "pet" and petAuras[i]; if a then return a[1], "", "icon", 0, "Magic", 20, now + 20, "arena1", nil, nil, a[2] end end
''')
lua.execute(STOCK + r'''
local rex = stock("Rex", 0, 1, 0, 100); frames()
local function shown() local n = 0; for _, i in ipairs(rex.UnitFrame.Auras.priorityCenterIcons) do if i:IsVisible() then n = n + 1 end end return n end
assert(rex.UnitFrame.UnitType == "FRIENDLY_PET" and rex.UnitFrame.unit == "pet" and not db.friendlyAuras.enable)
assert(shown() == 1, "crowd control on your pet")
NP.Driver.scripts.OnEvent(NP.Driver, "COMBAT_LOG_EVENT_UNFILTERED", now, "SPELL_INTERRUPT", "0x9", "Foe", 0x548, UnitGUID("pet"), "Rex", 0x1111, 57994, "Wind Shear", 8, 1, "x", 32)
assert(rex.UnitFrame.Auras.priorityLeftIcons[1]:IsVisible(), "interrupted")
petAuras = {}; NP.Driver.scripts.OnEvent(NP.Driver, "UNIT_AURA", "pet"); frames(2); assert(shown() == 0)
petAuras = {{"Polymorph", 118}}; Config:Set("friendlyAuras.units.friendlyPet.enable", false); frames(2); assert(shown() == 0, "switched off")
Config:Set({"auras.enable"}, false); Config:Set("friendlyAuras.units.friendlyPet.enable", true); frames(2); assert(shown() == 1, "needs no other switch")
''')

# --- An arena team is a raid group for the client, but its plates stay whole.
lua = client()
lua.execute(r'''
raid = 2; db.nameOnly.enable = true; cvars.nameplateShowFriends = "1"
NP:PLAYER_ENTERING_WORLD(); assert(NP.nameOnlyActive, "raid")
arena = {arena1 = "Foe"}; NP:PLAYER_ENTERING_WORLD(); assert(not NP.nameOnlyActive and cvars.nameplateShowFriends == "1", "arena")
db.nameOnly.where = "ALWAYS"; NP:UpdateNameOnly(); assert(NP.nameOnlyActive, "always means always")
''')

# --- Minions, mirror images, pets.
lua = client()
lua.execute(r'''
local function plate(name, kind, health)
    return {UnitName = name, UnitType = kind, UnitReaction = 2, oldHealthBar = {GetMinMaxValues = function() return 0, health or 20000 end, GetValue = function() return health or 20000 end}}
end
assert(NP:GetMinion(plate("Ebon Gargoyle", "ENEMY_NPC")) == "GARGOYLE")
assert(NP:GetPlateScale(plate("Ebon Gargoyle", "ENEMY_NPC")) == db.minions.GARGOYLE)
assert(NP:GetPlateScale(plate("Boar", "ENEMY_NPC")) == db.scale.ENEMY_NPC)
assert(not NP:GetMinion(plate("Viper", "ENEMY_PLAYER")), "a player may be called like a snake")
assert(NP:GetPetIcon(plate("Boar", "ENEMY_PET")):match("PET.tga"))
assert(NP:GetPetIcon(plate("Ebon Gargoyle", "ENEMY_NPC")) == "icon49206")
assert(not NP:GetPetIcon(plate("Boar", "ENEMY_NPC")))
db.icons.classIcons.pet = false; assert(not NP:GetPetIcon(plate("Boar", "ENEMY_PET"))); db.icons.classIcons.pet = true

assert(not NP:GetMinion(plate("Frosty", "ENEMY_NPC", 3000)))
NP:LearnFromLog("SPELL_CAST_SUCCESS", "Frosty-Realm", 0x548, nil, "Mirror Image")
assert(NP:GetMinion(plate("Frosty", "ENEMY_NPC", 3000)) == "MIRROR_IMAGE")
assert(NP:GetMinion(plate("Frosty", "ENEMY_PLAYER", 3000)) == "MIRROR_IMAGE")
assert(not NP:GetMinion(plate("Frosty", "ENEMY_PLAYER", 21000)), "the mage itself")
assert(not NP:GetMinion(plate("Frosty", "ENEMY_PLAYER", 100)), "health as a percentage says nothing")
now = now + 60; assert(not NP:GetMinion(plate("Frosty", "ENEMY_NPC", 3000)), "the images are gone")

NP:LearnFromLog("SPELL_SUMMON", "Shammy", 0x548, "Lobo espiritual", "Feral Spirit")
assert(NP:GetMinion(plate("Lobo espiritual", "ENEMY_NPC")) == "SPIRIT_WOLF", "learned from the log")
NP:LearnFromLog("SPELL_DAMAGE", "Rex", 0x1000 + 0x100 + 0x40, "Me", "Bite"); assert(NP.PetNameToType.Rex == "ENEMY_PET")
''')

# --- Totems: allies and enemies apart, and the list.
lua.execute(r'''
local function totem(kind, reaction) return {UnitName = "Tremor Totem", UnitType = kind, UnitReaction = reaction} end
local foe, friend = totem("ENEMY_NPC", 2), totem("FRIENDLY_NPC", 5)
assert(NP:IsTotemAllowed(foe) and NP:IsTotemAllowed(friend))
db.totems.showFriendly = false; assert(NP:IsTotemAllowed(foe) and not NP:IsTotemAllowed(friend))
NP:UpdateCVars(); assert(cvars.nameplateShowEnemyTotems == "1" and cvars.nameplateShowFriendlyTotems == "0")
db.totems.showFriendly, db.totems.showEnemy = true, false; assert(not NP:IsTotemAllowed(foe) and NP:IsTotemAllowed(friend))
db.totems.showEnemy = true
''')

# --- Name only.
lua.execute(r'''
assert(BP:ShadeName("Anduin", 100, 100) == "Anduin")
assert(BP:ShadeName("Anduin", 50, 100) == "And|cff666666uin|r")
assert(BP:ShadeName("Ñoño", 50, 100) == "Ño|cff666666ño|r", "never through a letter")
assert(BP:ShadeName("Anduin", 0, 100) == "|cff666666Anduin|r")
cvars.nameplateShowFriends = "0"
db.nameOnly.enable = true; NP:UpdateNameOnly(); assert(not NP.nameOnlyActive and cvars.nameplateShowFriends == "0", "not in a raid")
raid = 10; NP:UpdateNameOnly(); assert(NP.nameOnlyActive and cvars.nameplateShowFriends == "1")
assert(NP:GetLayoutUnitType({UnitType = "FRIENDLY_PLAYER"}) == "NAME_ONLY")
assert(NP:GetLayoutUnitType({UnitType = "FRIENDLY_PLAYER", isTarget = true}) == "FRIENDLY_PLAYER")
assert(NP:GetLayoutUnitType({UnitType = "ENEMY_PLAYER"}) == "ENEMY_PLAYER")
NP:UpdateNameOnly(); raid = 0; NP:UpdateNameOnly(); assert(not NP.nameOnlyActive and cvars.nameplateShowFriends == "0", "back to how it was")
''')

# --- Stacking: the lower plate stays, the other goes up over it, and comes back.
lua.execute(r'''
db.motionType = "RETAIL"
NP.VisiblePlates = {}
local function plate(id, x, y)
    local p = CreateFrame("Frame"); p.w, p.h = 100, 40; p:SetPoint("CENTER", WorldFrame, "BOTTOMLEFT", x, y)
    local f = {plateID = id, UnitType = "ENEMY_PLAYER", UnitReaction = 2, GetParent = function() return p end}
    NP.VisiblePlates[f] = true
    return p, f
end
local low, lowF = plate(1, 500, 300); local high, highF = plate(2, 510, 305); local far = plate(3, 900, 300)
for _ = 1, 200 do NP:UpdateStacking(0.02) end
assert(not low.clamp and not far.clamp and high.clamp)
local h = db.units.ENEMY_PLAYER.health.height + 16
local bottom = -high.insets[4]
assert(math.abs(bottom - (280 + h * 1.1)) < 1, bottom)
assert(high.insets[1] == 50 and high.insets[2] == -50, "never held at the sides of the screen")
high.points = {{"CENTER", WorldFrame, "BOTTOMLEFT", 900, 500}}
for _ = 1, 200 do NP:UpdateStacking(0.02) end
assert(high.clamp == false, "free again")
db.motionType = "OVERLAP"; high.points = {{"CENTER", WorldFrame, "BOTTOMLEFT", 510, 305}}
for _ = 1, 5 do NP:UpdateStacking(0.02) end
assert(not high.clamp)
''')

# --- Stock plates of the client taken over, from the first frame to the options changing under them.
lua = client()
lua.execute(STOCK + r'''
local boar, gargoyle, tremor, tide, ally = stock("Boar", 1, 0, 0, 100, 9000), stock("Ebon Gargoyle", 1, 0, 0, 300, 9000),
    stock("Tremor Totem", 1, 0, 0, 500, 5), stock("Mana Tide Totem", 0, 1, 0, 700, 5), stock("Anduin", 0, 0, 1, 900)
frames()
for _, p in ipairs({boar, gargoyle, tremor, tide, ally}) do assert(NP.VisiblePlates[p.UnitFrame], "not taken over") end
assert(boar.UnitFrame.scale == db.scale.ENEMY_NPC and gargoyle.UnitFrame.scale == db.minions.GARGOYLE)
assert(gargoyle.w < boar.w, "the click area shrinks too")
assert(gargoyle.UnitFrame.ClassIcon:IsShown() and not boar.UnitFrame.ClassIcon:IsShown())
assert(tremor.UnitFrame.showTotemIcon and tremor.UnitFrame.Health:IsShown() and tide.UnitFrame.showTotemIcon)

Config:Set("totems.showFriendly", false); frames()
assert(tremor.UnitFrame.showTotemIcon and tremor.w > 20)
assert(not tide.UnitFrame.showTotemIcon and not tide.UnitFrame.Health:IsShown() and tide.w < 1, "friendly totem gone, clicks included")
Config:Set("totems.selected.TREMOR", false); frames()
assert(not tremor.UnitFrame.showTotemIcon and tremor.w < 1)
Config:Set({"totems.showFriendly", "totems.selected.TREMOR"}, true); frames()
assert(tremor.UnitFrame.showTotemIcon and tide.UnitFrame.showTotemIcon)
Config:Set("minions.GARGOYLE", 0.4); frames(); assert(gargoyle.UnitFrame.scale == 0.4)

-- NPCs as names, by reaction; summons and players are left alone.
local wolf, keeper = stock("Wolf", 1, 1, 0, 600, 9000), stock("Keeper", 0, 1, 0, 800, 9000)
local function bars() frames(); local t = ""; for _, p in ipairs({boar, wolf, keeper, gargoyle, ally}) do t = t .. (p.UnitFrame.Health:IsShown() and "1" or "0"); assert(p.UnitFrame.Name:IsShown() or p == gargoyle) end return t end
assert(bars() == "11111", bars())
Config:Set("nameOnly.hostileNPC", true); assert(bars() == "01111", bars())
Config:Set("nameOnly.neutralNPC", true); assert(bars() == "00111", bars())
Config:Set("nameOnly.friendlyNPC", true); assert(bars() == "00011", bars())
Config:Set("clickThrough.friendly", true); assert(boar.w > 20 and keeper.w < 1, "a hostile name is no friendly plate")
Config:Set({"nameOnly.hostileNPC", "nameOnly.neutralNPC", "nameOnly.friendlyNPC", "clickThrough.friendly"}, false); assert(bars() == "11111")

-- Pets and summons chosen one by one.
Config:Set("petShown.GARGOYLE", false)
assert(not gargoyle.UnitFrame:IsShown() and gargoyle.w < 1 and boar.UnitFrame:IsShown(), "hidden at once, clicks included")
frames(); assert(not gargoyle.UnitFrame:IsShown() and gargoyle.w < 1)
Config:Set("petShown.GARGOYLE", true); frames(); assert(gargoyle.UnitFrame:IsShown() and gargoyle.w > 10)
local function enter(kind) instance = kind; NP:PLAYER_ENTERING_WORLD(); frames() end
enter("raid"); assert(gargoyle.UnitFrame:IsShown(), "off by default")
Config:Set("petHideInstances", true); frames(); assert(not gargoyle.UnitFrame:IsShown() and gargoyle.w < 1 and boar.UnitFrame:IsShown(), "raid")
enter("party"); assert(not gargoyle.UnitFrame:IsShown(), "dungeon")
enter("pvp"); assert(gargoyle.UnitFrame:IsShown() and gargoyle.w > 10, "battleground")
enter("raid"); enter(nil); assert(gargoyle.UnitFrame:IsShown(), "outside"); Config:Set("petHideInstances", false)
local rex, zhar = stock("Rex", 1, 0, 0, 200, 9000), stock("Zhar", 1, 0, 0, 400, 9000)
Config:Set("petShown.HUNTER_PET", false); Config:Set("petShown.FELHUNTER", false); frames()
assert(rex.UnitFrame:IsShown() and zhar.UnitFrame:IsShown(), "kind not known yet")
local HOSTILE_PET = 0x1000 + 0x100 + 0x40
local function log(...) NP:COMBAT_LOG_EVENT_UNFILTERED("COMBAT_LOG_EVENT_UNFILTERED", 0, ...) end
log("SPELL_DAMAGE", "0x2", "Rex", HOSTILE_PET, "0x1", "Me", 0, 17253, "spell17253"); frames()
assert(not rex.UnitFrame:IsShown() and rex.w < 1 and zhar.UnitFrame:IsShown())
log("SPELL_SUMMON", "0x3", "Lock", 0x548, "0x4", "Zhar", 0, 691, "spell691"); frames()
assert(not zhar.UnitFrame:IsShown())
rex:Hide(); select(7, rex:GetRegions()).text = "Murloc"; rex:Show(); NP.OnShow(rex); frames()
assert(rex.UnitFrame:IsShown() and rex.w > 20, "the plate goes to another unit")
combat = true; Config:Set("petShown.FELHUNTER", true); frames(); assert(zhar.UnitFrame:IsShown())
combat = false; NP:PLAYER_REGEN_ENABLED(); assert(zhar.w > 20)
local function icon(p) for _, k in ipairs(p.UnitFrame.ClassIcon.kids) do if k.tex and tostring(k.tex):match("PET.tga") or k.tex == "icon691" or k.tex == "icon712" then return k.tex end end return tostring(p.UnitFrame.ClassIcon.tex) end
assert(icon(zhar) == "icon691", icon(zhar))
local late = stock("Mina", 1, 0, 0, 450, 9000)
log("SPELL_DAMAGE", "0x5", "Mina", HOSTILE_PET, "0x1", "Me", 0, 1, "Melee"); frames(); assert(icon(late):match("PET.tga"), icon(late))
log("SPELL_CAST_SUCCESS", "0x5", "Mina", HOSTILE_PET, "0x1", "Me", 0, 6358, "spell6358"); frames(); assert(icon(late) == "icon712", "the paw gives way once the kind is known")

-- The casts of pets that are not targeted, from the log.
local garg, FOE_GUARDIAN = stock("Ebon Gargoyle", 1, 0, 0, 1000, 9000), 0x2000 + 0x100 + 0x40
local gargFriend = stock("Ebon Gargoyle", 0, 1, 0, 1200, 9000); frames()
local function bar(p) local c = p.UnitFrame.CastBar; return c:IsShown() and c.max end
local function begin(id, spell) log("SPELL_CAST_START", id, "Ebon Gargoyle", FOE_GUARDIAN, nil, nil, 0, spell, "spell" .. spell); frames(2) end
assert(not bar(garg)); begin("0x9", 51963)
assert(math.abs(bar(garg) - 2) < 0.01 and garg.UnitFrame.CastBar.Icon.texture.tex == "icon51963", "base cast time")
assert(not bar(gargFriend), "the one of the other side does not cast")
frames(28); assert(bar(garg))
log("SPELL_CAST_SUCCESS", "0x9", "Ebon Gargoyle", FOE_GUARDIAN, nil, nil, 0, 51963, "spell51963"); frames(1); assert(not bar(garg), "done")
begin("0x9", 51963); assert(math.abs(bar(garg) - 1.5) < 0.01, "the real time, with haste")
log("SPELL_INTERRUPT", "0x1", "Me", 0x511, "0x9", "Ebon Gargoyle", FOE_GUARDIAN, 57994, "Wind Shear", 8, 51963, "x", 32); frames(1)
assert(garg.UnitFrame.CastBar.holdState == "INTERRUPTED"); garg.UnitFrame.CastBar.scripts.OnUpdate(garg.UnitFrame.CastBar, 1)
garg.UnitFrame.CastBar.scripts.OnUpdate(garg.UnitFrame.CastBar, 1); frames(2); assert(not bar(garg))
begin("0x9", 51963); frames(40); assert(not bar(garg), "never stuck")
begin("0x9", 51963); log("UNIT_DIED", nil, nil, 0, "0x9", "Ebon Gargoyle", FOE_GUARDIAN); frames(1); assert(not bar(garg))
Config:Set("petCastBars.enable", false); begin("0x9", 51963); assert(not bar(garg)); Config:Set("petCastBars.enable", true); frames(40)
log("SPELL_CAST_START", "0x5", "Mina", HOSTILE_PET, nil, nil, 0, 6358, "spell6358"); frames(2); assert(bar(late), "succubus")
log("SPELL_CAST_START", "0x8", "Garrosh", 0x548, nil, nil, 0, 116, "spell116"); frames(2)
garg:Hide(); gargFriend:Hide()

-- A mage whose images were taken for pets: they carry the same name, and the images may be seen first.
local mage = stock("Perscian", 0, 0, 1, 350, 26000)
NP.PetNameToType.Perscian = "FRIENDLY_PET"; frames(); assert(mage.UnitFrame.UnitType == "FRIENDLY_PET" and icon(mage):match("PET.tga"))
log("SPELL_CAST_SUCCESS", "0x6", "Perscian-Realm", 0x514, nil, nil, 0, 116, "spell116"); frames()
assert(mage.UnitFrame.UnitType == "FRIENDLY_PLAYER" and not NP:GetPetIcon(mage.UnitFrame), "it acted: a player")
NP.PlayerNames = {}; mage.UnitFrame._bpPetUnitType = "FRIENDLY_PET"; frames(); assert(mage.UnitFrame.UnitType == "FRIENDLY_PET")
target = {name = "Perscian", player = 1, reaction = 5}; NP.Driver.scripts.OnEvent(NP.Driver, "PLAYER_TARGET_CHANGED"); frames()
assert(mage.UnitFrame.UnitType == "FRIENDLY_PLAYER", "targeted: a player")
target = nil; NP.Driver.scripts.OnEvent(NP.Driver, "PLAYER_TARGET_CHANGED"); frames(); assert(mage.UnitFrame.UnitType == "FRIENDLY_PLAYER")

raid = 10; Config:Set("nameOnly.enable", true); frames()
assert(ally.UnitFrame.LayoutUnitType == "NAME_ONLY" and not ally.UnitFrame.Health:IsShown() and ally.UnitFrame.Name:IsShown())
assert(boar.UnitFrame.Health:IsShown())
-- Targeted: the client fades every other plate. The bar comes back, with the border, and goes again.
local function aim(p, player, reaction)
    target = p and {name = select(7, p:GetRegions()).text, player = player, reaction = reaction}
    for _, other in ipairs({boar, gargoyle, tremor, tide, ally}) do other.alpha = (not p or other == p) and 1 or 0.5 end
    NP.Driver.scripts.OnEvent(NP.Driver, "PLAYER_TARGET_CHANGED"); frames()
end
aim(ally, 1, 5); assert(ally.UnitFrame.isTarget and ally.UnitFrame.Health:IsShown(), "the target keeps its full plate")
aim(); assert(not ally.UnitFrame.Health:IsShown() and ally.UnitFrame.LayoutUnitType == "NAME_ONLY")
raid = 0; NP:CacheGroupUnits(); NP:ApplySettings(); frames()
assert(ally.UnitFrame.Health:IsShown(), "the bar is back out of the raid")

-- The client gives the plate of the gargoyle to a player.
gargoyle:Hide(); local name = select(7, gargoyle:GetRegions()); name.text = "Garrosh"; gargoyle:Show(); frames()
assert(gargoyle.UnitFrame.scale ~= 0.4)
Config:Set("enable", false); Config:Set("enable", true); frames(); assert(boar.UnitFrame.Health:IsShown())
''')

# --- Arena opponents as 1, 2, 3.
lua = client(before="arena = {arena1 = 'Garrosh', arena2 = 'Sylvanas', arena3 = 'Voljin'}")
lua.execute(r'''
local plates = {}
for i, name in ipairs({"Garrosh", "Sylvanas", "Voljin"}) do
    local p = CreateFrame("Frame", nil, WorldFrame); p.w, p.h = 120, 40; p:SetPoint("CENTER", WorldFrame, "BOTTOMLEFT", i * 200, 300)
    local bar, cast = CreateFrame("StatusBar", nil, p), CreateFrame("StatusBar", nil, p); cast.shown = false
    bar:SetStatusBarColor(1, 0, 0); bar.high, bar.value = 20000, 20000
    for r = 1, 11 do
        local region = (r == 7 or r == 8) and p:CreateFontString() or p:CreateTexture()
        if r == 1 then region.tex = [[Interface\TargetingFrame\UI-TargetingFrame-Flash]] end
        region.text = r == 7 and name or "80"; region.shown = r == 7 or r == 8 or r == 2
    end
    plates[i] = p
end
local function names()
    for _ = 1, 40 do now = now + 0.05; NP.Driver.scripts.OnUpdate(NP.Driver, 0.05) end
    local t = {}; for i, p in ipairs(plates) do t[i] = p.UnitFrame.Name:IsShown() and p.UnitFrame.Name.text or "-" end
    return table.concat(t, " ")
end
assert(names() == "1 2 3", names())
Config:Set("units.ENEMY_PLAYER.name.arenaNumber", false); assert(names() == "Garrosh Sylvanas Voljin", names())
Config:Set("units.ENEMY_PLAYER.name.arenaNumber", true); assert(names() == "1 2 3")
''')

# --- A number typed next to a slider.
lua = client()
lua.execute(r'''
local function cellOf(page, y)   -- the first slider of the page, by the value it shows
    Config:Select(page); for _, w in ipairs(Config.current.widgets) do if w.number and w.number:GetText() == y then return w end end
end
local function write(cell, text, key) cell.number:SetFocus(); cell.number:SetText(text); cell.number.scripts[key or "OnEnterPressed"](cell.number); return cell.number:GetText() end
Config:Toggle()
local x = cellOf("auras", "-5"); local slot = db.auras.priority.left
assert(write(x, "-37") == "-37" and slot.xOffset == -37 and x.slider:GetValue() == -37, "typed")
assert(write(x, " 12,6 ") == "13" and slot.xOffset == 13, "comma, rounded to the step")
assert(write(x, "999") == "200" and slot.xOffset == 200, "kept in range")
for _, bad in ipairs({"", "abc", "-", "1e5", "nan", "0x10"}) do assert(write(x, bad) == "200" and slot.xOffset == 200, bad) end
assert(write(x, "5", "OnEscapePressed") == "200" and slot.xOffset == 200, "escape")
slot.xOffset = 1.5; x:Refresh(); write(x, x.number:GetText()); assert(slot.xOffset == 1.5, "untouched stays exact")
local v = cellOf("general", "110%"); assert(write(v, "85%") == "85%" and math.abs(db.stackV - 0.85) < 1e-9 and write(v, "120") == "120%", "percent")
''')

# --- Friendly plates stack too, with each other and with the enemies; names alone do not.
lua = client()
lua.execute(STOCK + r'''
local ps = {stock("Popucho", 0, 0, 1, 400), stock("Aseregg", 0, 0, 1, 410), stock("Garrosh", .78, .61, .43, 405), stock("Keeper", 0, 1, 0, 402)}
frames(200)
local function tops()   -- where each bar ends up
    local t = {}
    for _, p in ipairs(ps) do local s = p.UnitFrame._bpStack; if s and p.UnitFrame.UnitType then t[#t + 1] = s.top + s.offset end end
    table.sort(t); return t
end
assert(ps[1].UnitFrame.UnitReaction > 4 and ps[3].UnitFrame.UnitReaction < 4)
local t = tops(); assert(#t == 4)
for i = 2, 4 do assert(t[i] - t[i - 1] > 20, "bars " .. i .. " on top of each other: " .. t[i] - t[i - 1]) end
Config:Set("nameOnly.friendlyNPC", true); frames(200); assert(ps[4].UnitFrame._bpStack.offset == 0 and not ps[4].clamp, "a name")
Config:Set("motionType", "OVERLAP"); frames(200)
for _, p in ipairs(ps) do assert(p.UnitFrame._bpStack.offset == 0 and not p.clamp, "overlap leaves them alone") end
''')

# --- Every totem is in the options, under its element.
lua = client()
lua.execute(r'''
local count = {}
for _, info in ipairs(NP.TotemList) do count[info.element] = (count[info.element] or 0) + 1 end
assert(count.EARTH == 6 and count.FIRE == 6 and count.WATER == 5 and count.AIR == 5 and #NP.TotemList == 22)
''')

# --- Another nameplate addon is offered to be switched off.
lua = client(before="rival = 'TidyPlates'")
lua.execute("assert(popup == 'BETTERPLATES_RIVALS'); StaticPopupDialogs[popup].OnAccept(); assert(disabled == 'TidyPlates')")

# --- Spanish covers every text of the options.
lua = client("esES")
used = set()
lua.globals().seen = lambda k: used.add(k)
lua.execute(r'''
assert(BP.L["Totems"] == "Tótems")
setmetatable(BP.L, {__index = function(_, k) seen(k) return k end})
Config:Toggle(); for _, info in ipairs(Config.order) do Config:Select(info.key) end
''')
missing = {k for k in used if not k.startswith("spell")}
missing -= set(re.findall(r'label = "([^"]+)", value', (ROOT / "Core/Media.lua").read_text(encoding="utf-8")))
print("untranslated:", missing) if missing else None
assert not missing
print("ok")
