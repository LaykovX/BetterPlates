local BP = _G.BetterPlates
local NP = BP:RegisterModule("NamePlates", BP:GetModule("NamePlates") or {})

local HideHealthOutline
local ApplyHealthOutline

local function GetLayoutUnitType(frame)
    if not frame then return nil end
    local unitType = frame.UnitType

    if NP:IsNameOnly(frame) then return "NAME_ONLY" end
    if NP:GetMinion(frame) then
        return frame.UnitReaction and frame.UnitReaction > 4 and "FRIENDLY_PET" or "ENEMY_PET"
    end

    -- NPC-only visual inheritance. Identity remains frame.UnitType; this helper
    -- only chooses which DB bucket supplies size/text/castbar layout.
    if unitType == "ENEMY_NPC" then
        if frame.UnitReaction == 4 then
            if frame.NeutralNPCLayoutAttackable == true then
                return "ENEMY_PLAYER"
            end
            return "FRIENDLY_NPC"
        elseif frame.UnitReaction and frame.UnitReaction < 4 then
            return "ENEMY_PLAYER"
        end
    elseif unitType == "FRIENDLY_NPC" then
        return "FRIENDLY_NPC"
    end

    return unitType
end

function NP:GetLayoutUnitType(frame)
    return GetLayoutUnitType(frame)
end

function NP:GetLayoutUnitDB(frame)
    local layoutType = GetLayoutUnitType(frame)
    return layoutType and self.db and self.db.units and self.db.units[layoutType] or nil, layoutType
end

function NP:Update_HealthOnValueChanged()
    local parent = self:GetParent()
    local frame = parent and parent.UnitFrame
    if NP.Initialized and frame and NP.VisiblePlates[frame] and frame.UnitType then
        NP:Update_Health(frame)
        NP:Update_HealthColor(frame)
    end
end

function NP:Update_HealthColor(frame)
    if frame and frame.isTotemPlate then return end
    if not frame.Health or not frame.Health:IsShown() then return end

    local r, g, b
    local db = self.db.colors
    local unitDB = self.db.units[frame.UnitType]
    local class = frame.UnitClass
    local classColor = class and ((CUSTOM_CLASS_COLORS and CUSTOM_CLASS_COLORS[class]) or RAID_CLASS_COLORS[class])

    local classColorAllowed = false
    if classColor and unitDB.health.useClassColor then
        if frame.UnitType == "ENEMY_PLAYER" then
            classColorAllowed = true
        elseif frame.UnitType == "FRIENDLY_PLAYER" then
            classColorAllowed = self:IsFriendlyClassStylingAllowed(frame)
        end
    end

    if classColorAllowed then
        r, g, b = classColor.r, classColor.g, classColor.b
    else
        local pc = self.db.plateColors or {}

        if frame.UnitType == "ENEMY_PLAYER" then
            local c = pc.enemyPlayer or db.reactions.bad
            r, g, b = c.r, c.g, c.b
        elseif frame.UnitType == "FRIENDLY_PLAYER" then
            local c = pc.friendlyPlayer or db.reactions.friendlyPlayer
            r, g, b = c.r, c.g, c.b
        elseif frame.UnitType == "ENEMY_PET" then
            local c = pc.enemyPet or pc.enemyNPC or db.reactions.bad
            r, g, b = c.r, c.g, c.b
        elseif frame.UnitType == "FRIENDLY_PET" then
            local c = pc.friendlyPet or pc.friendlyNPC or db.reactions.good
            r, g, b = c.r, c.g, c.b
        elseif frame.UnitReaction == 4 then
            local c = self:GetAggroColor(frame) or pc.neutralNPC or db.reactions.neutral
            r, g, b = c.r, c.g, c.b
        elseif frame.UnitReaction and frame.UnitReaction > 4 then
            local c = pc.friendlyNPC or db.reactions.good
            r, g, b = c.r, c.g, c.b
        else
            local c = self:GetAggroColor(frame) or self:IsBoss(frame) and pc.boss or pc.enemyNPC or db.reactions.bad
            r, g, b = c.r, c.g, c.b
        end
    end

    r, g, b = r or 1, g or 1, b or 1
    if frame.Health.r ~= r or frame.Health.g ~= g or frame.Health.b ~= b then
        frame.Health:SetStatusBarColor(r, g, b)
        frame.Health.r, frame.Health.g, frame.Health.b = r, g, b
    end
end

