local BP = _G.BetterPlates
local L = BP.L
local WHITE = [[Interface\Buttons\WHITE8x8]]
local Config = {pages = {}, order = {}}
BP.Config = Config

local WIDTH, HEIGHT, SIDEBAR, PREVIEW = 780, 600, 150, 140
local ACCENT = {0.30, 0.70, 1}

-- ---------------------------------------------------------------------------------------------
-- Settings by path: "units.ENEMY_PLAYER.health.width", or "cvar:name" for a game option.
-- A widget reads the first path and writes all of them. "@" stands for the aura group picked on the page.
Config.auraGroup = "center"
local function Split(path)
    local node, last = BP.db.nameplates, nil
    for key in string.gmatch(string.gsub(path, "@", Config.auraGroup), "[^.]+") do
        if last then node = node[last] end
        last = key
    end
    return node, last
end

function Config:Get(path)
    local cvar = string.match(path, "^cvar:(.+)")
    if cvar then
        local ok, value = pcall(GetCVar, cvar)
        return ok and value == "1"
    end
    local node, key = Split(path)
    return node[key]
end

function Config:Set(paths, value)
    if type(paths) == "string" then paths = {paths} end
    for _, path in ipairs(paths) do
        local cvar = string.match(path, "^cvar:(.+)")
        if cvar then
            BP:SafeSetCVar(cvar, value and "1" or "0")
        else
            local node, key = Split(path)
            node[key] = value
        end
    end
    self:Changed()
end

function Config:Changed()
    local NP = BP:GetModule("NamePlates")
    NP:ApplySettings()
    NP:RefreshTotemSwipe()
    NP:RefreshAbsorption()
    if self.current then self.current:Refresh() end
    self:UpdatePreview()
end

function Config:Reset()
    if self.window then self.window:Hide() end   -- it would cover the question
    StaticPopupDialogs["BETTERPLATES_RESET"] = {
        text = L["Reset every BetterPlates setting and reload the interface?"],
        button1 = YES, button2 = NO,
        OnAccept = function()
            BP.db.nameplates.nameOnly.enable = false   -- gives the friendly plates option back
            BP:GetModule("NamePlates"):UpdateNameOnly()
            BetterPlatesDB = nil
            ReloadUI()
        end,
        timeout = 0, whileDead = 1, hideOnEscape = 1,
    }
    StaticPopup_Show("BETTERPLATES_RESET")
end

function Config:Import(text)
    local profile = BP:ReadProfile(text)
    if not profile then BP:Print(L["That text is not a BetterPlates profile, or it is incomplete."]) return end
    self.window:Hide()   -- it would cover the question
    StaticPopupDialogs["BETTERPLATES_IMPORT"] = {
        text = L["Replace all your BetterPlates settings with this profile and reload the interface?"],
        button1 = YES, button2 = NO,
        OnAccept = function() BP:UseProfile(profile) end,
        timeout = 0, whileDead = 1, hideOnEscape = 1,
    }
    StaticPopup_Show("BETTERPLATES_IMPORT")
end

-- Used by the aura editor.
function Config:EnsureFriendlyAurasDB() return BP.db.nameplates.friendlyAuras end
function Config:GetAuraPrioritySlotDB(key) return BP.db.nameplates.auras.priority[key] end

-- ---------------------------------------------------------------------------------------------
-- Widgets
local function Skin(frame, r, g, b, a, edge)
    frame:SetBackdrop({bgFile = WHITE, edgeFile = WHITE, edgeSize = 1, insets = {left = 1, right = 1, top = 1, bottom = 1}})
    frame:SetBackdropColor(r, g, b, a or 1)
    frame:SetBackdropBorderColor(edge or 0.20, edge or 0.21, edge or 0.24, 1)
end

local function Text(parent, text, size, r, g, b)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetFont(fs:GetFont(), size or 11)
    fs:SetTextColor(r or 0.88, g or 0.90, b or 0.94)
    fs:SetJustifyH("LEFT")
    fs:SetText(text or "")
    return fs
end

local function Tooltip(frame, title, tip)
    if not tip then return end
    local enter, leave = frame:GetScript("OnEnter"), frame:GetScript("OnLeave")
    frame:SetScript("OnEnter", function(self)
        if enter then enter(self) end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 1, 1)
        GameTooltip:AddLine(tip, nil, nil, nil, 1)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function(self)
        if leave then leave(self) end
        GameTooltip:Hide()
    end)
