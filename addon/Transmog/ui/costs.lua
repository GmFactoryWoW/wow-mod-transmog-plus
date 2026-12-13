local Transmog = _G.Transmog
local L = Transmog.L

local currencyTextLayoutConfigured = false

local function SetApplyButtonText(key)
    local button = TransmogFrameApplyButton
    button:SetDisabledFontObject(key == "Change any Items" and GameFontDisableSmall or GameFontDisable)
    button:SetText(L[key])
end

local function ConfigureCurrencyTextLayout()
    if currencyTextLayoutConfigured then
        return
    end

    TransmogFrameCurrencyText:ClearAllPoints()
    TransmogFrameCurrencyText:SetWidth(100)
    TransmogFrameCurrencyText:SetHeight(14)
    TransmogFrameCurrencyText:SetPoint("RIGHT", TransmogFrameApplyButton, "LEFT", -8, 0)
    TransmogFrameCurrencyText:SetJustifyH("RIGHT")

    currencyTextLayoutConfigured = true
end

function Transmog:IsPreviewingLockedLook()
    return (self.tab == "forms" and self.lockedFormPreview ~= nil)
        or (self.tab == "backpacks" and self.lockedBackpackPreview ~= nil)
end

local unlockPrice
local unlockTimeout = CreateFrame("Frame")
unlockTimeout:Hide()
unlockTimeout:SetScript("OnUpdate", function(frame, elapsed)
    frame.remaining = frame.remaining - elapsed
    if frame.remaining > 0 then return end

    frame:Hide()
    local pending = Transmog.pendingCosmeticUnlock
    Transmog.pendingCosmeticUnlock = nil
    if pending.kind == "backpack" then
        Transmog:aSend("GetBackpacks")
    else
        Transmog:RequestFormLooks()
    end
    if TransmogFrame:IsVisible() then Transmog:calculateCost() end
end)

local function CosmeticUnlockPriceFrame()
    if unlockPrice then return unlockPrice end

    unlockPrice = CreateFrame("Button", nil, TransmogFrame)
    unlockPrice:SetSize(16, 16)
    unlockPrice:SetPoint("RIGHT", TransmogFrameApplyButton, "LEFT", -8, 0)
    unlockPrice.icon = unlockPrice:CreateTexture(nil, "ARTWORK")
    unlockPrice.icon:SetAllPoints()
    unlockPrice.quantity = unlockPrice:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    unlockPrice.quantity:SetPoint("RIGHT", unlockPrice, "LEFT", -4, 0)
    unlockPrice:SetScript("OnEnter", function(frame)
        GameTooltip:SetOwner(frame, "ANCHOR_TOP")
        GameTooltip:SetHyperlink("item:" .. Transmog.cosmeticUnlockItem .. ":0:0:0")
        GameTooltip:Show()
    end)
    unlockPrice:SetScript("OnLeave", function(frame)
        if GameTooltip:IsOwned(frame) then GameTooltip:Hide() end
    end)
    unlockPrice:SetScript("OnHide", unlockPrice:GetScript("OnLeave"))
    return unlockPrice
end

local function LoadCosmeticUnlockIcon(frame, item)
    local icon = GetItemIcon(item)
    frame.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    frame:SetScript("OnUpdate", nil)
    if icon then return end

    local remaining, wait = 5, 0.25
    frame:SetScript("OnUpdate", function(self, elapsed)
        remaining, wait = remaining - elapsed, wait - elapsed
        if wait > 0 then return end

        wait = 0.25
        local texture = GetItemIcon(item)
        if texture then self.icon:SetTexture(texture) end
        if texture or remaining <= 0 then self:SetScript("OnUpdate", nil) end
    end)
end

function Transmog:HideCosmeticUnlockPrice()
    if unlockPrice then unlockPrice:Hide() end
end

function Transmog:UpdateCosmeticUnlockPrice()
    if not self:IsPreviewingLockedLook() or not self.cosmeticUnlockItem then return end

    local frame = CosmeticUnlockPriceFrame()
    local affordable = GetItemCount(self.cosmeticUnlockItem, false) >= self.cosmeticUnlockQuantity
    LoadCosmeticUnlockIcon(frame, self.cosmeticUnlockItem)
    frame.quantity:SetText(self.cosmeticUnlockQuantity)
    frame.quantity:SetTextColor(1, affordable and 0.82 or 0.2, 0)
    frame:Show()
    SetApplyButtonText("Unlock Appearance")
    if affordable and not self.pendingCosmeticUnlock and (self.pendingApplyCount or 0) == 0 then
        TransmogFrameApplyButton:Enable()
    else
        TransmogFrameApplyButton:Disable()
    end
end

