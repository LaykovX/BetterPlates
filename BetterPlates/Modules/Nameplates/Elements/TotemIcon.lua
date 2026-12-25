local BP = _G.BetterPlates
local NP = BP:GetModule("NamePlates")

local NONTOTEM_RECHECK_INTERVAL = 0.25

local function TotemName(spellID, suffix, fallback)
    local name = GetSpellInfo and GetSpellInfo(spellID) or nil
    if not name or name == "" then name = fallback end
    if suffix and suffix ~= "" then
        return name .. suffix
    end
    return name
end

-- Keep this list local and explicit. The key is stable for SavedVariables,
-- while name is localized through GetSpellInfo when available.
local TOTEM_LIST = {
    {key = "CLEANSING", element = "WATER", color = {r = 0.2, g = 1, b = 0.4}, spellID = 8170, fallback = "Cleansing Totem", icon = [[Interface\Icons\Spell_nature_diseasecleansingtotem]]},
    {key = "EARTHBIND", element = "EARTH", color = {r = 0.85, g = 0.6, b = 0.35}, spellID = 2484, fallback = "Earthbind Totem", icon = [[Interface\Icons\Spell_nature_strengthofearthtotem02]]},
    {key = "GROUNDING", element = "AIR", color = {r = 1, g = 0.2, b = 1}, spellID = 8177, fallback = "Grounding Totem", icon = [[Interface\Icons\Spell_nature_groundingtotem]]},
    {key = "TREMOR", element = "EARTH", color = {r = 1, g = 0.85, b = 0.1}, spellID = 8143, fallback = "Tremor Totem", icon = [[Interface\Icons\Spell_nature_tremortotem]]},
    {key = "MANA_TIDE", element = "WATER", color = {r = 0.1, g = 0.75, b = 1}, spellID = 16190, fallback = "Mana Tide Totem", icon = [[Interface\Icons\Spell_frost_summonwaterelemental]]},
    {key = "MANA_SPRING", element = "WATER", color = {r = 0.3, g = 0.6, b = 1}, spellID = 58774, suffix = " VIII", fallback = "Mana Spring Totem", icon = [[Interface\Icons\Spell_nature_manaregentotem]]},
    {key = "MAGMA", element = "FIRE", color = {r = 1, g = 0.35, b = 0.1}, spellID = 58734, suffix = " VII", fallback = "Magma Totem", icon = [[Interface\Icons\Spell_fire_selfdestruct]]},
    {key = "FIRE_RESISTANCE", element = "WATER", color = {r = 1, g = 0.5, b = 0.3}, spellID = 58739, suffix = " VI", fallback = "Fire Resistance Totem", icon = [[Interface\Icons\Spell_fireresistancetotem_01]]},
    {key = "FLAMETONGUE", element = "FIRE", color = {r = 1, g = 0.45, b = 0.2}, spellID = 58656, suffix = " VIII", fallback = "Flametongue Totem", icon = [[Interface\Icons\Spell_nature_guardianward]]},
    {key = "FROST_RESISTANCE", element = "FIRE", color = {r = 0.5, g = 0.8, b = 1}, spellID = 58745, suffix = " VI", fallback = "Frost Resistance Totem", icon = [[Interface\Icons\Spell_frostresistancetotem_01]]},
    {key = "HEALING_STREAM", element = "WATER", color = {r = 0, g = 1, b = 0.78}, spellID = 58757, suffix = " IX", fallback = "Healing Stream Totem", icon = [[Interface\Icons\Inv_spear_04]]},
    {key = "NATURE_RESISTANCE", element = "AIR", color = {r = 0.5, g = 0.9, b = 0.3}, spellID = 58749, suffix = " VI", fallback = "Nature Resistance Totem", icon = [[Interface\Icons\Spell_nature_natureresistancetotem]]},
    {key = "SEARING", element = "FIRE", color = {r = 1, g = 0.3, b = 0.15}, spellID = 58704, suffix = " X", fallback = "Searing Totem", icon = [[Interface\Icons\Spell_fire_searingtotem]]},
    {key = "SENTRY", element = "AIR", color = {r = 0.7, g = 0.7, b = 0.7}, spellID = 6495, fallback = "Sentry Totem", icon = [[Interface\Icons\Spell_nature_removecurse]]},
    {key = "STONECLAW", element = "EARTH", color = {r = 0.8, g = 0.65, b = 0.4}, spellID = 58582, suffix = " X", fallback = "Stoneclaw Totem", icon = [[Interface\Icons\Spell_nature_stoneclawtotem]]},
    {key = "STONESKIN", element = "EARTH", color = {r = 0.75, g = 0.7, b = 0.55}, spellID = 58753, suffix = " X", fallback = "Stoneskin Totem", icon = [[Interface\Icons\Spell_nature_stoneskintotem]]},
    {key = "STRENGTH_OF_EARTH", element = "EARTH", color = {r = 0.7, g = 0.9, b = 0.3}, spellID = 58643, suffix = " VIII", fallback = "Strength of Earth Totem", icon = [[Interface\Icons\Spell_nature_earthbindtotem]]},
    {key = "TOTEM_OF_WRATH", element = "FIRE", color = {r = 1, g = 0.2, b = 0.35}, spellID = 57722, suffix = " IV", fallback = "Totem of Wrath", icon = [[Interface\Icons\Spell_fire_totemofwrath]]},
    {key = "WINDFURY", element = "AIR", color = {r = 0.08, g = 0.82, b = 0.78}, spellID = 8512, fallback = "Windfury Totem", icon = [[Interface\Icons\Spell_nature_windfury]]},
    {key = "WRATH_OF_AIR", element = "AIR", color = {r = 0.65, g = 0.75, b = 1}, spellID = 3738, fallback = "Wrath of Air Totem", icon = [[Interface\Icons\Spell_nature_slowingtotem]]},
    {key = "EARTH_ELEMENTAL", element = "EARTH", color = {r = 0.9, g = 0.6, b = 0.2}, spellID = 2062, fallback = "Earth Elemental Totem", icon = [[Interface\Icons\Spell_nature_earthelemental_totem]]},
    {key = "FIRE_ELEMENTAL", element = "FIRE", color = {r = 1, g = 0.4, b = 0}, spellID = 2894, fallback = "Fire Elemental Totem", icon = [[Interface\Icons\Spell_fire_elemental_totem]]},
}

