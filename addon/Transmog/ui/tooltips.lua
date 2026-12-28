local Transmog = _G.Transmog
local L = Transmog.L
-- Shows a text-only tooltip when hovering over a frame.
function AddButtonOnEnterTextTooltip(frame, text, ext, error, anchor, x, y)
    local function showTooltip(self)
        self = self or frame
        local details = ext
        if type(ext) == "function" then details = ext() end
        if anchor and x and y then
            FashionTooltip:SetOwner(self, anchor, x, y)
        else
            FashionTooltip:SetOwner(self, "ANCHOR_RIGHT", -(self:GetWidth() / 4) + 15, -(self:GetHeight() / 4) + 20)
        end
        FashionTooltip:ClearLines()

        if error then
            FashionTooltip:AddLine(FONT_COLOR_CODE_CLOSE .. text)
            FashionTooltip:AddLine("|cffff2020" .. details)
        else
            FashionTooltip:AddLine(HIGHLIGHT_FONT_COLOR_CODE .. text)
            if details then
                FashionTooltip:AddLine(FONT_COLOR_CODE_CLOSE .. details)
            end
        end
        FashionTooltip:Show()
    end
    frame:SetScript("OnEnter", showTooltip)
    frame:SetScript("OnLeave", function(self)
        FashionTooltip:Hide()
    end)
    return showTooltip
end

-- Appearance overrides belong to player slots, even when both weapons have the same item link.
local active = {}
local function clearAppearance(tooltip)
    active[tooltip] = nil
end

local function refreshAppearance(tooltip, state)
    local title = _G[tooltip:GetName() .. "TextLeft1"]
    if not title or not title:GetText() then return end
    local id = Transmog.transmogStatusFromServer[state.slot]
    local name
    if id == Transmog.HIDDEN_ITEM_ID then
        name = L["(Hidden)"]
    elseif id and id ~= 0 then
        name = GetItemInfo(id)
    end
    local current = title:GetText()
    if current ~= state.rendered then state.title = current end
    local text = state.title
    if name then
        text = text .. "\n|cfff471f5" .. string.format(L["Transmogrified to: %s"], name) .. "|r"
        if state.revert then
            text = text .. "\n|cffffd200" .. L["Right-Click to revert"] .. "|r"
        end
    end
    state.rendered = text
    if current ~= text then
        title:SetText(text)
        tooltip:Show()
    end
    state.waiting = id and id ~= 0 and not name
end

function Transmog:RefreshAppearanceTooltips()
    for tooltip, state in pairs(active) do
        refreshAppearance(tooltip, state)
    end
end

local function showAppearance(tooltip, unit, slot, revert)
    if not unit or not slot or not UnitIsUnit(unit, "player") or not GetInventoryItemLink(unit, slot) then return end
    local title = _G[tooltip:GetName() .. "TextLeft1"]
    if not title or not title:GetText() then return end
    local state = active[tooltip]
    if not state or state.slot ~= slot then
        state = { slot = slot, title = title:GetText(), revert = revert, elapsed = 0 }
        active[tooltip] = state
    end
    refreshAppearance(tooltip, state)
end

local function watchTooltip(tooltip)
    tooltip:HookScript("OnTooltipCleared", clearAppearance)
    tooltip:HookScript("OnHide", clearAppearance)
    tooltip:HookScript("OnUpdate", function(self, elapsed)
        local state = active[self]
        if not state or not state.waiting then return end
        state.elapsed = state.elapsed + elapsed
        if state.elapsed >= 0.2 then
            state.elapsed = 0
            refreshAppearance(self, state)
        end
    end)
end

for _, name in ipairs({ "GameTooltip", "ShoppingTooltip1", "ShoppingTooltip2", "ShoppingTooltip3",
    "ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2", "ItemRefShoppingTooltip3" }) do
    local tooltip = _G[name]
    if tooltip then
        watchTooltip(tooltip)
        hooksecurefunc(tooltip, "SetInventoryItem", function(self, unit, slot)
            showAppearance(self, unit, slot)
        end)
    end
end

-- FashionTooltip is created by transmog.xml after this file has loaded.
local watchingFashion
function AddButtonOnEnterTooltipFashion(frame, slot, revert)
    frame:SetScript("OnEnter", function(self)
        if not watchingFashion then
            watchTooltip(FashionTooltip)
            watchingFashion = true
        end
        FashionTooltip:SetOwner(self, "ANCHOR_RIGHT", -(self:GetWidth() / 4) + 10, -(self:GetHeight() / 4))
        FashionTooltip:SetInventoryItem("player", slot)
        showAppearance(FashionTooltip, "player", slot, revert)
        FashionTooltip:Show()
    end)
    frame:SetScript("OnLeave", function()
        FashionTooltip:Hide()
    end)
end