function Transmog:OnCosmeticUnlockPrice(item, quantity)
    if item > 0 and quantity > 0 then
        if self.cosmeticUnlockItem ~= item then self:cacheItem(item) end
        self.cosmeticUnlockItem, self.cosmeticUnlockQuantity = item, quantity
    else
        self.cosmeticUnlockItem, self.cosmeticUnlockQuantity = nil, nil
    end
    if self:IsPreviewingLockedLook() and TransmogFrame:IsVisible() then self:calculateCost() end
end

function Transmog:TryBuyCosmeticUnlock()
    local item, quantity = self.cosmeticUnlockItem, self.cosmeticUnlockQuantity
    if not item or self.pendingCosmeticUnlock or (self.pendingApplyCount or 0) > 0
        or GetItemCount(item, false) < quantity then return end

    local kind = self.tab == "backpacks" and "backpack" or self.formKey
    local id = kind == "backpack" and self.lockedBackpackPreview or self.lockedFormPreview
    if not id then return end

    self.cosmeticUnlockRequest = (self.cosmeticUnlockRequest or 0) + 1
    self.pendingCosmeticUnlock = { request = self.cosmeticUnlockRequest, kind = kind, id = id }
    unlockTimeout.remaining = 5
    unlockTimeout:Show()
    TransmogFrameApplyButton:Disable()
    self:aSend("BuyCosmeticUnlock:" .. kind .. ":" .. id .. ":" .. item .. ":" .. quantity
        .. ":" .. self.cosmeticUnlockRequest)
end

function Transmog:OnCosmeticUnlockResult(request, result)
    local pending = self.pendingCosmeticUnlock
    if not pending or pending.request ~= request then return end

    self.pendingCosmeticUnlock = nil
    unlockTimeout:Hide()
    if result == 1 or result == 3 then
        if pending.kind == "backpack" then
            self:OnBackpackUnlocked(pending.id)
        else
            self:OnFormLookPurchased(pending.id)
        end
    elseif result == 2 then
        DEFAULT_CHAT_FRAME:AddMessage(L["Not enough currency items"])
    else
        DEFAULT_CHAT_FRAME:AddMessage(L["Unable to unlock this appearance."])
    end
    if self:IsPreviewingLockedLook() and TransmogFrame:IsVisible() then self:UpdateCosmeticUnlockPrice() end
end

-- Sends a cost calculation request to the server when transmog changes are pending.
function Transmog:calculateCost(to)

	twfdebug("Transmog:calculateCost")
    self:UpdateRemoveAllButton()

	local slots = ""
    local transmogs = 0
    local resets = 0

    for InventorySlotId, data in pairs(self.transmogStatusFromServer) do
        if data ~= self.transmogStatusToServer[InventorySlotId] then
            if self.transmogStatusToServer[InventorySlotId] ~= 0 then
                transmogs = transmogs + 1
				slots = slots .. InventorySlotId-1 .. ":" .. self.transmogStatusToServer[InventorySlotId] .. ","
            else
                resets = resets + 1
            end
        end
    end

    -- Staged illusions go along as "i<slot>:<enchant>"; the server prices them.
    for slot, enchant in pairs(self.illusionStatusToServer) do
        if (self.illusionStatusFromServer[slot] or 0) ~= enchant then
            transmogs = transmogs + 1
            slots = slots .. "i" .. (slot - 1) .. ":" .. enchant .. ","
        end
    end

    local cosmetics = 0
    for _, id in pairs(self.formPending) do
        if id == 0 then resets = resets + 1 else cosmetics = cosmetics + 1 end
    end
    if self.backpackPending ~= nil then
        if self.backpackPending == 0 then resets = resets + 1 else cosmetics = cosmetics + 1 end
    end
    if to == 0 then
        transmogs, resets, cosmetics = 0, 0, 0
    end

    self.costRequest = self.costRequest + 1
    self.waitingForCost = nil
    self.requiresCosmeticQuote = cosmetics > 0
    TransmogFrameCurrencyText:SetText("")
    TransmogFrameCurrencyText:Hide()
    self:HideCosmeticUnlockPrice()
    if self:IsPreviewingLockedLook() then
        TransmogFrameApplyButton:Disable()
        SetApplyButtonText("Apply Transmog")
        self:UpdateCosmeticUnlockPrice()
        return
    end
    if (self.pendingApplyCount or 0) > 0 then
        TransmogFrameApplyButton:Disable()
        return
    end

    if transmogs + cosmetics == 0 then
        if resets > 0 then
            TransmogFrameApplyButton:Enable()
            SetApplyButtonText("Apply Reset")
        else
            SetApplyButtonText("Change any Items")
            TransmogFrameApplyButton:Disable()
        end

    else
        if cosmetics > 0 then slots = slots .. "c:" .. cosmetics .. "," end
        self.waitingForCost = self.costRequest
        TransmogFrameApplyButton:Disable()
        self:aSend("CalculateCost:" .. slots .. "q:" .. self.costRequest)
    end
