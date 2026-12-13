local Transmog = _G.Transmog
local L = Transmog.L
local TransmogFrame_Find = string.find
local TransmogFrame_ToNumber = tonumber

-- Updates the UI to reflect current transmog status from the server.
function Transmog:transmogStatus()
	twfdebug("TransmogStatus")

    for InventorySlotId, itemID in pairs(self.transmogStatusFromServer) do
		if itemID ~= 0 then

			if itemID == Transmog.HIDDEN_ITEM_ID then
				if GetInventoryItemLink('player', InventorySlotId) then
					local _, _, eqItemLink = TransmogFrame_Find(GetInventoryItemLink('player', InventorySlotId), "(item:%d+:%d+:%d+:%d+)");
					local eName = GetItemInfo(eqItemLink)
					-- The worn item can be missing from the client cache (nil name).
					if eName then
						self.equippedTransmogs[eName] = L["(Hidden)"]
					else
						self:cacheItem(eqItemLink)
					end
				end
			else

				local TransmogItemName = GetItemInfo(itemID)

				if TransmogItemName then
					if GetInventoryItemLink('player', InventorySlotId) then
						local _, _, eqItemLink = TransmogFrame_Find(GetInventoryItemLink('player', InventorySlotId), "(item:%d+:%d+:%d+:%d+)");
						local eName = GetItemInfo(eqItemLink)
						if eName then
							self.equippedTransmogs[eName] = TransmogItemName
						else
							self:cacheItem(eqItemLink)
						end
					end
				else
					twfdebug("Slot: "..InventorySlotId.. " itemID: " .. itemID)
					self:cacheItem(itemID)
				end
			end
        end
    end

    -- add paperdoll textures
    for slotName, InventorySlotId in pairs(self.inventorySlots) do
        local frame = getglobal(slotName)
        if frame then

            local texture
            local texEx = TransmogFrame_Explode(frame:GetName(), 'Slot')
            texture = string.lower(texEx[1])

            if texture == 'wrist' then
                texture = texture .. 's'
            end
            if texture == 'back' then
                texture = 'chest'
            end

            getglobal(frame:GetName() .. 'ItemIcon'):SetTexture('Interface\\Paperdoll\\ui-paperdoll-slot-' .. texture)
            getglobal(frame:GetName() .. 'NoEquip'):Show()
            getglobal(frame:GetName() .. 'BorderHi'):Hide()

            AddButtonOnEnterTextTooltip(frame, self.inventorySlotNames[InventorySlotId],
                L["There is no equipped item in this slot"], true)
        end
    end

    -- add item textures
    for slotName, InventorySlotId in pairs(self.inventorySlots) do
        self.equippedItems[InventorySlotId] = 0
        if GetInventoryItemLink('player', InventorySlotId) then

            local _, _, eqItemLink = TransmogFrame_Find(GetInventoryItemLink('player', InventorySlotId), "(item:%d+:%d+:%d+:%d+)");
            local itemName, _, _, _, _, _, _, _, _, tex = GetItemInfo(eqItemLink)

            self.equippedItems[InventorySlotId] = self:IDFromLink(eqItemLink)

            local frame = getglobal(slotName)

            if frame then

                frame:Enable()
                frame:SetID(InventorySlotId)

                getglobal(frame:GetName() .. 'AutoCast'):Hide()
                getglobal(frame:GetName() .. 'AutoCast'):SetModel("Interface\\Buttons\\UI-AutoCastButton.mdx")
                getglobal(frame:GetName() .. 'AutoCast'):SetAlpha(0.3)

                getglobal(frame:GetName() .. 'NoEquip'):Hide()

                getglobal(frame:GetName() .. 'Revert'):Hide()

                if self.transmogStatusFromServer[InventorySlotId] and self.transmogStatusFromServer[InventorySlotId] ~= 0 then
                    getglobal(frame:GetName() .. 'BorderHi'):Show()

                    if self.transmogStatusFromServer[InventorySlotId] == Transmog.HIDDEN_ITEM_ID then
                        AddButtonOnEnterTooltipFashion(frame, eqItemLink, L["(Hidden)"], true)

                        local emptyTexture = string.lower(TransmogFrame_Explode(slotName, 'Slot')[1])
                        if emptyTexture == 'wrist' then
                            emptyTexture = emptyTexture .. 's'
                        end
                        if emptyTexture == 'back' then
                            emptyTexture = 'chest'
                        end
                        getglobal(frame:GetName() .. 'ItemIcon'):SetTexture('Interface\\Paperdoll\\ui-paperdoll-slot-' .. emptyTexture)
                    else
                        AddButtonOnEnterTooltipFashion(frame, eqItemLink, self.equippedTransmogs[itemName], true)

                        local _, _, _, _, _, _, _, _, _, TransmogTex = GetItemInfo(self.transmogStatusFromServer[InventorySlotId])

                        getglobal(frame:GetName() .. 'ItemIcon'):SetTexture(TransmogTex)
                    end

                    getglobal(frame:GetName() .. 'Revert'):Show()
                else
                    getglobal(frame:GetName() .. 'BorderHi'):Hide()
                    AddButtonOnEnterTooltipFashion(frame, eqItemLink)
                    getglobal(frame:GetName() .. 'ItemIcon'):SetTexture(tex)
                end
            end
        end
    end

    self:calculateCost()