NP.TotemList = TOTEM_LIST
NP.TotemNameToInfo = NP.TotemNameToInfo or {}

function NP:RebuildTotemNameMap()
    local map = self.TotemNameToInfo
    if wipe then wipe(map) else for k in pairs(map) do map[k] = nil end end

    for i = 1, #TOTEM_LIST do
        local info = TOTEM_LIST[i]
        local name = TotemName(info.spellID, info.suffix, info.fallback)
        info.name = name
        if name and name ~= "" then
            map[name] = info
        end
        local base = TotemName(info.spellID, nil, info.fallback)
        if base and base ~= "" then map[base] = info end
        if info.fallback and info.fallback ~= name then
            map[info.fallback] = info
        end
    end
end

function NP:GetTotemInfoByName(name)
    if not name or name == "" then return nil end
    if not self.TotemNameToInfo or not next(self.TotemNameToInfo) then
        self:RebuildTotemNameMap()
    end
    return self.TotemNameToInfo[name]
end

local VALID_STRATA = {BACKGROUND=true, LOW=true, MEDIUM=true, HIGH=true,
    DIALOG=true, FULLSCREEN=true, FULLSCREEN_DIALOG=true, TOOLTIP=true}

function NP:ConfigureTotemOverlay(layer, plate, offset)
    local strata = plate:GetFrameStrata()
    -- Native plates can report UNKNOWN, which SetFrameStrata rejects.
    if not VALID_STRATA[strata] then strata = "MEDIUM" end
    if layer:GetFrameStrata() ~= strata then layer:SetFrameStrata(strata) end
    local level = (plate:GetFrameLevel() or 0) + offset
    if layer:GetFrameLevel() ~= level then layer:SetFrameLevel(level) end
