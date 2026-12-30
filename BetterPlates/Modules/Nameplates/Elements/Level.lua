local BP = _G.BetterPlates
local NP = BP:GetModule("NamePlates")

function NP:Update_Level(frame)
    if frame and frame.isTotemPlate then return end
    local unitDB = self:GetLayoutUnitDB(frame)
    local db = unitDB and unitDB.level
    if not db or not db.enable then
        frame.Level:Hide()
        return
    end

    local levelText, r, g, b = self:UnitLevel(frame)
    local level = frame.Level
    if level.SetDrawLayer and not level._bpDrawLayerSet then
        level:SetDrawLayer("OVERLAY", 7)
        level._bpDrawLayerSet = true
    end
    if not level:IsShown() then level:Show() end

    local parent = db.parent == "Nameplate" and frame or frame[db.parent]
    local anchor = db.anchor or "RIGHT"
    local point, justify

    if anchor == "LEFT" then
        point, justify = "BOTTOMLEFT", "LEFT"
    elseif anchor == "MIDDLE" or anchor == "CENTER" then
        point, justify = "BOTTOM", "CENTER"
    else
        point, justify = "BOTTOMRIGHT", "RIGHT"
    end

    -- Development baseline: config Y = 0 means the natural text position above the plate.
    -- Positive Y moves up, negative Y moves down.
    local y = (db.yOffset or 0) + 2

    local relPoint = "TOP" .. (point == "BOTTOMLEFT" and "LEFT" or point == "BOTTOMRIGHT" and "RIGHT" or "")
    local x = db.xOffset or 0
    if level._bpLayoutPoint ~= point
        or level._bpLayoutParent ~= (parent or frame)
        or level._bpLayoutRelPoint ~= relPoint
        or level._bpLayoutX ~= x
        or level._bpLayoutY ~= y then
        level:SetJustifyH(justify)
        level:ClearAllPoints()
        level:SetPoint(point, parent or frame, relPoint, x, y)
        level._bpLayoutPoint = point
        level._bpLayoutParent = parent or frame
        level._bpLayoutRelPoint = relPoint
        level._bpLayoutX = x
        level._bpLayoutY = y
    end
    if level._bpText ~= levelText then
        level:SetText(levelText)
        level._bpText = levelText
    end

    local color = db.manualColor
    if color then
        r, g, b = color.r or 1, color.g or 1, color.b or 1
    else
        r, g, b = r or 1, g or 1, b or 1
    end
    if level._bpR ~= r or level._bpG ~= g or level._bpB ~= b then
        level:SetTextColor(r, g, b)
        level._bpR, level._bpG, level._bpB = r, g, b
    end
end

function NP:Configure_Level(frame)
    if frame and frame.isTotemPlate then return end
    local unitDB = self:GetLayoutUnitDB(frame)
    local db = unitDB and unitDB.level
    if not db then return end
    BP:FontTemplate(frame.Level, BP:FetchMedia("font", db.font), db.fontSize, db.fontOutline)
end

function NP:Construct_Level(frame)
    local parent = frame.TextLayer or frame
    local level = parent:CreateFontString(nil, "OVERLAY")
    level:SetWordWrap(false)
    return level
end
