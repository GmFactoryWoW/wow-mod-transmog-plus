local Transmog = _G.Transmog
local TransmogFrame_Find = string.find
local TransmogFrame_ToNumber = tonumber

-- Checks whether the player's currently equipped items differ from last known state.
function Transmog:EquippedItemsChanged()
    for _, InventorySlotId in pairs(self.inventorySlots) do
        if GetInventoryItemLink('player', InventorySlotId) then
            local _, _, eqItemLink = TransmogFrame_Find(GetInventoryItemLink('player', InventorySlotId), "(item:%d+:%d+:%d+:%d+)");
            if self.equippedItems[InventorySlotId] ~= self:IDFromLink(eqItemLink) then
                return true
            end
        end
    end
    return false
end

-- Pre-caches all currently equipped items into the client item cache.
function Transmog:CacheEquippedGear()
    for _, InventorySlotId in pairs(self.inventorySlots) do
        if GetInventoryItemLink('player', InventorySlotId) then
            self:cacheItem(GetInventoryItemLink('player', InventorySlotId))
        end
    end
end

-- Pre-caches all items referenced in saved outfits.
function Transmog:CacheOutfitsItems()
    for _, data in pairs(transmogOutfits) do
        for _, itemId in pairs(data) do
            self:QueueItem(itemId)
        end
    end
end

-- Lookups go through a tooltip of our own: every addon that hooks GameTooltip took each one for a
-- hover, and several ask the server something for every item hovered.
local queryTooltip
-- When each item was last asked for: the grid redraws while answers come in.
local askedAt = {}
local ASK_AGAIN = 10

local function askServer(item)
    local now = GetTime()
    if askedAt[item] and now - askedAt[item] < ASK_AGAIN then
        return
    end
    askedAt[item] = now
    if not queryTooltip then
        queryTooltip = CreateFrame("GameTooltip", "TransmogItemQueryTooltip", nil, "GameTooltipTemplate")
    end
    queryTooltip:SetOwner(WorldFrame, "ANCHOR_NONE")
    queryTooltip:SetHyperlink(item)
    queryTooltip:Hide()
end

-- Long lists (every collected look, saved outfits) are looked up a few items at a time. All at once,
-- a large collection overran the server's limit of 2000 waiting packets, which closes the connection.
local QUEUE_BATCH = 5
local QUEUE_INTERVAL = 0.1

local queue, queued, queueHead, queueTail = {}, {}, 1, 0
local queueFrame = CreateFrame("Frame")
queueFrame:Hide()
queueFrame.wait = 0

queueFrame:SetScript("OnUpdate", function(self, elapsed)
    self.wait = self.wait - elapsed
    if self.wait > 0 then
        return
    end
    self.wait = QUEUE_INTERVAL

    local sent = 0
    while queue[queueHead] and sent < QUEUE_BATCH do
        local itemID = queue[queueHead]
        queue[queueHead] = nil
        queueHead = queueHead + 1
        queued[itemID] = nil
        if not GetItemInfo(itemID) then
            Transmog:cacheItem(itemID)
            sent = sent + 1
        end
    end

    if not queue[queueHead] then
        queue, queueHead, queueTail = {}, 1, 0
        self:Hide()
    end
end)

-- Looks an item up in the background. What is on screen uses cacheItem, which asks at once.
function Transmog:QueueItem(itemID)
    itemID = TransmogFrame_ToNumber(itemID)
    if not itemID or itemID == 0 or itemID == self.HIDDEN_ITEM_ID or queued[itemID] or GetItemInfo(itemID) then
        return
    end
    queued[itemID] = true
    queueTail = queueTail + 1
    queue[queueTail] = itemID
    queueFrame:Show()
end

-- Loads item data into the client cache, using an item link or raw ID.
function Transmog:cacheItem(linkOrID)

    if not linkOrID then
        twfdebug("cache item call with null " .. type(linkOrID))
    end

    if linkOrID == self.HIDDEN_ITEM_ID then return end
    if not linkOrID or linkOrID == 0 then
        twfdebug("cache item call with null2 " .. type(linkOrID))
        return
    end

    if TransmogFrame_ToNumber(linkOrID) then
        if GetItemInfo(linkOrID) then
            return true
        else
            local item = "item:" .. linkOrID .. ":0:0:0"
            local _, _, itemLink = TransmogFrame_Find(item, "(item:%d+:%d+:%d+:%d+)");
            linkOrID = itemLink
        end
    else
        if TransmogFrame_Find(linkOrID, "|", 1, true) then
            local _, _, itemLink = TransmogFrame_Find(linkOrID, "(item:%d+:%d+:%d+:%d+)");
            linkOrID = itemLink
            if GetItemInfo(self:IDFromLink(linkOrID)) then
                return true
            end
        end
    end

    askServer(linkOrID)

end