end

local function HideElement(element)
    if element and element.Hide then element:Hide() end
end

local function SetTotemTextureGroupShown(texture, shown)
    if not texture then return end

    if shown then
        if texture.IconLayer then texture.IconLayer:Show() end
        if texture.Show then texture:Show() end
        if texture.backdrop and texture.backdrop.Show then texture.backdrop:Show() end
        if texture.bordertop and texture.bordertop.Show then texture.bordertop:Show() end
        if texture.borderbottom and texture.borderbottom.Show then texture.borderbottom:Show() end
        if texture.borderleft and texture.borderleft.Show then texture.borderleft:Show() end
        if texture.borderright and texture.borderright.Show then texture.borderright:Show() end
    else
        if texture._bpTickState and NP.ReleaseTotemSwipe then NP:ReleaseTotemSwipe(texture) end
        if texture.Hide then texture:Hide() end
        if texture.TargetGlow and texture.TargetGlow.Hide then texture.TargetGlow:Hide() end
        if texture.OutlineFrame then texture.OutlineFrame:Hide() end
        if texture.OutlineTop and texture.OutlineTop.Hide then texture.OutlineTop:Hide() end
        if texture.OutlineBottom and texture.OutlineBottom.Hide then texture.OutlineBottom:Hide() end
        if texture.OutlineLeft and texture.OutlineLeft.Hide then texture.OutlineLeft:Hide() end
        if texture.OutlineRight and texture.OutlineRight.Hide then texture.OutlineRight:Hide() end
        if texture.backdrop and texture.backdrop.Hide then texture.backdrop:Hide() end
        if texture.bordertop and texture.bordertop.Hide then texture.bordertop:Hide() end
        if texture.borderbottom and texture.borderbottom.Hide then texture.borderbottom:Hide() end
        if texture.borderleft and texture.borderleft.Hide then texture.borderleft:Hide() end
        if texture.borderright and texture.borderright.Hide then texture.borderright:Hide() end
        if texture.IconLayer then texture.IconLayer:Hide() end
    end
end

function NP:HideTotemIcon(frame)
    if frame and frame.TotemIcon then
        SetTotemTextureGroupShown(frame.TotemIcon, false)
    end
end

function NP:HideTotemPlateElements(frame)
    HideElement(frame.Health)
    HideElement(frame.Name)
    HideElement(frame.Level)
    HideElement(frame.CastBar)
    HideElement(frame.Auras)
    HideElement(frame.Highlight)
    if frame.Highlight and frame.Highlight.HealthGlow then frame.Highlight.HealthGlow:Hide() end
    if frame.Highlight and frame.Highlight.IconGlow then frame.Highlight.IconGlow:Hide() end
    if frame.Highlight and frame.Highlight.TargetGlow then frame.Highlight.TargetGlow:Hide() end
    if frame.ClassIcon then frame.ClassIcon:Hide() end
    if frame.RaidIcon and frame.RaidIcon.SetAlpha then frame.RaidIcon:SetAlpha(0) end
end

local function InvalidateSharedLayout(frame)
    local health, name = frame.Health, frame.Name
    if health then
        health._bpConfigKey = nil
        health._bpTotemTexture = nil
        health._bpHealthValue, health._bpMaxHealth = nil, nil
        health.r, health.g, health.b = nil, nil, nil
        health._bpOutlineT = nil
        if health.Text then
            health.Text._bpValue, health.Text._bpMaximum = nil, nil
            health.Text._bpText = nil
        end
    end
    if name then
        name._bpLayoutPoint = nil
        name._bpWidthCap = nil
        name._bpText = nil
        name._bpR, name._bpG, name._bpB = nil, nil, nil
    end
end

