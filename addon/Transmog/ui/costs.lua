local Transmog = _G.Transmog
local L = Transmog.L

local currencyTextLayoutConfigured = false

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

-- Sends a cost calculation request to the server when transmog changes are pending.
function Transmog:calculateCost(to)

	twfdebug("Transmog:calculateCost")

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

    if to == 0 then
        transmogs = 0
        resets = 0
    end

    if transmogs == 0 then
        if resets > 0 then
            TransmogFrameApplyButton:Enable()
            TransmogFrameApplyButton:SetText(L["Apply Reset"])
        else
            TransmogFrameApplyButton:Disable()
            TransmogFrameApplyButton:SetText(L["Change any Items"])
        end

		TransmogFrameCurrencyText:SetText("")
		TransmogFrameCurrencyText:Hide()
    else
		self:aSend("CalculateCost:"..slots)
		TransmogFrameApplyButton:Disable()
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
function Transmog:updateCost(cost, canPurchase)
    twfdebug("updateCost cost:" .. cost .. " canPurchase: " .. canPurchase)

    if canPurchase == 1 then
        TransmogFrameApplyButton:Enable()
        TransmogFrameApplyButton:SetText(L["Apply Transmog"])
    else
        TransmogFrameApplyButton:Disable()
        TransmogFrameApplyButton:SetText(L["Not enough money"])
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
