local BP = _G.BetterPlates

-- Rounded colored border with a soft halo. The icon covers 80 of the 128 px of the texture.
local TEXTURE = [[Interface\AddOns\BetterPlates\Media\Textures\IconGlow.tga]]
local RATIO = 128 / 80
local COLORS = {
    [1] = {0.10, 1.00, 0.10},
    [2] = {0.25, 0.90, 0.85},
}

function BP:ShowAuraGlow(icon, highlight, customColor, customSize)
    if not icon then return end
    local glow = icon.Glow
    if not glow then
        glow = CreateFrame("Frame", nil, icon)
        glow:SetPoint("CENTER", icon, "CENTER", 0, 0)
        glow:SetFrameLevel(icon:GetFrameLevel() + 1)
        glow.Texture = glow:CreateTexture(nil, "ARTWORK")
        glow.Texture:SetTexture(TEXTURE)
        glow.Texture:SetAllPoints(glow)
        icon.Glow = glow
    end
    local size = math.max(0.5, math.min(2.5, tonumber(customSize) or 1))
    glow:SetWidth(icon:GetWidth() * RATIO * size)
    glow:SetHeight(icon:GetHeight() * RATIO * size)
    local c = customColor or COLORS[highlight] or COLORS[1]
    glow.Texture:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
    glow:Show()
end

function BP:HideAuraGlow(icon)
    if icon and icon.Glow then icon.Glow:Hide() end
end