function NP:IsTotemAllowed(frame)
    local db = self.db.totems
    if db.enable == false then return false end
    if frame.UnitReaction and frame.UnitReaction > 4 then return db.showFriendly ~= false end
    return db.showEnemy ~= false
end

-- Color of the glow, the name and the bar: the one of the totem, or friend / enemy.
function NP:GetTotemColor(frame, info)
    local db = self.db.totems
    if db.colorBy ~= "SIDE" then return info.color end
    return frame.UnitReaction and frame.UnitReaction > 4 and db.outline.friendlyColor or db.outline.enemyColor
end

local function GetTotemDisplayMode(db)
    if not db then return "ICONS" end
    return db.displayMode or (db.enable == true and "ICONS" or "NAMEPLATES")
end

-- full: the icon goes above the name, so the bar moves down and takes the color of the totem.
function NP:ApplyTotemNameplate(frame, info, db, full)
    if not frame or not frame.Health then return end

    local plateDB = db.nameplate or {}
    plateDB.enemyColor = plateDB.enemyColor or {r = 0.55, g = 0.16, b = 0.12}
    plateDB.friendlyColor = plateDB.friendlyColor or {r = 0.12, g = 0.45, b = 0.14}
    plateDB.text = plateDB.text or {}
    plateDB.text.color = plateDB.text.color or {r = 1, g = 1, b = 1}
    plateDB.outline = plateDB.outline or {}
    plateDB.outline.color = plateDB.outline.color or {r = 0, g = 0, b = 0}

    if frame.TotemIcon and not full then
        SetTotemTextureGroupShown(frame.TotemIcon, false)
    end

    if not frame.showTotemNameplate and self.ResetTargetOpacity then self:ResetTargetOpacity(frame) end
    frame.showTotemIcon = full
    frame.showTotemNameplate = true

    HideElement(frame.CastBar)
    if frame.ClassIcon then frame.ClassIcon:Hide() end
    if frame.RaidIcon and frame.RaidIcon.SetAlpha then frame.RaidIcon:SetAlpha(0) end
    HideElement(frame.Level)
    HideElement(frame.Auras)
    if frame.Highlight and frame.Highlight.TargetGlow then frame.Highlight.TargetGlow:Hide() end

    local health = frame.Health
    local textureKey = plateDB.statusbar
    if not textureKey or textureKey == "INHERIT" or textureKey == "" then
        textureKey = self.db.statusbar
    end
    local texture = BP:FetchMedia("statusbar", textureKey)
    if health._bpTotemTexture ~= texture then
        health:SetStatusBarTexture(texture, "BORDER")
        health._bpTotemTexture = texture
    end
    -- Hide health text inherited from the NPC layout.
    HideElement(health.Text)
    local layers = health._bpTextOutlineLayers
    if layers then
        for i = 1, #layers do layers[i]:Hide() end
    end
    health._bpHealthTextFormat = nil
    health._bpHealthTextTargetOnly = nil
    health._bpHealthTextVisible = nil
    health._bpTextOutlineActive = nil
    health:ClearAllPoints()
    local drop = full and ((db.size or 36) + 14) / 2 or 0
    health:SetPoint("CENTER", frame, "CENTER", plateDB.xOffset or 0, (plateDB.yOffset or 0) - drop)
    local width, height = plateDB.width or 74, plateDB.height or 7
    local style = BP:GetBarStyle(plateDB.style)
    local resized = health:GetWidth() ~= width or health:GetHeight() ~= height
    if resized then
        health:SetWidth(width)
        health:SetHeight(height)
    end
    if resized or (health._bpBarStyle or "CLASSIC") ~= style then
        BP:ApplyBarStyle(health, style, false)
    end
    -- The next ordinary occupant must not reuse the mini-plate layout cache.
    health._bpConfigKey = nil
    health._bpTotemLayout = true
    health:SetMinMaxValues(0, 1)
    health:SetValue(1)

    local c
    if full then
        c = self:GetTotemColor(frame, info)
    elseif frame.UnitReaction and frame.UnitReaction > 4 then
        c = plateDB.friendlyColor
    else
        c = plateDB.enemyColor
    end
    health:SetStatusBarColor(c.r or 1, c.g or 1, c.b or 1)
    if not health:IsShown() then health:Show() end

    -- Mini plates have their own border.
    if health.OutlineTop then health.OutlineTop:Hide() end
    if health.OutlineBottom then health.OutlineBottom:Hide() end
    if health.OutlineLeft then health.OutlineLeft:Hide() end
    if health.OutlineRight then health.OutlineRight:Hide() end

    local textDB = plateDB.text or {}
    if textDB.enable ~= false and frame.Name then
        local text = frame.UnitName or info.name or info.fallback or ""
        -- A newly created FontString needs a font before its first SetText.
        BP:FontTemplate(frame.Name, BP:FetchMedia("font", textDB.font or "Default"), textDB.fontSize or 9, textDB.fontOutline or "OUTLINE")
        if frame.Name._bpText ~= text then
            frame.Name:SetText(text)
            frame.Name._bpText = text
        end
        frame.Name:ClearAllPoints()
        frame.Name:SetPoint("BOTTOM", health, "TOP", textDB.xOffset or 0, full and 2 or textDB.yOffset or 9)
        frame.Name:SetWidth(1000)
        frame.Name:SetJustifyH("CENTER")
        local tc = full and c or textDB.color or {r = 1, g = 1, b = 1}
        frame.Name:SetTextColor(tc.r or 1, tc.g or 1, tc.b or 1)
        if frame.Name.SetDrawLayer then frame.Name:SetDrawLayer("OVERLAY", 7) end
        if not frame.Name:IsShown() then frame.Name:Show() end
    else
        HideElement(frame.Name)
    end

    -- The light pass handles native-alpha changes.
    if frame.plateID and self.Update_Highlight then self:Update_Highlight(frame) end
