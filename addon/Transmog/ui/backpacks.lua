local Transmog = _G.Transmog
local L = Transmog.L

-- Backpacks are previewed here and equipped with Apply. Locked entries show their requirements.
-- The server sends the list
-- (Backpack:<id>:<unlocked>:<phase>:<byItem>:<model>:<name>) and the current choice.

local NO_TRANSMOGS_TEXT = L.NoAppearances

-- Individual progression phase n means this content is cleared.
Transmog.PHASE_NAMES = {
    [1] = L["Molten Core"],
    [2] = L["Onyxia's Lair"],
    [3] = L["Blackwing Lair"],
    [4] = L["Zul'Gurub and the road to Ahn'Qiraj"],
    [5] = L["the Ahn'Qiraj War Effort"],
    [6] = L["the Temple of Ahn'Qiraj"],
    [7] = "Naxxramas",
    [8] = L["the road to Outland"],
    [9] = L["Karazhan, Gruul's Lair and Magtheridon's Lair"],
    [10] = L["Serpentshrine Cavern and Tempest Keep"],
    [11] = L["Hyjal Summit and Black Temple"],
    [12] = L["Zul'Aman"],
    [13] = L["the Sunwell Plateau"],
    [14] = L["Naxxramas, the Eye of Eternity and the Obsidian Sanctum"],
    [15] = "Ulduar",
    [16] = L["the Trial of the Crusader"],
    [17] = L["Icecrown Citadel"],
    [18] = L["the Ruby Sanctum"],
}

local PHASE_NAMES = Transmog.PHASE_NAMES

local ICON_DIR = "Interface\\AddOns\\Transmog\\assets\\backpacks\\"
local NONE_ICON = "Interface\\Icons\\INV_Misc_Bag_08"

-- The visible side of these attachments faces backwards relative to the character.
local BACKPACK_PREVIEW_FACING = math.rad(160)
local DEFAULT_BACKPACK_VIEW = { side = 0, height = 0.4, scale = 2 }
-- Center the rotated mesh within the preview. The model origin is the attachment point.
local BACKPACK_VIEWS = {
    vb_climberspack        = { side = 0,     height = 0.455, scale = 2.142 },
    vb_dragonscalebackpack = { side = 0.060, height = 0.228, scale = 1.647 },
    vb_fishermanspack      = { side = 0.074, height = 0.649, scale = 2.600 },
    vb_halfhillbackpack    = { side = 0.291, height = 0.242, scale = 1.250 },
    vb_kaldoreibackpack    = { side = 0.092, height = 0.556, scale = 2.040 },
    vb_radiantbackpack     = { side = 0.118, height = 0.332, scale = 1.862 },
    vb_tuskarrbackpack     = { side = 0.028, height = 0.695, scale = 2.600 },
    vb_tuskarrtraderspack  = { side = 0.036, height = 0.148, scale = 2.089 },
}

local function findBackpack(list, id)
    for _, entry in ipairs(list) do
        if entry.id == id then
            return entry
        end
    end
end

function Transmog:BackpackUnlockHint(entry)
    if self.cosmeticUnlockItem then return "" end
    if entry.byItem then
        return L["Use the backpack from your introduction letter (in your mailbox) to unlock it."]
    end
    if entry.phase and entry.phase > 0 then
        local phase = PHASE_NAMES[entry.phase] or (L["progression phase "] .. entry.phase)
        return L["Unlocks when you clear "] .. phase .. "."
    end
    return L["Not unlockable yet."]
end

function Transmog:SetBackpacksTabActive(active)
    if not TransmogFrameBackpacksButton then
        return
    end
    self:SetTabLook(TransmogFrameBackpacksButton, active)
    local color = active and HIGHLIGHT_FONT_COLOR_CODE or NORMAL_FONT_COLOR_CODE
    TransmogFrameBackpacksButtonText:SetText(color .. L["Backpacks"])
end

function Transmog:HideBackpackPreview(restoreMannequin)
    local model = self.backpackPreviewModel
    if model and model:IsShown() then
        model:SetScript("OnUpdate", nil)
        self:ForgetPreview(model)
        model:Hide()
    end
    if restoreMannequin then
        TransmogFramePlayerModel:Show()
    end
end

function Transmog:PreviewBackpack(entry)
    if not entry or not entry.model or entry.model == "" then
        self:HideBackpackPreview()
        return
    end

    local model = self.backpackPreviewModel
    if not model then
        model = CreateFrame("PlayerModel", nil, TransmogFrame)
        model:SetAllPoints(TransmogFramePlayerModel)
        model:SetFrameLevel(TransmogFramePlayerModel:GetFrameLevel())
        self:BindPreviewModelControls(model, DEFAULT_BACKPACK_VIEW.scale)
        self.backpackPreviewModel = model
    end

    if model:IsShown() and model.wantKey == entry.model then return end

    local name = entry.model:lower():match("([^/\\]+)%.m2$")
    local view = BACKPACK_VIEWS[name] or DEFAULT_BACKPACK_VIEW
    model:SetScript("OnUpdate", nil)
    model:EnableMouse(false)
    model:EnableMouseWheel(false)
    model:SetAlpha(0)
    model:Show()
    self:ShowPreview(model, { file = entry.model }, nil, false, function()
        self:HideBackpackPreview()
    end, function(readyModel)
        readyModel:SetModelScale(view.scale)
        readyModel:SetFacing(BACKPACK_PREVIEW_FACING)
        readyModel:SetPosition(0, view.side, view.height)
        readyModel:EnableMouse(true)
        readyModel:EnableMouseWheel(true)
        readyModel:SetAlpha(1)
    end)