end

local function formatNumberWithCommas(amount)
    local formatted = tostring(amount)
    while true do
        local newFormatted, k = string.gsub(formatted, "^(-?%d+)(%d%d%d)", '%1,%2')
        formatted = newFormatted
        if k == 0 then
            break
        end
    end
    return formatted
end

-- Converts a copper amount into gold, silver, and copper values.
function formatCurrency(amount)
    local gold = math.floor(amount / 10000)
    local silver = math.floor((amount - gold * 10000) / 100)
    local copper = amount - gold * 10000 - silver * 100
    return copper, silver, gold
end

-- Updates the apply button text and cost display based on server response.
function Transmog:updateCost(cost, canPurchase, request)
    if not self.waitingForCost or (request and request ~= self.waitingForCost) then
        return
    end
    self.waitingForCost = nil
    if not request and self.requiresCosmeticQuote then
        SetApplyButtonText("Appearance price unavailable")
        return
    end
    twfdebug("updateCost cost:" .. cost .. " canPurchase: " .. canPurchase)

    if canPurchase == 1 then
        TransmogFrameApplyButton:Enable()
        SetApplyButtonText("Apply Transmog")
    else
        TransmogFrameApplyButton:Disable()
        SetApplyButtonText("Not enough money")
    end

    if cost > 0 then
        ConfigureCurrencyTextLayout()
        TransmogFrameCurrencyText:Show()
        local copper, silver, gold = formatCurrency(cost)
        local costText = ""

        if gold > 0 then
            costText = formatNumberWithCommas(gold) .. "|TInterface\\MoneyFrame\\UI-GoldIcon:14:14:2:0|t"
        end

        if silver > 0 and gold < 10000 then
            if costText ~= "" then
                costText = costText .. " "
            end
            costText = costText .. silver .. "|TInterface\\MoneyFrame\\UI-SilverIcon:14:14:2:0|t"
        end

        if copper > 0 and gold < 100 then
            if costText ~= "" then
                costText = costText .. " "
            end
            costText = costText .. copper .. "|TInterface\\MoneyFrame\\UI-CopperIcon:14:14:2:0|t"
        end

        TransmogFrameCurrencyText:SetText(costText)
    end
end

-- Converts an item class string (e.g. "Weapon") to its numeric ID.
function Transmog:ItemClassStrToNum(itemClassStr)
	local itemClass = -1

	if itemClassStr then
		if itemClassStr == "Weapon" or itemClassStr == "Arma" or itemClassStr == L["Weapon"] then
			itemClass = 2
		elseif itemClassStr == "Armor" or itemClassStr == "Armadura" or itemClassStr == L["Armor"] then
			itemClass = 4
		end
	end

	if itemClass == -1 then
		twferror(L["Invalid item class "] .. tostring(itemClassStr))
	end

	return itemClass
end

local subclassByName = {}
for _, alias in ipairs({
    { "One-Handed Axes", "Hachas de una mano", 0 },
    { "Two-Handed Axes", "Hachas de dos manos", 1 },
    { "Bows", "Arcos", 2 },
    { "Guns", "Armas de fuego", 3 },
    { "One-Handed Maces", "Mazas de una mano", 4 },
    { "Two-Handed Maces", "Mazas de dos manos", 5 },
    { "Polearms", "Armas de asta", 6 },
    { "One-Handed Swords", "Espadas de una mano", 7 },
    { "Two-Handed Swords", "Espadas de dos manos", 8 },
    { "Staves", "Bastones", 10 },
    { "Fist Weapons", "Armas de puño", 13 },
    { "Daggers", "Dagas", 15 },
    { "Thrown", "Arrojadizas", 16 },
    { "Crossbows", "Ballestas", 18 },
    { "Wands", "Varitas", 19 },
    { "Fishing Poles", "Cañas de pescar", 20 },
    { "Cloth", "Tela", 1 },
    { "Leather", "Cuero", 2 },
    { "Mail", "Malla", 3 },
    { "Plate", "Placas", 4 },
    { "Shields", "Escudos", 6 },
    { "Miscellaneous", "Misceláneo", 0 },
}) do
    local english, spanish, id = unpack(alias)
    subclassByName[english] = id
    subclassByName[spanish] = id
    subclassByName[L[english]] = id
end

-- Converts an item subclass string to its numeric ID, including localized names.
function Transmog:ItemSubclassStrToNum(itemSubclassStr)
    local name = string.gsub(itemSubclassStr or "", "'", "’")
    local subclass = subclassByName[name]
    if subclass then
        return subclass
    end

    twferror(L["Invalid item subclass "] .. name)
    return -1
end