end


function NP:ApplyTotemOutline(frame, iconFrame, db)
    if not iconFrame then return end

    local outline = db and db.outline or {}
    local enabled = outline.enable ~= false
    local t = tonumber(outline.thickness) or 1

    if t < 0.25 then t = 0.25 end
    if t > 8 then t = 8 end

    local function HideOutline()
        if iconFrame.OutlineFrame then iconFrame.OutlineFrame:Hide() end
        if iconFrame.OutlineTop then iconFrame.OutlineTop:Hide() end
        if iconFrame.OutlineBottom then iconFrame.OutlineBottom:Hide() end
        if iconFrame.OutlineLeft then iconFrame.OutlineLeft:Hide() end
        if iconFrame.OutlineRight then iconFrame.OutlineRight:Hide() end
    end

    if not enabled then
        HideOutline()
        return
    end

    local color
    if frame.UnitReaction and frame.UnitReaction > 4 then
        color = outline.friendlyColor or {r = 0.10, g = 0.80, b = 0.20}
    else
        color = outline.enemyColor or {r = 0.90, g = 0.10, b = 0.10}
    end

    local r, g, b = color.r or 1, color.g or 1, color.b or 1

    -- Sublayers do not order textures on different frames. Keep the border
    -- above the passive icon and its tick-effects frame, without moving the plate.
    local plate = iconFrame:GetParent()
    local layer = iconFrame.OutlineFrame
    if not layer then
        layer = CreateFrame("Frame", nil, plate)
        layer:EnableMouse(false)
        layer:SetAllPoints(iconFrame)
        iconFrame.OutlineFrame = layer
        iconFrame.OutlineTop = layer:CreateTexture(nil, "OVERLAY")
        iconFrame.OutlineBottom = layer:CreateTexture(nil, "OVERLAY")
        iconFrame.OutlineLeft = layer:CreateTexture(nil, "OVERLAY")
        iconFrame.OutlineRight = layer:CreateTexture(nil, "OVERLAY")
    end
    self:ConfigureTotemOverlay(layer, plate, 3)
    layer:Show()

    local growth = outline.growth or "IN"
    local outward = growth == "OUT"

    local x1, y1, x2, y2 = 0, 0, 0, 0
    if outward then
        x1, y1, x2, y2 = -t, t, t, -t
    end

    iconFrame.OutlineTop:ClearAllPoints()
    iconFrame.OutlineTop:SetPoint("TOPLEFT", iconFrame, "TOPLEFT", x1, y1)
    iconFrame.OutlineTop:SetPoint("TOPRIGHT", iconFrame, "TOPRIGHT", x2, y1)
    iconFrame.OutlineTop:SetHeight(t)
    iconFrame.OutlineTop:SetTexture(r, g, b, 1)
    iconFrame.OutlineTop:Show()

    iconFrame.OutlineBottom:ClearAllPoints()
    iconFrame.OutlineBottom:SetPoint("BOTTOMLEFT", iconFrame, "BOTTOMLEFT", x1, y2)
    iconFrame.OutlineBottom:SetPoint("BOTTOMRIGHT", iconFrame, "BOTTOMRIGHT", x2, y2)
    iconFrame.OutlineBottom:SetHeight(t)
    iconFrame.OutlineBottom:SetTexture(r, g, b, 1)
    iconFrame.OutlineBottom:Show()

    iconFrame.OutlineLeft:ClearAllPoints()
    iconFrame.OutlineLeft:SetPoint("TOPLEFT", iconFrame, "TOPLEFT", x1, y1)
    iconFrame.OutlineLeft:SetPoint("BOTTOMLEFT", iconFrame, "BOTTOMLEFT", x1, y2)
    iconFrame.OutlineLeft:SetWidth(t)
    iconFrame.OutlineLeft:SetTexture(r, g, b, 1)
    iconFrame.OutlineLeft:Show()

    iconFrame.OutlineRight:ClearAllPoints()
    iconFrame.OutlineRight:SetPoint("TOPRIGHT", iconFrame, "TOPRIGHT", x2, y1)
    iconFrame.OutlineRight:SetPoint("BOTTOMRIGHT", iconFrame, "BOTTOMRIGHT", x2, y2)
    iconFrame.OutlineRight:SetWidth(t)
    iconFrame.OutlineRight:SetTexture(r, g, b, 1)
    iconFrame.OutlineRight:Show()
