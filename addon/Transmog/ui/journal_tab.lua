-- The Journal's Transmog tab. With the Journal addon (mod-forever-journal) installed, the
-- transmog window opens inside the Journal's window as one of its tabs, through the same
-- "open anywhere" request /transmog uses (Transmog.OpenAnywhere on the server). Leaving the tab
-- or closing the Journal puts the window back where it was, so the NPC and /transmog work as before.
-- Loaded after transmog.xml: it needs TransmogFrame.

local Transmog = _G.Transmog
local L = Transmog.L

-- Keep the complete appearance window inside the Journal panel.
local FRAME_W, FRAME_H = 750, 506
-- Room left between the content and the Journal's edges, in the Journal's units.
local FIT_MARGIN = 14
local MAX_SCALE = 1.6

local docked = false
local status
local saved -- where the window was before it went into the Journal

-- The sets view pins its strata to the window's when it's made; keep it with the window's.
local function matchSets()
    if TransmogSetsFrame then
        TransmogSetsFrame:SetFrameStrata(TransmogFrame:GetFrameStrata())
        TransmogSetsFrame:SetFrameLevel(TransmogFrame:GetFrameLevel() + 2)
    end
end

-- Fit the original frame and artwork inside the Journal's content area.
local function fit(panel)
    local w, h = panel:GetWidth() or 0, panel:GetHeight() or 0
    local scale = 1
    if w > 2 * FIT_MARGIN and h > 2 * FIT_MARGIN then
        scale = math.min((w - 2 * FIT_MARGIN) / FRAME_W, (h - 2 * FIT_MARGIN) / FRAME_H, MAX_SCALE)
    end
    TransmogFrame:SetScale(scale)
    TransmogFrame:ClearAllPoints()
    TransmogFrame:SetPoint("CENTER", panel, "CENTER", 0, 0)
end

local function dock(panel)
    if docked then return end
    docked = true
    local point, relativeTo, relativePoint, x, y = TransmogFrame:GetPoint(1)
    saved = { point = point, relativeTo = relativeTo, relativePoint = relativePoint, x = x, y = y,
        strata = TransmogFrame:GetFrameStrata(), level = TransmogFrame:GetFrameLevel(),
        scale = TransmogFrame:GetScale() }
    TransmogFrame:SetParent(panel)
    fit(panel)
    TransmogFrame:SetFrameStrata(panel:GetFrameStrata())
    TransmogFrame:SetFrameLevel(panel:GetFrameLevel() + 5)
    matchSets()
    -- Dragging would move it around inside the Journal.
    TransmogFrame:RegisterForDrag()
end

local function undock()
    if not docked then return end
    docked = false
    TransmogFrame:SetParent(UIParent)
    TransmogFrame:SetScale(saved and saved.scale or 1)
    TransmogFrame:ClearAllPoints()
    if saved and saved.point and saved.relativeTo ~= nil and saved.relativeTo ~= TransmogFrame then
        TransmogFrame:SetPoint(saved.point, saved.relativeTo, saved.relativePoint, saved.x, saved.y)
    elseif saved and saved.point then
        TransmogFrame:SetPoint(saved.point, UIParent, saved.relativePoint, saved.x, saved.y)
    else
        TransmogFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
    TransmogFrame:SetFrameStrata(saved and saved.strata or "MEDIUM")
    if saved and saved.level then TransmogFrame:SetFrameLevel(saved.level) end
    matchSets()
    TransmogFrame:RegisterForDrag("LeftButton")
end

-- Whether the server's answer to the tab still has a tab to open the window in: without one, left before
-- the answer came, the window would come up by itself. The answers come in the order they were asked.
function Transmog.JournalWants()
    if (Transmog.journalAsked or 0) == 0 then return true end -- /transmog asked
    Transmog.journalAsked = Transmog.journalAsked - 1
    return docked
end

local tab = {
    key = "appearances",
    name = L["Transmog"],
    order = 70,
    icon = "Interface\\Icons\\INV_Chest_Cloth_17",
    build = function (panel)
        -- The first open docks before the panel's anchors have resolved, when it still reads 0 wide
        -- and fit() falls back to scale 1; this fits it once the panel has its real size.
        panel:HookScript("OnSizeChanged", function (self)
            if docked then fit(self) end
        end)
        status = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        status:SetPoint("CENTER", panel, "CENTER", 0, 0)
        status:SetWidth(460)
    end,
    onShow = function (panel)
        dock(panel)
        if TransmogFrame:IsShown() then
            status:SetText("")
        else
            status:SetText(L.OpeningAppearances)
            Transmog.journalAsked = (Transmog.journalAsked or 0) + 1
            SendAddonMessage(Transmog.prefix, "RequestPortable", "WHISPER", UnitName("player"))
        end
    end,
    onHide = function ()
        if docked and TransmogFrame:IsShown() then TransmogFrame:Hide() end
        undock()
    end,
}

function Transmog:RegisterJournalTab()
    if tab and Journal and Journal.RegisterTab and (Journal.API or 0) >= 1 then
        Journal.RegisterTab(tab)
        tab = nil
    end
end

-- OptionalDeps loads Journal first in standalone mode. FrameXML retries at login.
Transmog:RegisterJournalTab()

-- Without its own frame the window no longer covers the panel, so the waiting text goes once it opens.
TransmogFrame:HookScript("OnShow", function ()
    if docked and status then status:SetText("") end
end)

-- Closing the transmog window while it's in the Journal leaves the tab with a way back.
TransmogFrame:HookScript("OnHide", function ()
    if docked and status then
        status:SetText(L.ClosedAppearances)
    end
end)
