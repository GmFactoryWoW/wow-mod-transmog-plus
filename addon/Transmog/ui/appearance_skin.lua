-- Original appearance textures shared by the item, illusion, backpack and form views.
local Transmog = _G.Transmog
local ART = "Interface\\AddOns\\Transmog\\assets\\"

function Transmog:SetTabLook(button, active)
    if not button then return end
    button:SetNormalTexture(ART .. (active and "tab_active" or "tab_inactive"))
    button:SetPushedTexture(ART .. "tab_active")
end

function Transmog:SetTileLook(button, selected)
    button:SetNormalTexture(ART .. (selected and "item_bg_selected" or "item_bg_normal"))
end

local SET_INSET = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
}

function Transmog.StyleSetInset(pane)
    pane:SetBackdrop(SET_INSET)
    pane:SetBackdropColor(0.05, 0.05, 0.08, 0.85)
    pane:SetBackdropBorderColor(0.4, 0.4, 0.5, 0.9)
end