end

function NP:Update_TotemIcon(frame, info)
    if not frame then return false end

    local db = self.db and self.db.totems
    local iconFrame = frame.TotemIcon

    local now = GetTime and GetTime() or 0
    if not info and not frame.isTotemPlate and frame.UnitName and frame._bpNonTotemName == frame.UnitName
        and frame._bpNextTotemCheck and now < frame._bpNextTotemCheck then
        return false
    end

    info = info or self:GetTotemInfoByName(frame.UnitName)
    if not info then
        frame._bpNonTotemName = frame.UnitName
        frame._bpNextTotemCheck = now + NONTOTEM_RECHECK_INTERVAL
        if frame._bpTotemKey ~= "none" and iconFrame then
            SetTotemTextureGroupShown(iconFrame, false)
        end
        frame._bpTotemKey = "none"
        frame.isTotemPlate = nil
        frame.showTotemIcon = nil
        frame.showTotemNameplate = nil
        local health = frame.Health
        if health and health._bpTotemLayout then
            health._bpTotemLayout = nil
            InvalidateSharedLayout(frame)
        end
        return false
    end

    frame._bpNonTotemName = nil
    frame._bpNextTotemCheck = nil

    if not frame.isTotemPlate then
        InvalidateSharedLayout(frame)
        if frame.Health then frame.Health._bpTotemLayout = true end
        if self.Clear_CastBar and frame.CastBar then self:Clear_CastBar(frame) end
        if self.Clear_Auras and frame.Auras then self:Clear_Auras(frame) end
        if self.ClearClassIcon and frame.ClassIcon then self:ClearClassIcon(frame) end
        if self.HideAbsorption then self:HideAbsorption(frame) end
    end
    frame.isTotemPlate = true
    if not self:IsTotemAllowed(frame) then
        if self.ResetTargetOpacity then self:ResetTargetOpacity(frame) end
        self:HideTotemPlateElements(frame)
        if iconFrame then SetTotemTextureGroupShown(iconFrame, false) end
        frame._bpTotemKey = "disabled:hidden:" .. (info.key or "")
        frame.showTotemIcon, frame.showTotemNameplate = nil, nil
        return true
    end
    local mode = GetTotemDisplayMode(db)
    if mode == "NAMEPLATES" then
        self:ApplyTotemNameplate(frame, info, db)
        frame._bpTotemKey = "nameplate:" .. (info.key or "")
        return true
    end
    if self.ResetTargetOpacity then self:ResetTargetOpacity(frame) end
    local selected = db.selected or {}
    local full = mode == "FULL" and selected[info.key] == true or nil

    -- The stock plate remains the click target under the passive totem texture.
    local rawPlate = frame:GetParent()
    if rawPlate and rawPlate.SetAlpha and (not rawPlate.GetAlpha or rawPlate:GetAlpha() ~= 1) then rawPlate:SetAlpha(1) end

    if mode == "HIDDEN" then
        self:HideTotemPlateElements(frame)
        if iconFrame then SetTotemTextureGroupShown(iconFrame, false) end
        frame._bpTotemKey = "hidden:" .. (info.key or "")
        frame.showTotemIcon = nil
        frame.showTotemNameplate = nil
        return true
    end

    if full then
        self:ApplyTotemNameplate(frame, info, db, true)
        if frame.Highlight then frame.Highlight:Hide() end
    else
        self:HideTotemPlateElements(frame)
    end

    if selected[info.key] ~= true then
        -- Known but unchecked totem: hide the plate completely in Icon mode.
        if frame._bpTotemKey ~= info.key .. ":hidden" and iconFrame then
            SetTotemTextureGroupShown(iconFrame, false)
        end
        frame._bpTotemKey = info.key .. ":hidden"
        frame.showTotemIcon = nil
        frame.showTotemNameplate = nil
        return true
    end

    if not iconFrame then
        iconFrame = self:Construct_TotemIcon(frame)
        frame.TotemIcon = iconFrame
    end
    frame.showTotemIcon = true
    frame.showTotemNameplate = full

    local size = db.size or 36
    local alpha = db.alpha or 0.85
    local x = db.xOffset or 0
    local y = db.yOffset or 0
    local outline = db.outline or {}
    local friendlyColor = outline.friendlyColor or {}
    local enemyColor = outline.enemyColor or {}
    local color = self:GetTotemColor(frame, info)
    local key = (info.key or "") .. "|" .. mode .. "|" .. tostring(db.glow) .. "|" .. color.r .. color.g .. color.b .. "|"
        .. tostring(db.nameplate.height) .. "|"
        .. (info.icon or "") .. "|"
        .. tostring(size) .. "|"
        .. tostring(alpha) .. "|"
        .. tostring(x) .. "|"
        .. tostring(y) .. "|"
        .. tostring(frame.isTarget) .. "|"
        .. tostring(frame.UnitReaction or "") .. "|"
        .. tostring(outline.enable) .. "|"
        .. tostring(outline.thickness or "") .. "|"
        .. tostring(outline.growth or "") .. "|"
        .. tostring(friendlyColor.r or "") .. "|"
        .. tostring(friendlyColor.g or "") .. "|"
        .. tostring(friendlyColor.b or "") .. "|"
        .. tostring(enemyColor.r or "") .. "|"
        .. tostring(enemyColor.g or "") .. "|"
        .. tostring(enemyColor.b or "")

    if frame._bpTotemKey ~= key then
        self:ConfigureTotemOverlay(iconFrame.IconLayer, frame:GetParent() or frame, 1)
        iconFrame:ClearAllPoints()
        iconFrame:SetWidth(size)
        iconFrame:SetHeight(size)
        iconFrame:SetAlpha(alpha)
        if iconFrame.SetDrawLayer then iconFrame:SetDrawLayer("OVERLAY", 4) end

        if full then y = y + (db.nameplate.height + 14) / 2 end
        iconFrame:SetPoint("CENTER", frame:GetParent() or frame, "CENTER", x, y)
        iconFrame.Glow:SetWidth(size * 128 / 80)
        iconFrame.Glow:SetHeight(size * 128 / 80)
        iconFrame.Glow:SetVertexColor(color.r, color.g, color.b)
        iconFrame.Glow:SetAlpha(db.glow and 1 or 0)
        iconFrame:SetTexture(info.icon or [[Interface\Icons\INV_Misc_QuestionMark]])

        self:ApplyTotemOutline(frame, iconFrame, db)

        if iconFrame.TargetGlow then
            self:ConfigureTotemOverlay(iconFrame.TargetGlow, iconFrame:GetParent(), 1)
            iconFrame.TargetGlow:ClearAllPoints()
            iconFrame.TargetGlow:SetPoint("TOPLEFT", iconFrame, "TOPLEFT", -5, 5)
            iconFrame.TargetGlow:SetPoint("BOTTOMRIGHT", iconFrame, "BOTTOMRIGHT", 5, -5)
            iconFrame.TargetGlow:SetBackdropBorderColor(1, 1, 1, 0.9)
            iconFrame.TargetGlow:SetAlpha(0.9)
        end
        if iconFrame._bpTickFX then
            self:ConfigureTotemOverlay(iconFrame._bpTickFX, iconFrame:GetParent(), 2)
        end
        frame._bpTotemKey = key
    end

    if iconFrame.TargetGlow then
        if frame.isTarget then
            if not iconFrame.TargetGlow:IsShown() then iconFrame.TargetGlow:Show() end
        else
            if iconFrame.TargetGlow:IsShown() then iconFrame.TargetGlow:Hide() end
        end
    end

    if not iconFrame:IsShown() then
        SetTotemTextureGroupShown(iconFrame, true)
    end
    if self.TotemSwipeActive then self:ObserveTotemSwipe(frame, info) end
    return true