-- Native plates can expose normalized 0..100 health instead of absolute HP.
-- Do not invent hit points or query a possibly unrelated unit token.
local function FormatHealthText(format, health, maximum)
    if maximum <= 0 then return "" end
    local percent = math.floor(math.max(0, math.min(100, health / maximum * 100)))
    if format == "PERCENT_NUMBER" then return tostring(percent) end
    if format == "PERCENT" or maximum <= 100 then return tostring(percent) .. "%" end
    if format == "CURRENT" then return tostring(math.floor(health)) end
    if format == "SHORT" then
        if health >= 1000000 then return string.format("%.1fm", health / 1000000) end
        if health >= 1000 then return string.format("%.1fk", health / 1000) end
        return tostring(math.floor(health))
    end
    if format == "CURRENT_MAX" then
        return string.format("%d / %d", math.floor(health), math.floor(maximum))
    end
    return string.format("%d - %d%%", math.floor(health), percent)
end

-- Target state is resolved by the existing nameplate identity code.
function NP:Update_HealthText(frame, health, maxHealth)
    if not frame or frame.isTotemPlate or not frame.Health then return end
    local bar = frame.Health
    local text = bar.Text
    local format = bar._bpHealthTextFormat
    local visible = format ~= nil and (not bar._bpHealthTextTargetOnly or frame.isTarget == true)
    if bar._bpHealthTextVisible ~= visible then
        bar._bpHealthTextVisible = visible
        if visible then
            text._bpValue, text._bpMaximum = nil, nil
            text:Show()
        else
            text:Hide()
        end
    end
    if not visible then return end
    if health == nil or maxHealth == nil then
        if not frame.oldHealthBar then return end
        health = frame.oldHealthBar:GetValue() or 0
        local _, maximum = frame.oldHealthBar:GetMinMaxValues()
        maxHealth = maximum or 1
    end
    if text._bpValue ~= health or text._bpMaximum ~= maxHealth then
        text._bpValue, text._bpMaximum = health, maxHealth
        local value = FormatHealthText(format, health, maxHealth)
        if text._bpText ~= value then
            text:SetText(value)
            text._bpText = value
        end
    end
end

function NP:Update_Health(frame)
    if frame and frame.isTotemPlate then return end
    if not frame.oldHealthBar or not frame.Health then return end

    local health = frame.oldHealthBar:GetValue() or 0
    local _, maxHealth = frame.oldHealthBar:GetMinMaxValues()
    maxHealth = maxHealth or 1

    if frame.Health._bpMaxHealth ~= maxHealth then
        frame.Health:SetMinMaxValues(0, maxHealth)
        frame.Health._bpMaxHealth = maxHealth
    end
    if frame.Health._bpHealthValue ~= health then
        frame.Health:SetValue(health)
        frame.Health._bpHealthValue = health
    end

    self:Update_HealthText(frame, health, maxHealth)
    if self.AbsorptionActive then self:UpdateAbsorptionBar(frame, health, maxHealth) end
end

function NP:Update_HealthBar(frame)
    if frame and frame.isTotemPlate then return end
    local db = self:GetLayoutUnitDB(frame)
    if db and db.health and db.health.enable == true then
        if not frame.Health:IsShown() then frame.Health:Show() end
        ApplyHealthOutline(frame.Health, db.health)
    else
        if frame.Health:IsShown() then frame.Health:Hide() end
        HideHealthOutline(frame.Health)
    end
end

HideHealthOutline = function(healthBar)
    if not healthBar or healthBar._bpOutlineHidden then return end
    healthBar._bpOutlineHidden = true
    if healthBar.OutlineTop then healthBar.OutlineTop:Hide() end
    if healthBar.OutlineBottom then healthBar.OutlineBottom:Hide() end
    if healthBar.OutlineLeft then healthBar.OutlineLeft:Hide() end
    if healthBar.OutlineRight then healthBar.OutlineRight:Hide() end
    healthBar._bpOutlineT = nil
    healthBar._bpOutlineR = nil
    healthBar._bpOutlineG = nil
    healthBar._bpOutlineB = nil
    healthBar._bpOutlineGrowth = nil
end