end

function Transmog:UpdateBackpackSelection(previous)
    local selected = self.lockedBackpackPreview or self.backpackPending or self.backpackChosen
    for i, frame in ipairs(self.ItemButtons) do
        if frame:IsShown() and (not previous or frame.id == previous or frame.id == selected) then
            self:SetTileLook(getglobal('TransmogLook' .. i .. 'Button'), frame.id == selected)
        end
    end
    self:PreviewBackpack(findBackpack(self.backpackList, selected))
end

local function updateBackpackCount(self)
    local unlocked = 0
    for _, entry in ipairs(self.backpackList) do
        if entry.unlocked then
            unlocked = unlocked + 1
        end
    end
    TransmogFrameCollectedCollectedStatus:SetText(L["Backpacks: "] .. unlocked .. "/" .. #self.backpackList)
end

function Transmog:LeaveBackpacksView()
    if self.lockedBackpackPreview then
        self.lockedBackpackPreview = nil
        self:calculateCost()
    end
    self:HideBackpackPreview(true)
    TransmogFrameCollectedBackpackCloakNote:Hide()
    self:SetBackpacksTabActive(false)
    self:HideTilePreviews()
    for i in pairs(self.ItemButtons) do
        local model = getglobal('TransmogLook' .. i .. 'ItemModel')
        if model then
            model:Show()
        end
    end
    TransmogFrameNoTransmogs:SetText(NO_TRANSMOGS_TEXT)
end

function Transmog:OnBackpacksStart()
    self.backpackList = {}
    self.backpackHidesCloak = false
end

function Transmog:OnBackpack(id, unlocked, phase, byItem, model, name)
    table.insert(self.backpackList, {
        id = id, unlocked = unlocked == 1, phase = phase, byItem = byItem == 1, model = model, name = name,
    })
end

local function stageBackpack(self, id)
    self.lockedBackpackPreview = nil
    if id == self.backpackChosen then
        self.backpackPending = nil
    else
        self.backpackPending = id
    end
end

function Transmog:RefreshBackpackCollection()
    if self.tab ~= 'backpacks' or not TransmogFrame:IsVisible() then return end

    if self.lockedBackpackPreview then
        local entry = findBackpack(self.backpackList, self.lockedBackpackPreview)
        if not entry then
            self.lockedBackpackPreview = nil
            self:calculateCost()
        elseif entry.unlocked then
            stageBackpack(self, entry.id)
            self:calculateCost()
        end
    end
    self:RenderBackpacks()
end

function Transmog:OnBackpacksLoaded()
    self.serverSupportsBackpacks = true
    if TransmogFrameBackpacksButton then
        TransmogFrameBackpacksButton:Show()
        self:SetBackpacksTabActive(self.tab == 'backpacks')
    end
    self:RefreshBackpackCollection()
end

function Transmog:OnBackpackStatus(id)
    local previous = self.lockedBackpackPreview or self.backpackPending or self.backpackChosen
    self.backpackChosen = id or 0
    if self.backpackPending == self.backpackChosen then
        self.backpackPending = nil
        self:calculateCost()
    end
    local selected = self.lockedBackpackPreview or self.backpackPending or self.backpackChosen
    if selected ~= previous and self.tab == 'backpacks' and TransmogFrame:IsVisible() then
        self:UpdateBackpackSelection(previous)
    end
end

function Transmog:OnBackpackUnlocked(id)
    local entry = findBackpack(self.backpackList, id)
    if not entry or entry.unlocked then return end

    entry.unlocked = true
    if self.tab ~= 'backpacks' or not TransmogFrame:IsVisible() then return end

    updateBackpackCount(self)
    for i, frame in ipairs(self.ItemButtons) do
        if frame:IsShown() and frame.cosmeticEntry == entry then
            self:UnlockCosmeticTile(frame, getglobal('TransmogLook' .. i .. 'Button'))
            break
        end
    end
    if self.lockedBackpackPreview == id then
        stageBackpack(self, id)
        self:calculateCost()
    end
end

function Transmog:ApplyBackpackResult(success, id)
    if success == 1 then
        self.backpackChosen = id
        self.backpackPending = nil
    elseif success == 2 then
        DEFAULT_CHAT_FRAME:AddMessage(L["Not enough money"])
    else
        self.backpackPending = nil
        DEFAULT_CHAT_FRAME:AddMessage(L["|cffff4444[Transmog]|r Couldn't change the backpack (not unlocked yet?)."])
        if self.tab == 'backpacks' and TransmogFrame:IsVisible() then self:RenderBackpacks() end
    end
    self:FinishApply(success)
end

function Transmog:TryBackpack(id)
    if (self.pendingApplyCount or 0) > 0 then return end
    local entry = findBackpack(self.backpackList, id)
    if id ~= 0 and not entry then return end

    local previous = self.lockedBackpackPreview or self.backpackPending or self.backpackChosen
    if entry and not entry.unlocked then
        self.lockedBackpackPreview = id
    else
        stageBackpack(self, id)
    end
    self:UpdateBackpackSelection(previous)
    self:calculateCost()
end

-- "No backpack", then every backpack in the server's order; locked ones greyed out.
function Transmog:RenderBackpacks()
    self:hideItems(true)
    self:hideItemBorders()
    self:hidePlayerItemsBorders()
    TransmogFrameSplash:Hide()
    TransmogFrameInstructions:Hide()
    TransmogFrameNoTransmogs:Hide()

    updateBackpackCount(self)
    if self.backpackHidesCloak then
        TransmogFrameCollectedBackpackCloakNote:SetText(L["Replaces the cloak"])
        TransmogFrameCollectedBackpackCloakNote:Show()
    else
        TransmogFrameCollectedBackpackCloakNote:Hide()
    end

    local entries = { { id = 0, name = L["No backpack"], unlocked = true, icon = NONE_ICON } }
    for _, entry in ipairs(self.backpackList) do
        table.insert(entries, entry)
    end

    local total = table.getn(entries)
    self.totalPages = math.max(1, self:ceil(total / self.ipp))
    if self.currentPage > self.totalPages then
        self.currentPage = self.totalPages
    end

    local itemIndex = 1
    local row, col = 0, 0
    for index, entry in ipairs(entries) do
        if index > (self.currentPage - 1) * self.ipp and index <= self.currentPage * self.ipp then
            if not self.ItemButtons[itemIndex] then
                self.ItemButtons[itemIndex] = CreateFrame('Frame', 'TransmogLook' .. itemIndex, TransmogFrame, 'TransmogFrameLookTemplate')
            end

            local frame = self.ItemButtons[itemIndex]
            frame:SetPoint("TOPLEFT", TransmogFrame, "TOPLEFT", 263 + col * 90, -105 - 120 * row)
            frame.name = entry.name
            frame.id = entry.id
            frame.cosmeticEntry = entry

            local button = getglobal('TransmogLook' .. itemIndex .. 'Button')
            button:SetID(entry.id)
            getglobal('TransmogLook' .. itemIndex .. 'ButtonRevert'):Hide()
            getglobal('TransmogLook' .. itemIndex .. 'ButtonCheck'):Hide()
            frame.showCosmeticTooltip = AddButtonOnEnterTextTooltip(button, "|cffff80ff" .. entry.name, function()
                if entry.id == 0 then return L["Wear no backpack."] end
                if entry.unlocked then
                    return entry.id == self.backpackChosen and L["You're wearing this backpack."]
                        or L["Click to preview this backpack."]
                end
                return L["|cffff4444Locked.|r "] .. self:BackpackUnlockHint(entry)
            end)

            getglobal('TransmogLook' .. itemIndex .. 'ItemModel'):Hide()
            -- The backpack's own model; its icon for "No backpack", or if the model won't load.
            local model, icon = self:TilePreview(frame, button, "file")
            local function showIcon()
                if not icon:SetTexture(entry.icon or (ICON_DIR .. entry.id)) then
                    icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
                end
                icon:SetDesaturated(not entry.unlocked)
                icon:SetVertexColor(entry.unlocked and 1 or 0.5, entry.unlocked and 1 or 0.5, entry.unlocked and 1 or 0.5)
                icon:Show()
            end
            if entry.id == 0 or not entry.model or entry.model == "" then
                self:ForgetPreview(model)
                model:Hide()
                showIcon()
            else
                icon:Hide()
                model:Show()
                self:ShowPreview(model, { file = entry.model }, 'backpacks', not entry.unlocked, function()
                    model:Hide()
                    showIcon()
                end)
            end

            frame:Show()

            col = col + 1
            if col == 5 then
                row = row + 1
                col = 0
            end
            itemIndex = itemIndex + 1
        end
    end

    self:UpdateBackpackSelection()
    TransmogFramePageText:SetText(L["Page "] .. self.currentPage .. "/" .. self.totalPages)
    if self.currentPage == 1 then
        TransmogFrameLeftArrow:Disable()
    else
        TransmogFrameLeftArrow:Enable()
    end
    if self.currentPage >= self.totalPages then
        TransmogFrameRightArrow:Disable()
    else
        TransmogFrameRightArrow:Enable()
    end
    if self.totalPages > 1 then
        self:showPagination()
    else
        self:hidePagination()
    end
end

function Transmog:ShowBackpacksView()
    TransmogFramePlayerModel:SetScript("OnUpdate", nil)
    TransmogFramePlayerModel:Hide()
    self.currentPage = 1
    self:RenderBackpacks()
end