end

function NP:Construct_TotemIcon(parent)
    -- Passive layers share a valid strata without changing the native plate.
    local plate = parent:GetParent() or parent
    local layer = CreateFrame("Frame", nil, plate)
    layer:EnableMouse(false)
    layer:SetAllPoints(plate)
    self:ConfigureTotemOverlay(layer, plate, 1)
    local texture = layer:CreateTexture(nil, "ARTWORK")
    texture.IconLayer = layer
    texture:SetWidth(36)
    texture:SetHeight(36)
    texture:SetAlpha(0.85)
    if texture.SetDrawLayer then texture:SetDrawLayer("OVERLAY", 4) end

    texture.TargetGlow = CreateFrame("Frame", nil, layer)
    self:ConfigureTotemOverlay(texture.TargetGlow, layer, 1)
    texture.TargetGlow:EnableMouse(false)
    texture.TargetGlow:SetBackdrop({
        edgeFile = BP.media and BP.media.glowTex or [[Interface\AddOns\BetterPlates\Media\Textures\glowTex.tga]],
        edgeSize = 6,
        insets = {left = 0, right = 0, top = 0, bottom = 0},
    })
    texture.TargetGlow:Hide()

    -- The icon covers 80 of the 128 px of the glow. It lives in the icon layer, so it hides with it.
    texture.Glow = layer:CreateTexture(nil, "OVERLAY")
    texture.Glow:SetTexture(BP.media.iconGlow)
    texture.Glow:SetPoint("CENTER", texture, "CENTER", 0, 0)

    BP:CreateBorder(layer, texture)
    SetTotemTextureGroupShown(texture, false)
    return texture
end