ApplyHealthOutline = function(healthBar, db)
    if not healthBar or not db then return end
    local outline = db.outline or {}
    if healthBar._bpRounded or outline.enable ~= true then
        HideHealthOutline(healthBar)
        return
    end

    local t = tonumber(outline.thickness) or 1
    if t < 0.25 then t = 0.25 end
    if t > 8 then t = 8 end

    local c = outline.color or {r = 0, g = 0, b = 0}
    local r, g, b = c.r or 0, c.g or 0, c.b or 0

    local growth = outline.growth or "IN"
    local outward = growth == "OUT"
    if healthBar._bpOutlineT == t
        and healthBar._bpOutlineR == r
        and healthBar._bpOutlineG == g
        and healthBar._bpOutlineB == b
        and healthBar._bpOutlineGrowth == growth then
        return
    end
    if healthBar.OutlineTop.SetDrawLayer then healthBar.OutlineTop:SetDrawLayer("OVERLAY", 2) end
    if healthBar.OutlineBottom.SetDrawLayer then healthBar.OutlineBottom:SetDrawLayer("OVERLAY", 2) end
    if healthBar.OutlineLeft.SetDrawLayer then healthBar.OutlineLeft:SetDrawLayer("OVERLAY", 2) end
    if healthBar.OutlineRight.SetDrawLayer then healthBar.OutlineRight:SetDrawLayer("OVERLAY", 2) end
    healthBar._bpOutlineHidden = nil
    healthBar._bpOutlineT = t
    healthBar._bpOutlineR = r
    healthBar._bpOutlineG = g
    healthBar._bpOutlineB = b
    healthBar._bpOutlineGrowth = growth

    local x1, y1, x2, y2 = 0, 0, 0, 0
    if outward then
        x1, y1, x2, y2 = -t, t, t, -t
    end

    healthBar.OutlineTop:ClearAllPoints()
    healthBar.OutlineTop:SetPoint("TOPLEFT", healthBar, "TOPLEFT", x1, y1)
    healthBar.OutlineTop:SetPoint("TOPRIGHT", healthBar, "TOPRIGHT", x2, y1)
    healthBar.OutlineTop:SetHeight(t)
    healthBar.OutlineTop:SetTexture(r, g, b, 1)
    healthBar.OutlineTop:Show()

    healthBar.OutlineBottom:ClearAllPoints()
    healthBar.OutlineBottom:SetPoint("BOTTOMLEFT", healthBar, "BOTTOMLEFT", x1, y2)
    healthBar.OutlineBottom:SetPoint("BOTTOMRIGHT", healthBar, "BOTTOMRIGHT", x2, y2)
    healthBar.OutlineBottom:SetHeight(t)
    healthBar.OutlineBottom:SetTexture(r, g, b, 1)
    healthBar.OutlineBottom:Show()

    healthBar.OutlineLeft:ClearAllPoints()
    healthBar.OutlineLeft:SetPoint("TOPLEFT", healthBar, "TOPLEFT", x1, y1)
    healthBar.OutlineLeft:SetPoint("BOTTOMLEFT", healthBar, "BOTTOMLEFT", x1, y2)
    healthBar.OutlineLeft:SetWidth(t)
    healthBar.OutlineLeft:SetTexture(r, g, b, 1)
    healthBar.OutlineLeft:Show()

    healthBar.OutlineRight:ClearAllPoints()
    healthBar.OutlineRight:SetPoint("TOPRIGHT", healthBar, "TOPRIGHT", x2, y1)
    healthBar.OutlineRight:SetPoint("BOTTOMRIGHT", healthBar, "BOTTOMRIGHT", x2, y2)
    healthBar.OutlineRight:SetWidth(t)
    healthBar.OutlineRight:SetTexture(r, g, b, 1)
    healthBar.OutlineRight:Show()
end

function NP:Refresh_HealthOutline(frame)
    if frame and frame.isTotemPlate then return end
    if not frame or not frame.Health then return end

    local unitDB = self:GetLayoutUnitDB(frame)
    local healthDB = unitDB and unitDB.health

    if not healthDB or not frame.Health:IsShown() then
        HideHealthOutline(frame.Health)
        return
    end

    ApplyHealthOutline(frame.Health, healthDB)
end