end

local function Button(parent, label, width, height, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetWidth(width)
    b:SetHeight(height)
    Skin(b, 0.10, 0.11, 0.14)
    b.label = Text(b, label)
    b.label:SetPoint("CENTER")
    b:SetScript("OnClick", onClick)
    b:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(unpack(ACCENT)) end)
    b:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(0.20, 0.21, 0.24, 1) end)
    return b
end

-- A page lays its widgets out in columns, from top to bottom.
local Page = {}
Page.__index = Page

function Page:Break()
    if self.column > 0 then self.y = self.y - self.rowHeight end
    self.column, self.rowHeight = 0, 0
end

function Page:Columns(count)
    self:Break()
    self.columns = count
end

function Page:Cell(kind, height, needs)
    if self.column == self.columns then self:Break() end
    local width = (self.body:GetWidth() - 20) / self.columns
    local cell = CreateFrame(kind, nil, self.body)
    cell:SetWidth(width - 16)
    cell:SetHeight(height)
    cell:SetPoint("TOPLEFT", self.body, "TOPLEFT", 12 + self.column * width, self.y)
    self.column = self.column + 1
    self.rowHeight = math.max(self.rowHeight, height + 6)
    self.widgets[#self.widgets + 1] = cell
    cell.needs = needs
    return cell
end

function Page:Header(text, note)
    self:Break()
    if self.y < -8 then self.y = self.y - 10 end
    local fs = Text(self.body, L[text], 13, unpack(ACCENT))
    fs:SetPoint("TOPLEFT", self.body, "TOPLEFT", 12, self.y)
    local line = self.body:CreateTexture(nil, "ARTWORK")
    line:SetTexture(0.20, 0.21, 0.24, 1)
    line:SetHeight(1)
    line:SetPoint("LEFT", fs, "RIGHT", 8, 0)
    line:SetPoint("RIGHT", self.body, "RIGHT", -16, 0)
    self.y = self.y - 22
    if note then
        local n = Text(self.body, L[note], 10, 0.58, 0.61, 0.67)
        n:SetPoint("TOPLEFT", self.body, "TOPLEFT", 12, self.y)
        n:SetWidth(self.body:GetWidth() - 28)
        self.y = self.y - n:GetStringHeight() - 8
    end
end

function Page:Check(label, paths, tip, needs, icon)
    local cell = self:Cell("Button", 20, needs)
    local first = type(paths) == "table" and paths[1] or paths
    local box = CreateFrame("Frame", nil, cell)
    box:SetWidth(16)
    box:SetHeight(16)
    box:SetPoint("LEFT")
    Skin(box, 0.06, 0.07, 0.09, 1, 0.34)
    local mark = box:CreateTexture(nil, "OVERLAY")
    mark:SetTexture(unpack(ACCENT))
    mark:SetPoint("TOPLEFT", 3, -3)
    mark:SetPoint("BOTTOMRIGHT", -3, 3)
    local anchor = box
    if icon then
        anchor = cell:CreateTexture(nil, "ARTWORK")
        anchor:SetTexture(icon)
        anchor:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        anchor:SetWidth(18)
        anchor:SetHeight(18)
        anchor:SetPoint("LEFT", box, "RIGHT", 6, 0)
    end
    local text = Text(cell, L[label])
    text:SetPoint("LEFT", anchor, "RIGHT", 7, 0)
    text:SetPoint("RIGHT", cell, "RIGHT")
    cell:SetScript("OnClick", function() Config:Set(paths, not Config:Get(first)) end)
    Tooltip(cell, L[label], tip and L[tip])
    function cell:Refresh()
        if Config:Get(first) then mark:Show() else mark:Hide() end
    end
    return cell
end

-- percent: the value is a factor, shown as %.
function Page:Slider(label, paths, low, high, step, percent, tip, needs, icon)
    local cell = self:Cell("Frame", 34, needs)
    cell:EnableMouse(true)
    local first = type(paths) == "table" and paths[1] or paths
    local left = 0
    if icon then
        local tex = cell:CreateTexture(nil, "ARTWORK")
        tex:SetTexture(icon)
        tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        tex:SetWidth(26)
        tex:SetHeight(26)
        tex:SetPoint("LEFT")
        left = 34
    end
    local text = Text(cell, L[label])
    text:SetPoint("TOPLEFT", left, -1)
    local value = CreateFrame("EditBox", nil, cell)
    value:SetWidth(46)
    value:SetHeight(17)
    value:SetPoint("TOPRIGHT", 0, 1)
    Skin(value, 0.06, 0.07, 0.09)
    value:SetFont((text:GetFont()), 11)
    value:SetTextColor(unpack(ACCENT))
    value:SetTextInsets(4, 4, 0, 0)
    value:SetJustifyH("RIGHT")
    value:SetAutoFocus(false)
    value:EnableMouse(true)

    local slider = CreateFrame("Slider", nil, cell)
    slider:SetOrientation("HORIZONTAL")
    slider:EnableMouse(true)
    slider:SetHeight(12)
    slider:SetPoint("BOTTOMLEFT", left, 2)
    slider:SetPoint("BOTTOMRIGHT", 0, 2)
    local track = slider:CreateTexture(nil, "BACKGROUND")
    track:SetTexture(0.20, 0.21, 0.24, 1)
    track:SetHeight(4)
    track:SetPoint("LEFT")
    track:SetPoint("RIGHT")
    slider:SetThumbTexture(WHITE)
    local thumb = slider:GetThumbTexture()
    thumb:SetWidth(8)
    thumb:SetHeight(12)
    thumb:SetVertexColor(unpack(ACCENT))
    slider:SetMinMaxValues(low, high)
    slider:SetValueStep(step)

    local function Round(v) return math.floor(math.max(low, math.min(high, v)) / step + 0.5) * step end
    local function Show(v)
        value:SetText(percent and string.format("%d%%", v * 100 + 0.5) or string.format(step < 1 and "%.1f" or "%d", v))
    end
    slider:SetScript("OnValueChanged", function(self, v)
        if self.syncing then return end
        v = Round(v)
        if math.abs(v - (Config:Get(first) or low)) < step / 2 then return end
        Show(v)
        Config:Set(paths, v)
    end)
    -- A typed number counts on Enter or on leaving the box; Escape or anything else gives the old one back.
    value:SetScript("OnEditFocusGained", function(self) self.before = self:GetText(); self:HighlightText() end)
    value:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    value:SetScript("OnEscapePressed", function(self) self:SetText(self.before or ""); self:ClearFocus() end)
    value:SetScript("OnEditFocusLost", function(self)
        self:HighlightText(0, 0)
        local text = self:GetText()
        if text == self.before then return end
        local digits = string.match(text, "^%s*([+-]?%d*[.,]?%d*)%s*%%?%s*$")
        local v = digits and tonumber((string.gsub(string.gsub(digits, ",", "."), "^%+", "")))
        if v then Config:Set(paths, Round(percent and v / 100 or v)) end
        cell:Refresh()
    end)
    Tooltip(cell, L[label], tip and L[tip])
    function cell:Refresh()
        local v = Config:Get(first) or low
        slider.syncing = true
        slider:SetValue(v)
        slider.syncing = nil
        Show(v)
    end
    cell.slider, cell.number = slider, value
    return cell
end

function Page:Choice(label, paths, choices, tip, needs)
    local cell = self:Cell("Frame", 40, needs)
    local first = type(paths) == "table" and paths[1] or paths
    local text = Text(cell, L[label])
    text:SetPoint("TOPLEFT", 0, -1)
    local options = {}
    for i, choice in ipairs(choices) do options[i] = {label = L[choice.label], value = choice.value} end
    local button
    button = Button(cell, "", cell:GetWidth(), 22, function()
        BP.AuraManager:Menu(button, options, function(value) Config:Set(paths, value) end, Config.window)
    end)
    button:SetPoint("BOTTOMLEFT")
    Tooltip(button, L[label], tip and L[tip])
    function cell:Refresh()
        local current = Config:Get(first)
        for _, option in ipairs(options) do
            if option.value == current then button.label:SetText(option.label) end
        end
    end
    cell.button = button
    return cell
end

function Page:Color(label, paths, needs)
    local cell = self:Cell("Button", 20, needs)
    if type(paths) == "string" then paths = {paths} end
    local box = CreateFrame("Frame", nil, cell)
    box:SetWidth(28)
    box:SetHeight(16)
    box:SetPoint("LEFT")
    Skin(box, 1, 1, 1, 1, 0.34)
    local text = Text(cell, L[label])
    text:SetPoint("LEFT", box, "RIGHT", 7, 0)
    local function Apply(r, g, b)
        for _, path in ipairs(paths) do
            local c = Config:Get(path)
            c.r, c.g, c.b = r, g, b
        end
        Config:Changed()
    end
    cell:SetScript("OnClick", function()
        local c = Config:Get(paths[1])
        local r, g, b = c.r, c.g, c.b
        ColorPickerFrame:Hide()
        -- SetColorRGB fires func: the callbacks of another swatch must be gone by then.
        ColorPickerFrame.func, ColorPickerFrame.opacityFunc, ColorPickerFrame.cancelFunc = nil, nil, nil
        ColorPickerFrame.hasOpacity = false
        ColorPickerFrame:SetColorRGB(r, g, b)
        ColorPickerFrame.func = function() Apply(ColorPickerFrame:GetColorRGB()) end
        ColorPickerFrame.cancelFunc = function() Apply(r, g, b) end
        ColorPickerFrame:SetFrameStrata("FULLSCREEN_DIALOG")
        ColorPickerFrame:Show()
    end)
    function cell:Refresh()
        local c = Config:Get(paths[1])
        box:SetBackdropColor(c.r, c.g, c.b, 1)
    end
    return cell
end

function Page:Button(label, onClick, tip)
    local cell = self:Cell("Frame", 24)
    local button = Button(cell, L[label], cell:GetWidth(), 24, onClick)
    button:SetPoint("LEFT")
    Tooltip(button, L[label], tip and L[tip])
    cell.button = button
    return cell
end

-- One of several buttons in a row: the one isOn answers for is lit.
function Page:Tab(label, isOn, onClick)
    local cell = self:Button(label, function()
        for _, widget in ipairs(self.widgets) do
            if widget.number then widget.number:ClearFocus() end   -- a number being typed belongs to the old tab
        end
        onClick()
    end)
    local button = cell.button
    function cell:Refresh()
        if isOn() then button:SetBackdropColor(0.10, 0.20, 0.32, 1) else button:SetBackdropColor(0.10, 0.11, 0.14, 1) end
        button.label:SetTextColor(unpack(isOn() and ACCENT or {0.88, 0.90, 0.94}))
    end
    return cell
end

-- One line: the texts it is for have no line breaks, and the box scrolls sideways.
function Page:Edit()
    local cell = self:Cell("EditBox", 26)
    Skin(cell, 0.06, 0.07, 0.09, 1, 0.34)
    cell:SetFontObject(GameFontHighlightSmall)
    cell:SetTextInsets(7, 7, 0, 0)
    cell:SetAutoFocus(false)
    cell:EnableMouse(true)
    cell:SetScript("OnEscapePressed", cell.ClearFocus)
    return cell
end

-- needs: path of the switch this widget depends on. Off: the widget is dimmed and does not answer.
function Page:Refresh()
    for _, widget in ipairs(self.widgets) do
        if widget.Refresh then widget:Refresh() end
        if widget.needs then
            local on = Config:Get(widget.needs) and true or false
            widget:SetAlpha(on and 1 or 0.35)
            local target = widget.slider or widget.button or widget
            target:EnableMouse(on)
            if widget.number then widget.number:EnableMouse(on) end
        end
    end
end

-- parent: the page is reached from that one and has no place of its own in the list.
function Config:AddPage(key, title, build, parent)
    local info = {key = key, title = title, build = build, parent = parent}
    if not parent then self.order[#self.order + 1] = info end
    self.order[key] = info
end

-- ---------------------------------------------------------------------------------------------
-- Window
function Config:Scroll(offset)
    local range = math.max(0, self.scroll:GetScrollChild():GetHeight() - self.scroll:GetHeight())
    offset = math.max(0, math.min(range, offset))
    self.scroll:SetVerticalScroll(offset)
    if range == 0 then self.bar:Hide() return end
    local view = self.scroll:GetHeight()
    local size = math.max(24, view * view / (view + range))
    self.bar:SetHeight(size)
    self.bar:ClearAllPoints()
    self.bar:SetPoint("TOPRIGHT", self.scroll, "TOPRIGHT", 0, -(view - size) * offset / range)
    self.bar:Show()
end

function Config:CreateWindow()
    local f = CreateFrame("Frame", "BetterPlatesConfig", UIParent)
    self.window = f
    f:SetWidth(WIDTH)
    f:SetHeight(HEIGHT)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetScript("OnHide", function() BP.AuraManager:Close() end)
    Skin(f, 0.05, 0.055, 0.07, 0.97)
    f:Hide()
    tinsert(UISpecialFrames, "BetterPlatesConfig")

    local title = Text(f, "BetterPlates", 16, unpack(ACCENT))
    title:SetPoint("TOPLEFT", 16, -14)
    Button(f, "X", 22, 22, function() f:Hide() end):SetPoint("TOPRIGHT", -8, -8)
    self.title = Text(f, "", 15)
    self.title:SetPoint("TOPLEFT", SIDEBAR + 16, -14)

    self.tabs = {}
    for i, info in ipairs(self.order) do
        local tab = Button(f, L[info.title], SIDEBAR - 16, 28, function() Config:Select(info.key) end)
        tab:SetPoint("TOPLEFT", 8, -44 - (i - 1) * 31)
        tab.label:ClearAllPoints()
        tab.label:SetPoint("LEFT", 12, 0)
        tab:SetScript("OnEnter", nil)
        tab:SetScript("OnLeave", nil)
        self.tabs[info.key] = tab
    end

    self:CreatePreview(f, SIDEBAR + 4, -40, WIDTH - SIDEBAR - 12, PREVIEW)

    local scroll = CreateFrame("ScrollFrame", nil, f)
    self.scroll = scroll
    scroll:SetPoint("TOPLEFT", SIDEBAR + 4, -48 - PREVIEW)
    scroll:SetPoint("BOTTOMRIGHT", -8, 8)
    scroll:SetWidth(WIDTH - SIDEBAR - 12)
    scroll:SetHeight(HEIGHT - 56 - PREVIEW)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(_, delta) Config:Scroll(scroll:GetVerticalScroll() - delta * 40) end)
    self.bar = f:CreateTexture(nil, "OVERLAY")
    self.bar:SetTexture(0.30, 0.33, 0.40, 1)
    self.bar:SetWidth(4)
end

function Config:Select(key)
    local info = self.order[key]
    local page = self.pages[key]
    if not page then
        page = setmetatable({y = -6, column = 0, columns = 2, rowHeight = 0, widgets = {}}, Page)
        page.body = CreateFrame("Frame", nil, self.scroll)
        page.body:SetWidth(self.scroll:GetWidth())
        info.build(page)
        page:Break()
        page.body:SetHeight(10 - page.y)
        self.pages[key] = page
    end
    if self.current then self.current.body:Hide() end
    BP.AuraManager:CloseMenu()
    self.current, self.currentPage, self.currentKey = page, key, info.parent or key
    self.scroll:SetScrollChild(page.body)
    page.body:Show()
    page:Refresh()
    self.title:SetText(L[info.title])
    for name, tab in pairs(self.tabs) do
        if name == self.currentKey then
            tab:SetBackdropColor(0.10, 0.20, 0.32, 1)
            tab:SetBackdropBorderColor(0.22, 0.48, 0.72, 1)
        else
            tab:SetBackdropColor(0.08, 0.09, 0.11, 1)
            tab:SetBackdropBorderColor(0.14, 0.15, 0.18, 1)
        end
    end
    self:Scroll(0)
    self:UpdatePreview()
end

function Config:Toggle()
    if not self.window then self:CreateWindow() end
    if self.window:IsShown() then self.window:Hide() return end
    self.window:Show()
    self:Select(self.currentPage or self.order[1].key)
end

-- Entry in the game's own options.
function BP:RegisterBlizzardOptions()
    local panel = CreateFrame("Frame", nil, UIParent)
    panel.name = "BetterPlates"
    Button(panel, L["Open BetterPlates"], 200, 28, function()
        InterfaceOptionsFrame:Hide()
        if not (Config.window and Config.window:IsShown()) then Config:Toggle() end
    end):SetPoint("TOPLEFT", 16, -16)
    InterfaceOptions_AddCategory(panel)
end
