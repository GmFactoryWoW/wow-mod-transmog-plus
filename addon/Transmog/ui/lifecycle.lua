local Transmog = _G.Transmog
local L = Transmog.L

-- FrameXML runs before optional addons and character data are ready.
function Transmog:InitializePlayer()
    local _, race = UnitRace("player")
    local _, class = UnitClass("player")
    self.race = string.lower(race)
    self.class = string.lower(class)
    self.faction = UnitFactionGroup("player") == "Alliance" and "A" or "H"
    self:InitializeFormClass(class)

    Transmog:cacheItem(51217)

    TransmogFrameInstructions:SetText(L.ChooseAnItem)
    TransmogFrameNoTransmogs:SetText(Transmog.NO_TRANSMOGS_TEXT)

    -- The bar's XML size loses to its template's, which ran it past the window's right edge.
    TransmogFrameCollected:SetWidth(140)

    if not transmogOutfits then
        transmogOutfits = {}
    end

    UIDropDownMenu_Initialize(TransmogFrameOutfits, OutfitsDropDown_Initialize);
    UIDropDownMenu_SetWidth(TransmogFrameOutfits, 123);
    TransmogFrameSaveOutfit:Disable()
    TransmogFrameDeleteOutfit:Disable()
    UIDropDownMenu_SetText(TransmogFrameOutfits, L["Outfits"])

    Transmog:CacheEquippedGear()

    Transmog:CacheOutfitsItems()

    Transmog.newTransmogAlert:HideAnchor()

    Transmog.delayedLoad:Show()

    if Transmog.class == 'druid' or Transmog.class == 'paladin' or Transmog.class == 'shaman' then
        RangedSlot:Hide()
    end

    local TWFHookSetInventoryItem = GameTooltip.SetInventoryItem
    function GameTooltip.SetInventoryItem(self, unit, slot)
        GameTooltip.itemLink = GetInventoryItemLink(unit, slot)
        return TWFHookSetInventoryItem(self, unit, slot)
    end

    local TWFHookSetBagItem = GameTooltip.SetBagItem
    function GameTooltip.SetBagItem(self, container, slot)
        GameTooltip.itemLink = GetContainerItemLink(container, slot)
        _, GameTooltip.itemCount = GetContainerItemInfo(container, slot)
        return TWFHookSetBagItem(self, container, slot)
    end

    self:RegisterJournalTab()
end

-- Sends initial data requests to the server after the delayed load timer fires.
function Transmog:LoadOnce()

	twfdebug("LoadOnce")
    self:aSend("GetTransmogStatus")
	self:aSend("GetAvailableTransmogs:grouped")
	self:aSend("GetOutfits")
	self:aSend("GetIllusions")
	self:aSend("GetBackpacks")
    self:RequestFormLooks()
end

function Transmog:BindPreviewModelControls(model, baseScale)
    model:EnableMouse(true)
    model:EnableMouseWheel(true)
    model:SetScript("OnMouseUp", function(frame)
        frame:SetScript("OnUpdate", nil)
    end)

    model:SetScript("OnMouseWheel", function(frame, delta)
        delta = delta or arg1
        local zoomBase = baseScale or frame.formPreviewScale
        if zoomBase then
            local scale = frame:GetModelScale() * 1.12 ^ delta
            frame:SetModelScale(math.max(zoomBase * 0.35, math.min(zoomBase * 2, scale)))
            return
        end

        local depth, side, height = frame:GetPosition()
        frame:SetPosition(depth + (delta > 0 and 1 or -1), side, height)
    end)

    model:SetScript("OnMouseDown", function(frame, button)
        button = button or arg1
        local cursorX, cursorY = GetCursorPosition()

        if button == "LeftButton" then
            frame:SetScript("OnUpdate", function(preview)
                local x = GetCursorPosition()
                preview.rotation = preview:GetFacing() + (x - cursorX) / 34
                preview:SetFacing(preview.rotation)
                cursorX = x
            end)
        elseif button == "RightButton" then
            frame:SetScript("OnUpdate", function(preview)
                local x, y = GetCursorPosition()
                local depth, side, height = preview:GetPosition()
                preview:SetPosition(depth, side + (x - cursorX) / 45, height + (y - cursorY) / 45)
                cursorX, cursorY = x, y
            end)
        end
    end)
end

-- Sets up the transmog frame UI, model controls, and initial state when shown.
function TransmogFrame_OnShow()

	twfdebug("TransmogFrame_OnShow start")

    Transmog_switchTab('items')

    Transmog:Reset()

	Transmog:hideItems(false)

    Transmog:BindPreviewModelControls(TransmogFramePlayerModel)
end

-- Cleans up state when the transmog frame is hidden.
function Transmog_OnHide()
    CloseGossip()
    HideUIPanel(GossipFrame)
    GossipFrame:Hide()
	twfdebug("Transmog_OnHide")
    for slot, enchant in pairs(Transmog.illusionStatusFromServer) do
        Transmog.illusionStatusToServer[slot] = enchant
    end

    PlaySound("igCharacterInfoClose");
    Transmog.currentTransmogSlotName = nil
    Transmog.currentTransmogSlot = nil
    Transmog:ResetItemFilters()
    Transmog.formPending = {}
    Transmog.backpackPending = nil
    Transmog.lockedFormPreview = nil
    Transmog.lockedBackpackPreview = nil
    Transmog.waitingForCost = nil
    Transmog:HideCosmeticUnlockPrice()
    TransmogFramePlayerModel:SetScript("OnUpdate", nil)
    Transmog:HideBackpackPreview(true)
    Transmog.currentOutfit = nil
    TransmogFrameSaveOutfit:Disable()
    TransmogFrameDeleteOutfit:Disable()
    UIDropDownMenu_SetText(TransmogFrameOutfits, L["Outfits"])
end

-- Resets the transmog UI to its default state, optionally without re-requesting server data.
function Transmog:Reset(once)

	twfdebug("Reset")

    if not once then
        self.sourcesByItem = {}
        self.missingLooks = nil
        self:aSend("GetTransmogStatus")
        self:aSend("GetAvailableTransmogs:grouped")
        self:aSend("GetIllusions")
        self:aSend("GetBackpacks")
        self:RequestFormLooks()
    end

    local race = self.race or "human"
    if race == "scourge" then race = "undead" end
    TransmogFrameRaceBackground:SetTexture("Interface\\AddOns\\Transmog\\assets\\transmogbackground" .. race)
    if not TransmogFrameRaceBackground:GetTexture() then
        TransmogFrameRaceBackground:SetTexture("Interface\\AddOns\\Transmog\\assets\\transmogbackgroundhuman")
    end
    TransmogFrameSplash:Show()
    TransmogFrameInstructions:Show()
    TransmogFrameApplyButton:Disable()

    self.currentPage = 1

	TransmogFrameCurrencyText:Hide()
    self:UpdateRemoveAllButton()

    if self.tab == 'backpacks' then
        self:RefreshPreviewModel()
    elseif self.tab == 'forms' and TransmogFramePlayerModel.formPreviewScale then
        self:RestoreFormPreviewModel()
    else
        TransmogFramePlayerModel:SetUnit("player")
    end

    Transmog_switchTab(self.tab)
    AddButtonOnEnterTextTooltip(TransmogFrameRevert, L["Reset"])
    AddButtonOnEnterTextTooltip(TransmogFrameRemoveAll, L["Remove all transmogs"], L["Click Apply to confirm"])

end