function NP:Configure_HealthBar(frame)
    if frame and frame.isTotemPlate then return end
    local layoutType
    local unitDB
    unitDB, layoutType = self:GetLayoutUnitDB(frame)
    if not unitDB or not unitDB.health then return end
    local db = unitDB.health
    local healthBar = frame.Health
    self:BumpPerf("configureHealthBar")

    local statusbar = BP:FetchMedia("statusbar", db.statusbar or self.db.statusbar)
    local textDB = db.text
    local style = BP:GetBarStyle(db.style)
    local textEnabled = textDB and textDB.enable == true
    local targetOnly = textEnabled and textDB.visibility == "TARGET" or false
    local tc = textDB and textDB.color
    local tr, tg, tb = tc and tc.r or 1, tc and tc.g or 1, tc and tc.b or 1
    -- The outline of the client, like the names have: copies of the text around it were most of what a crowd drew.
    local outlineEnabled = textEnabled and textDB.outline and textDB.outline.enable == true or false
    local key = (layoutType or frame.UnitType or "") .. "|"
        .. (statusbar or "") .. "|"
        .. tostring(db.width or "") .. "|"
        .. tostring(db.height or "") .. "|"
        .. tostring(db.xOffset or 0) .. "|"
        .. tostring(db.yOffset or 0) .. "|"
        .. style .. "|"
        .. tostring(textEnabled) .. "|"
        .. tostring(targetOnly) .. "|"
        .. (textEnabled and (textDB.format or "CURRENT_PERCENT") or "") .. "|"
        .. (textEnabled and (textDB.font or "") or "") .. "|"
        .. tostring(textEnabled and (textDB.fontSize or 10) or "") .. "|"
        .. tostring(tr) .. "|" .. tostring(tg) .. "|" .. tostring(tb)
        .. "|" .. tostring(outlineEnabled)

    if healthBar._bpConfigKey ~= key then
        healthBar:ClearAllPoints()
        healthBar:SetPoint("TOP", frame, "TOP", db.xOffset or 0, db.yOffset or 0)
        healthBar:SetStatusBarTexture(statusbar, "BORDER")
        healthBar:SetWidth(db.width)
        healthBar:SetHeight(db.height)
        healthBar._bpConfigKey = key
        healthBar._bpOutlineT = nil
        BP:ApplyBarStyle(healthBar, style, false)

        local text = healthBar.Text
        text._bpValue, text._bpMaximum = nil, nil
        healthBar._bpHealthTextFormat = textEnabled and (textDB.format or "CURRENT_PERCENT") or nil
        healthBar._bpHealthTextTargetOnly = targetOnly
        healthBar._bpHealthTextVisible = nil
        if textEnabled then
            text:ClearAllPoints()
            text:SetPoint("CENTER", healthBar, "CENTER", 0, 0)
            text:SetWidth(db.width)
            text:SetJustifyH("CENTER")
            text:SetJustifyV("MIDDLE")
            local font = BP:FetchMedia("font", textDB.font)
            local size = textDB.fontSize or 10
            BP:FontTemplate(text, font, size, outlineEnabled and "OUTLINE" or "")
            text:SetShadowColor(0, 0, 0, 0)
            text:SetTextColor(tr, tg, tb, 1)
            if text.SetDrawLayer then text:SetDrawLayer("OVERLAY", 7) end
        else
            text:Hide()
            text._bpText = nil
        end
        self:Update_HealthText(frame)
    end

    self:Refresh_HealthOutline(frame)
end

local function HealthBar_OnSizeChanged(self, width)
    local health = self:GetValue() or 0
    local _, maxHealth = self:GetMinMaxValues()
    maxHealth = maxHealth or 1
    if maxHealth <= 0 then maxHealth = 1 end
    local tex = self:GetStatusBarTexture()
    if tex then
        tex:SetPoint("TOPRIGHT", -(width * ((maxHealth - health) / maxHealth)), 0)
    end
end

function NP:Construct_HealthBar(parent)
    local frame = CreateFrame("StatusBar", nil, parent)
    frame:SetStatusBarTexture(BP:FetchMedia("statusbar", self.db.statusbar), "BORDER")
    frame:SetMinMaxValues(0, 1)
    frame:SetValue(1)
    frame:SetFrameLevel(parent:GetFrameLevel() + 1)
    BP:CreateBorder(frame)

    frame.OutlineTop = frame:CreateTexture(nil, "OVERLAY")
    frame.OutlineBottom = frame:CreateTexture(nil, "OVERLAY")
    frame.OutlineLeft = frame:CreateTexture(nil, "OVERLAY")
    frame.OutlineRight = frame:CreateTexture(nil, "OVERLAY")
    frame.OutlineTop:Hide()
    frame.OutlineBottom:Hide()
    frame.OutlineLeft:Hide()
    frame.OutlineRight:Hide()

    frame:SetScript("OnSizeChanged", HealthBar_OnSizeChanged)

    frame.Text = frame:CreateFontString(nil, "OVERLAY")
    frame.Text:SetAllPoints(frame)
    frame.Text:SetWordWrap(false)

    frame:Hide()
    return frame
end
