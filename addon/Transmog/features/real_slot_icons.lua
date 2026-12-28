local Transmog = _G.Transmog

-- The client answers GetInventoryItemTexture and GetInventoryItemQuality for your own gear from
-- the visible item fields, which the server fills with the transmog appearance. The character
-- pane then showed the appearance's icon, and a hidden slot (no such item) looked empty.
-- The item link still names the real item, so both answer from it for your equipped slots.
-- DragonUI's quality borders and other addons read the same functions and follow along.

local GetVisibleTexture = GetInventoryItemTexture
local GetVisibleQuality = GetInventoryItemQuality

local function realItemInfo(unit, slot)
    if not unit or type(slot) ~= "number" or slot < 1 or slot > 19 or not UnitIsUnit(unit, "player") then
        return nil
    end

    local link = GetInventoryItemLink(unit, slot)
    if not link then
        return nil
    end

    local _, _, quality, _, _, _, _, _, _, texture = GetItemInfo(link)
    return texture, quality
end

function GetInventoryItemTexture(unit, slot)
    local texture = realItemInfo(unit, slot)
    if texture then
        return texture
    end
    return GetVisibleTexture(unit, slot)
end

function GetInventoryItemQuality(unit, slot)
    local _, quality = realItemInfo(unit, slot)
    if quality then
        return quality
    end
    return GetVisibleQuality(unit, slot)
end

-- Reuse the character sheet's quality border and its normal refresh path.
local tinted = {}
local function tint(border)
    border:SetVertexColor(244 / 255, 113 / 255, 245 / 255)
    border:Show()
end

if SetItemButtonQuality then
    hooksecurefunc("SetItemButtonQuality", function(button)
        if tinted[button] then tint(button.IconBorder) end
    end)
end

local outlines = {}
local function outlineIcon(button, icon, applied)
    if not button or not icon then return end
    if button.IconBorder and SetItemButtonQuality then
        if applied then
            tinted[button] = true
            tint(button.IconBorder)
        elseif tinted[button] then
            tinted[button] = nil
            local _, quality = realItemInfo("player", button:GetID())
            SetItemButtonQuality(button, quality)
        end
        return
    end

    -- Transmog slots have no native IconBorder. Match ItemButtonTemplate.
    local outline = outlines[button]
    if not applied then
        if outline then outline:Hide() end
        return
    end
    if not outline then
        outline = button:CreateTexture(nil, "OVERLAY")
        outline:SetTexture("Interface\\Common\\WhiteIconFrame")
        outline:SetAllPoints(icon)
        outlines[button] = outline
    end
    tint(outline)
end

function Transmog:RefreshAppearanceBorders()
    for name, slot in pairs(self.inventorySlots) do
        local applied = (self.transmogStatusFromServer[slot] or 0) ~= 0 and GetInventoryItemLink("player", slot)
        local character = "Character" .. name
        outlineIcon(_G[character], _G[character .. "IconTexture"], applied)
        outlineIcon(_G[name], _G[name .. "ItemIcon"], applied)
    end
end

local equipment = CreateFrame("Frame")
equipment:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
equipment:SetScript("OnEvent", function()
    Transmog:RefreshAppearanceBorders()
end)