end

-- An unanswered request (for example after chat throttling) must not leave Apply blocked.
local applyTimeout = CreateFrame("Frame")
applyTimeout:Hide()
applyTimeout:SetScript("OnUpdate", function(frame, elapsed)
    frame.remaining = frame.remaining - elapsed
    if frame.remaining > 0 then return end

    frame:Hide()
    Transmog.pendingApplyCount = 0
    Transmog:aSend("GetTransmogStatus")
    if Transmog.serverSupportsIllusions then Transmog:aSend("GetIllusions") end
    if Transmog.serverSupportsBackpacks then Transmog:aSend("GetBackpacks") end
    if Transmog.serverSupportsForms then Transmog:RequestFormLooks() end
    Transmog:calculateCost()
end)

-- Sends all pending transmog changes to the server.
function Apply_OnClick()
    if Transmog:IsPreviewingLockedLook() then
        Transmog:TryBuyCosmeticUnlock()
        return
    end

    local pending = 0
    for InventorySlotId, itemID in pairs(Transmog.transmogStatusToServer) do
        if Transmog.transmogStatusFromServer[InventorySlotId] ~= itemID then
            pending = pending + 1
        end
    end
    for slot, enchant in pairs(Transmog.illusionStatusToServer) do
        if (Transmog.illusionStatusFromServer[slot] or 0) ~= enchant then
            pending = pending + 1
        end
    end
    for _ in pairs(Transmog.formPending) do
        pending = pending + 1
    end
    if Transmog.backpackPending ~= nil then pending = pending + 1 end
    if pending == 0 or (Transmog.pendingApplyCount or 0) > 0 then return end

    Transmog.pendingApplyCount = pending
    Transmog.waitingForCost = nil
    applyTimeout.remaining = 5
    applyTimeout:Show()
    TransmogFrameApplyButton:Disable()

    for InventorySlotId, itemID in pairs(Transmog.transmogStatusToServer) do
        if Transmog.transmogStatusFromServer[InventorySlotId] ~= itemID then
            if itemID ~= 0 then
                Transmog:aSend("Apply:" .. (InventorySlotId - 1) .. ":" .. itemID)
            else
                Transmog:aSend("Remove:" .. (InventorySlotId - 1))
            end
        end
    end

    for slot, enchant in pairs(Transmog.illusionStatusToServer) do
        if (Transmog.illusionStatusFromServer[slot] or 0) ~= enchant then
            Transmog:aSend("ApplyIllusion:" .. (slot - 1) .. ":" .. enchant)
        end
    end
    if Transmog.backpackPending ~= nil then
        local id = Transmog.backpackPending
        Transmog:aSend("ApplyBackpack:" .. id .. (id ~= 0 and ":paid" or ""))
    end
    for kind, id in pairs(Transmog.formPending) do
        Transmog:aSend("ApplyForm:" .. kind .. ":" .. id .. (id ~= 0 and ":paid" or ""))
    end
end

-- Refresh the cost once the server has answered every change in this application.
function Transmog:FinishApply(success)
    self.pendingApplyCount = math.max(0, (self.pendingApplyCount or 0) - 1)
    if self.pendingApplyCount == 0 then
        applyTimeout:Hide()
        if success == 1 then
            PlaySoundFile("Interface\\AddOns\\Transmog\\assets\\ui_transmogrify_apply.ogg", "Dialog")
        end
        self:transmogStatus()
    end
end

-- Handles the server response after applying transmog changes.
function Transmog:ApplyTransmogResult(success, data)

	twfdebug("ApplyTransmogResult success: "..tostring(success))

	if success == 1 then
		for i, pair in ipairs(data) do
			local slot = pair[1]
			local itemID = pair[2]
			if itemID == 0 then
				Transmog:addTransmogAnim(slot, 'reset')
			else
				Transmog:addTransmogAnim(slot)
			end

			Transmog.transmogStatusFromServer[slot] = itemID
			Transmog.transmogStatusToServer[slot] = itemID
        end
	else
		DEFAULT_CHAT_FRAME:AddMessage(L.ApplyFailed)
		-- Revert pending changes that did not succeed
		for slot, itemID in pairs(Transmog.transmogStatusToServer) do
			if Transmog.transmogStatusFromServer[slot] ~= itemID then
				Transmog.transmogStatusToServer[slot] = Transmog.transmogStatusFromServer[slot] or 0
			end
		end
	end

	Transmog:RefreshPendingGlows()

    Transmog:FinishApply(success)
end
