#include "Transmog.h"
#include "Chat.h"
#include "DBCStores.h"
#include "Player.h"
#include "ScriptMgr.h"
#include "StringFormat.h"
#include "Timer.h"
#include "Tokenize.h"
#include "TransmogAddonProtocol.h"
#include "Util.h"
#include "WorldSession.h"
#include <algorithm>
#include <cctype>
#include <charconv>
#include <sstream>
#include <string>
#include <string_view>
#include <system_error>
#include <unordered_map>
#include <vector>

// The addon protocol is carried through player chat messages using colon-delimited fields.
namespace TransmogAddon
{
    constexpr size_t MAX_IDS_PER_CHUNK = 20;
    // Keeps grouped and named messages well inside the client's 255-byte addon message limit.
    constexpr size_t MAX_PAYLOAD = 220;
    // Tooltips list at most this many sources per look.
    constexpr size_t MAX_SOURCES = 40;
    // Most missing looks sent for one request; a search narrows the rest.
    constexpr size_t MAX_MISSING = 1200;
    constexpr size_t MAX_QUERY = 40;

    // GetMissing and GetAvailableTransmogs walk every look on the world thread, GetForms answers with
    // hundreds of messages, and the outfit commands query the database. Addon whispers are never muted
    // by the chat flood check, so each character gets a budget. The burst covers logging in and syncing
    // 50 old outfits, or opening the window three times and applying a full set; scripted loops run out.
    constexpr float REQUEST_BURST = 40.0f;
    constexpr float REQUEST_RATE = 4.0f;

    struct RequestBudget
    {
        float tokens = REQUEST_BURST;
        uint32 lastRefill = 0;
    };

    std::unordered_map<ObjectGuid::LowType, RequestBudget> sBudgets;

    bool TakeToken(RequestBudget& budget, float cost)
    {
        uint32 now = getMSTime();
        if (budget.lastRefill)
            budget.tokens = std::min(REQUEST_BURST, budget.tokens + getMSTimeDiff(budget.lastRefill, now) * REQUEST_RATE / 1000.0f);
        budget.lastRefill = now;
        if (budget.tokens < cost)
            return false;
        budget.tokens -= cost;
        return true;
    }

    // The addon can't ask again for a dropped request, so whatever it sends in a row stays cheap:
    // Apply goes out once per slot, the old-outfit sync sends up to 50 SaveOutfit at once, and
    // tooltips ask once per item they haven't seen.
    float CostOf(std::string const& command)
    {
        if (command == "GetForms")
            return 4.0f;
        if (command == "GetMissing" || command == "GetAvailableTransmogs" || command == "GetOutfits")
            return 2.0f;
        if (command == "SaveOutfit" || command == "Apply" || command == "Remove" || command == "ApplyIllusion"
            || command == "GetSources" || command == "GetCollectionStatus" || command == "GetTransmogStatus"
            || command == "CalculateCost" || command == "ApplyBackpack" || command == "ApplyForm"
            || command == "BuyCosmeticUnlock")
            return 0.5f;
        return 1.0f;
    }

    void ForgetBudget(Player* player)
    {
        sBudgets.erase(player->GetGUID().GetCounter());
    }

    // Reject partial numeric tokens so malformed addon requests cannot be accepted.
    bool ParseUint32(std::string_view text, uint32& value)
    {
        if (text.empty())
            return false;

        auto parsed = std::from_chars(text.data(), text.data() + text.size(), value, 10);
        return parsed.ec == std::errc{} && parsed.ptr == text.data() + text.size();
    }

// Prefix every response so the addon can distinguish module traffic from normal chat.
    void SendToClient(Player* player, std::string const& payload)
    {
        if (!player || !player->GetSession())
            return;

        std::string full = std::string(PREFIX) + "\t" + payload;

        WorldPacket data;
        ChatHandler::BuildChatPacket(data, CHAT_MSG_WHISPER, LANG_ADDON, player, player, full);
        player->GetSession()->SendPacket(&data);
    }

    void SendOpen(Player* player)
    {
        SendToClient(player, "Open");
    }

    // Invalidate a client-side tooltip result when the server records a new appearance.
    void SendCollectionUpdated(Player* player, uint32 itemId)
    {
        SendToClient(player, "CollectionUpdated:" + std::to_string(itemId));
    }

    void SendIllusionCollected(Player* player, uint32 enchantId)
    {
        SendToClient(player, "IllusionCollected:" + std::to_string(enchantId));
    }

    // Splits "header + token:token:..." into messages under MAX_PAYLOAD without splitting a token.
    void SendTokens(Player* player, std::string const& header, std::vector<std::string> const& tokens)
    {
        std::string line;
        for (std::string const& token : tokens)
        {
            if (!line.empty() && header.size() + line.size() + 1 + token.size() > MAX_PAYLOAD)
            {
                SendToClient(player, header + line);
                line.clear();
            }
            if (!line.empty())
                line += ':';
            line += token;
        }
        if (!line.empty())
            SendToClient(player, header + line);
    }

    // Grouped variant, requested by addons that understand it (GetAvailableTransmogs:grouped).
    // A token is one look: "lead,source,source". A look too long for one message continues in
    // tokens starting with '+'. The count in the header is the number of looks.
    void SendAvailableGroupsForSlot(Player* player, uint8 slot)
    {
        Item* targetItem = player->GetItemByPos(INVENTORY_SLOT_BAG_0, slot);
        ItemTemplate const* targetTemplate = targetItem ? targetItem->GetTemplate() : nullptr;
        uint32 bucket = targetTemplate ? uint32(targetTemplate->Class) + uint32(targetTemplate->SubClass) : 0;

        auto groups = Transmog::GetValidAppearanceGroups(player, targetTemplate, slot);
        std::string header = "AvailableTransmogs:" + std::to_string(uint32(slot)) + ":" + std::to_string(bucket) + ":" + std::to_string(groups.size()) + ":";

        std::vector<std::string> tokens;
        size_t const tokenBudget = MAX_PAYLOAD - header.size();
        for (auto const& group : groups)
        {
            std::string token;
            for (ItemTemplate const* proto : group)
            {
                std::string id = std::to_string(proto->ItemId);
                if (!token.empty() && token.size() + 1 + id.size() > tokenBudget)
                {
                    tokens.push_back(token);
                    token = "+" + id;
                    continue;
                }
                token += token.empty() ? id : "," + id;
            }
            tokens.push_back(token);
        }

        SendToClient(player, header + "start");
        SendTokens(player, header, tokens);
        SendToClient(player, header + "end");
    }

// Status contains only non-empty slot overrides for compact client synchronization.
    void SendStatus(Player* player)
    {
        std::ostringstream out;
        uint32 count = 0;
        for (uint8 slot = EQUIPMENT_SLOT_START; slot < EQUIPMENT_SLOT_END; ++slot)
        {
            uint32 fakeEntry = sTransmog->GetSlotAppearance(player->GetGUID(), slot);
            if (fakeEntry == 0)
                continue;

            out << ":" << uint32(slot) << "," << fakeEntry;
            ++count;
        }

        if (count == 0)
        {
            SendToClient(player, "TransmogStatus:0");
            return;
        }

        SendToClient(player, "TransmogStatus:" + std::to_string(count) + out.str());
    }

// Send one slot in bounded chunks because appearance lists can be large.
    void SendAvailableForSlot(Player* player, uint8 slot)
    {
        Item* targetItem = player->GetItemByPos(INVENTORY_SLOT_BAG_0, slot);
        ItemTemplate const* targetTemplate = targetItem ? targetItem->GetTemplate() : nullptr;
        uint32 bucket = targetTemplate ? uint32(targetTemplate->Class) + uint32(targetTemplate->SubClass) : 0;

        std::vector<ItemTemplate const*> appearances = Transmog::GetValidAppearances(player, targetTemplate);
        uint32 amount = static_cast<uint32>(appearances.size());

        std::string header = "AvailableTransmogs:" + std::to_string(uint32(slot)) + ":" + std::to_string(bucket) + ":" + std::to_string(amount) + ":";

        SendToClient(player, header + "start");

        size_t i = 0;
        while (i < appearances.size())
        {
            std::ostringstream chunk;
            // Send appearance IDs in bounded chunks to match the addon protocol.
            size_t end = std::min(i + MAX_IDS_PER_CHUNK, appearances.size());
            for (size_t j = i; j < end; ++j)
            {
                if (j != i)
                    chunk << ":";
                chunk << appearances[j]->ItemId;
            }
            SendToClient(player, header + chunk.str());
            i = end;
        }

        SendToClient(player, header + "end");
    }

    void SendAvailableAll(Player* player, bool grouped)
    {
        for (uint8 slot = EQUIPMENT_SLOT_START; slot < EQUIPMENT_SLOT_END; ++slot)
        {
            if (Transmog::GetSlotName(slot).empty())
                continue;

            if (grouped)
                SendAvailableGroupsForSlot(player, slot);
            else
                SendAvailableForSlot(player, slot);
        }
    }

// The client receives either a failure flag or the applied slot and entry pair.
    void SendApplyResult(Player* player, bool success, uint8 slot, uint32 itemEntry)
    {
        if (!success)
        {
            SendToClient(player, "ApplyTransmogResult:0");
            return;
        }

        SendToClient(player, "ApplyTransmogResult:1:" + std::to_string(uint32(slot)) + "," + std::to_string(itemEntry));
    }

    void SendCost(Player* player, uint64 cost, uint32 request)
    {
        uint32 const canPurchase = player->GetMoney() >= cost ? 1 : 0;
        SendToClient(player, "TransmogCost:" + std::to_string(cost) + ":" + std::to_string(canPurchase)
            + ":" + std::to_string(request));
    }

    void SendCosmeticUnlockPrice(Player* player)
    {
        SendToClient(player, "CosmeticUnlockPrice:" + std::to_string(sTransmog->CosmeticUnlockItem)
            + ":" + std::to_string(sTransmog->CosmeticUnlockQuantity));
    }

    void HandleGetTransmogStatus(Player* player, std::string const&)
    {
        SendStatus(player);
        SendCosmeticUnlockPrice(player);
    }

    // Answer collection-status requests from the account collection cache.
    void HandleGetCollectionStatus(Player* player, std::string const& args)
    {
        uint32 itemId;
        if (!ParseUint32(args, itemId) || itemId == 0)
            return;

        ItemTemplate const* itemTemplate = sObjectMgr->GetItemTemplate(itemId);
        if (!itemTemplate ||
            (itemTemplate->Class != ITEM_CLASS_ARMOR && itemTemplate->Class != ITEM_CLASS_WEAPON) ||
            TransmogRules_CanNeverTransmog(itemTemplate))
        {
            SendToClient(player, "CollectionStatus:" + std::to_string(itemId) + ":2");
            return;
        }

        uint32 accountId = player->GetSession()->GetAccountId();
        sTransmog->LoadCollectionForAccount(accountId);

        // Like retail, the look counts as collected when any item with the same model is.
        bool collected = sTransmog->IsAppearanceKnown(accountId, itemTemplate);

        SendToClient(player, "CollectionStatus:" + std::to_string(itemId) + ":" + (collected ? "1" : "0"));
    }

    void HandleGetAvailableTransmogs(Player* player, std::string const& args)
    {
        SendAvailableAll(player, args == "grouped");
    }

    // Every item sharing this item's look, collected or not: "Sources:<item>:<id>,<0|1>:...".
    void HandleGetSources(Player* player, std::string const& args)
    {
        uint32 itemId;
        if (!ParseUint32(args, itemId))
            return;

        std::string header = "Sources:" + std::to_string(itemId) + ":";
        ItemTemplate const* proto = sObjectMgr->GetItemTemplate(itemId);
        std::vector<uint32> const* sources = proto ? sTransmog->GetDisplaySources(proto->DisplayInfoID) : nullptr;

        uint32 accountId = player->GetSession()->GetAccountId();
        std::vector<std::string> tokens;
        if (sources)
        {
            std::shared_lock<std::shared_mutex> lock(sTransmog->collectionMutex);
            auto accountIt = sTransmog->collectionCache.find(accountId);
            for (uint32 source : *sources)
            {
                if (tokens.size() >= MAX_SOURCES)
                    break;
                bool collected = accountIt != sTransmog->collectionCache.end() && accountIt->second.contains(source);
                tokens.push_back(std::to_string(source) + (collected ? ",1" : ",0"));
            }
        }

        SendToClient(player, header + "start");
        SendTokens(player, header, tokens);
        SendToClient(player, header + "end");
    }

    std::string LowerAscii(std::string_view text)
    {
        std::string out(text);
        std::transform(out.begin(), out.end(), out.begin(), [](unsigned char c) { return char(std::tolower(c)); });
        return out;
    }

    // Looks the account hasn't collected that the item in this slot could take, one item each:
    // "MissingLooks:<seq>:<total>:start", "MissingLooks:<seq>:<total>:<id>:<id>...", "...:end".
    // Args are "<seq>:<slot>[:<query>[:<class>:<subclass>[:<sort>]]]"; seq is echoed so the addon
    // can drop stale answers. A query keeps looks with any usable source whose name contains it;
    // a class and subclass keep only sources of that item type. Sort is 0 quality, 1 name,
    // 2 item level. Total counts every match, even past MAX_MISSING.
    void HandleGetMissing(Player* player, std::string const& args)
    {
        std::vector<std::string_view> parts = Acore::Tokenize(args, ':', true);
        uint32 seq, slot;
        if (parts.size() < 2 || !ParseUint32(parts[0], seq) || !ParseUint32(parts[1], slot) || slot >= EQUIPMENT_SLOT_END)
            return;

        std::string query = parts.size() > 2 ? LowerAscii(parts[2].substr(0, MAX_QUERY)) : std::string();

        // An empty or missing type field means any type.
        uint32 typeClass = 0, typeSubclass = 0;
        bool byType = parts.size() > 4 && ParseUint32(parts[3], typeClass) && ParseUint32(parts[4], typeSubclass);
        uint32 sortMode = 0;
        if (parts.size() > 5)
            ParseUint32(parts[5], sortMode);

        Item* targetItem = player->GetItemByPos(INVENTORY_SLOT_BAG_0, slot);
        ItemTemplate const* targetTemplate = targetItem ? targetItem->GetTemplate() : nullptr;

        std::vector<ItemTemplate const*> missing;
        if (targetTemplate)
        {
            uint32 accountId = player->GetSession()->GetAccountId();
            sTransmog->LoadCollectionForAccount(accountId);

            std::shared_lock<std::shared_mutex> lock(sTransmog->collectionMutex);
            auto knownIt = sTransmog->displayCache.find(accountId);
            for (auto const& [display, sources] : sTransmog->displaySources)
            {
                if (knownIt != sTransmog->displayCache.end() && knownIt->second.contains(display))
                    continue;

                // The tile shows the best-quality usable source, preferring one the search named.
                ItemTemplate const* lead = nullptr;
                ItemTemplate const* leadMatch = nullptr;
                for (uint32 id : sources)
                {
                    ItemTemplate const* proto = sObjectMgr->GetItemTemplate(id);
                    if (!proto || !TransmogRules_CanTransmogrifyItemWithItem(player, targetTemplate, proto))
                        continue;
                    if (byType && (proto->Class != typeClass || proto->SubClass != typeSubclass))
                        continue;

                    if (!lead || proto->Quality > lead->Quality)
                        lead = proto;
                    if (!query.empty() && LowerAscii(proto->Name1).find(query) != std::string::npos &&
                        (!leadMatch || proto->Quality > leadMatch->Quality))
                        leadMatch = proto;
                }

                if (ItemTemplate const* shown = query.empty() ? lead : leadMatch)
                    missing.push_back(shown);
            }
        }

        std::sort(missing.begin(), missing.end(), [sortMode](ItemTemplate const* a, ItemTemplate const* b)
        {
            if (sortMode == 2 && a->ItemLevel != b->ItemLevel)
                return a->ItemLevel > b->ItemLevel;
            if (sortMode != 1 && a->Quality != b->Quality)
                return a->Quality > b->Quality;
            return a->Name1 < b->Name1;
        });

        std::string header = "MissingLooks:" + std::to_string(seq) + ":" + std::to_string(missing.size()) + ":";
        std::vector<std::string> tokens;
        for (size_t i = 0; i < missing.size() && i < MAX_MISSING; ++i)
            tokens.push_back(std::to_string(missing[i]->ItemId));

        SendToClient(player, header + "start");
        SendTokens(player, header, tokens);
        SendToClient(player, header + "end");
    }

    // Outfit data is "slot,item;slot,item" with the addon's 1-based slot numbers.
    bool NormalizeOutfitData(std::string_view data, std::string& out)
    {
        out.clear();
        for (std::string_view pair : Acore::Tokenize(data, ';', false))
        {
            size_t comma = pair.find(',');
            uint32 slot;
            uint32 item;
            if (comma == std::string_view::npos || !ParseUint32(pair.substr(0, comma), slot) ||
                !ParseUint32(pair.substr(comma + 1), item) || slot < 1 || slot > EQUIPMENT_SLOT_END)
                return false;
            if (!out.empty())
                out += ';';
            out += std::to_string(slot) + "," + std::to_string(item);
        }
        return !out.empty() || data.empty();
    }

    bool IsValidOutfitName(std::string const& name)
    {
        if (name.empty() || name.size() > 48)
            return false;
        for (unsigned char c : name)
            if (c < 0x20 || c == '|' || c == 0x7F)
                return false;
        return true;
    }

    void HandleGetOutfits(Player* player, std::string const&)
    {
        SendToClient(player, "Outfits:start");
        QueryResult result = CharacterDatabase.Query("SELECT name, data FROM mod_transmog_plus_outfits WHERE account_id = {} ORDER BY name",
            player->GetSession()->GetAccountId());
        if (result)
        {
            do
            {
                SendToClient(player, "Outfit:" + (*result)[1].Get<std::string>() + ":" + (*result)[0].Get<std::string>());
            } while (result->NextRow());
        }
        SendToClient(player, "Outfits:end");
    }

    // "SaveOutfit:<data>:<name>"; the name comes last so it may contain ':'.
    void HandleSaveOutfit(Player* player, std::string const& args)
    {
        size_t colon = args.find(':');
        if (colon == std::string::npos)
            return;

        std::string data;
        std::string name = args.substr(colon + 1);
        if (!NormalizeOutfitData(std::string_view(args).substr(0, colon), data) || !IsValidOutfitName(name))
            return;

        uint32 accountId = player->GetSession()->GetAccountId();
        std::string escaped = name;
        CharacterDatabase.EscapeString(escaped);

        QueryResult count = CharacterDatabase.Query("SELECT COUNT(*), CAST(COALESCE(SUM(name = '{}'), 0) AS UNSIGNED) FROM mod_transmog_plus_outfits WHERE account_id = {}", escaped, accountId);
        if (count && (*count)[0].Get<uint64>() >= MAX_OUTFITS_PER_ACCOUNT && !(*count)[1].Get<uint64>())
        {
            SendToClient(player, "OutfitRejected:" + name);
            return;
        }

        CharacterDatabase.Execute("REPLACE INTO mod_transmog_plus_outfits (account_id, name, data) VALUES ({}, '{}', '{}')", accountId, escaped, data);
    }

    void HandleDeleteOutfit(Player* player, std::string const& name)
    {
        if (!IsValidOutfitName(name))
            return;

        std::string escaped = name;
        CharacterDatabase.EscapeString(escaped);
        CharacterDatabase.Execute("DELETE FROM mod_transmog_plus_outfits WHERE account_id = {} AND name = '{}'", player->GetSession()->GetAccountId(), escaped);
    }

    void SendIllusionStatus(Player* player)
    {
        SendToClient(player, "IllusionStatus:" + std::to_string(sTransmog->GetSlotIllusion(player->GetGUID(), EQUIPMENT_SLOT_MAINHAND)) + ":"
            + std::to_string(sTransmog->GetSlotIllusion(player->GetGUID(), EQUIPMENT_SLOT_OFFHAND)));
    }

    void SendBackpackUnlocked(Player* player, uint32 backpackId)
    {
        SendToClient(player, "BackpackUnlocked:" + std::to_string(backpackId));
    }

    void SendBackpackStatus(Player* player)
    {
        Transmog::BackpackEntry const* chosen = sTransmog->GetChosenBackpack(player);
        SendToClient(player, "BackpackStatus:" + std::to_string(chosen ? chosen->id : 0));
    }

    // Every backpack compatible with this character, in display order:
    // Send the cloak setting and the list between "Backpacks:start" and "Backpacks:end",
    // followed by the current choice. Backpacks being off sends nothing, so the addon hides the tab.
    void HandleGetBackpacks(Player* player, std::string const&)
    {
        if (!sTransmog->BackpacksEnable)
            return;

        ObjectGuid guid = player->GetGUID();
        LocaleConstant locale = player->GetSession()->GetSessionDbLocaleIndex();
        SendToClient(player, "Backpacks:start");
        SendToClient(player, sTransmog->BackpacksHideCloak ? "BackpackHideCloak:1" : "BackpackHideCloak:0");
        for (Transmog::BackpackEntry const& entry : sTransmog->backpacks)
        {
            if (!entry.MatchesPlayer(player))
                continue;

            std::string line = "Backpack:" + std::to_string(entry.id) + ":"
                + (sTransmog->IsBackpackUnlocked(guid, entry.id) ? "1" : "0") + ":"
                + std::to_string(entry.unlockPhase) + ":" + (entry.unlockItem ? "1" : "0") + ":"
                + entry.model + ":" + std::string(entry.GetName(locale));
            SendToClient(player, line.substr(0, MAX_PAYLOAD));
        }
        SendToClient(player, "Backpacks:end");
        SendBackpackStatus(player);
    }

    // Older clients apply on a single click. They must explicitly confirm a paid change.
    bool TakePriceConfirmation(std::string_view& args)
    {
        constexpr std::string_view confirmation = ":paid";
        if (!args.ends_with(confirmation))
            return false;

        args.remove_suffix(confirmation.size());
        return true;
    }

    uint32 CosmeticApplyStatus(TransmogApplyResult result)
    {
        if (result == TransmogApplyResult::NotEnoughMoney)
            return 2;

        return result == TransmogApplyResult::Success || result == TransmogApplyResult::AlreadyApplied;
    }

    // "ApplyBackpack:<id>:paid", 0 to take it off for free.
    void HandleApplyBackpack(Player* player, std::string_view args)
    {
        bool const confirmed = TakePriceConfirmation(args);
        uint32 id;
        if (!sTransmog->BackpacksEnable || !ParseUint32(args, id) || (!confirmed && sTransmog->GetCosmeticCost(id)))
        {
            SendToClient(player, "ApplyBackpackResult:0:0");
            return;
        }

        TransmogApplyResult result = sTransmog->ApplyBackpack(player, id);
        SendToClient(player, "ApplyBackpackResult:" + std::to_string(CosmeticApplyStatus(result)) + ":"
            + std::to_string(id));
        SendBackpackStatus(player);
    }

    void SendFormsUnlocked(Player* player, uint8 phase)
    {
        std::vector<std::string> tokens;
        for (Transmog::FormEntry const& entry : sTransmog->forms)
            if (Transmog::FormKindClass(entry.kind) == player->getClass() && sTransmog->IsFormUnlocked(player, entry))
                tokens.push_back(std::string(Transmog::FormKindName(entry.kind)) + "," + std::to_string(entry.displayId));

        if (tokens.empty())
            return;

        SendTokens(player, "FormUnlockDelta:", tokens);
        // Older addons still reload the list once when they receive this message.
        SendToClient(player, "FormsUnlocked:" + std::to_string(phase) + ":delta");
    }

    // "FormStatus:<form>=<display>,..." for every form, totem element or summon kind of the
    // player's class; 0 = the default look.
    void SendFormStatus(Player* player)
    {
        std::string line = "FormStatus:";
        bool first = true;
        for (uint8 i = 0; i < Transmog::FORM_KIND_COUNT; ++i)
        {
            Transmog::FormKind kind = Transmog::FormKind(i);
            if (Transmog::FormKindClass(kind) != player->getClass())
                continue;
            line += std::string(first ? "" : ",") + Transmog::FormKindName(kind) + "="
                + std::to_string(sTransmog->GetChosenForm(player->GetGUID(), kind));
            first = false;
        }
        SendToClient(player, line);
    }

    // Every class look, unlocked or not, in display order: "Forms:start:<phase>",
    // "FormDefault:<form>:<preview creature>", followed by
    // "Form:<display>:<unlocked>:<phase>:<form>:<preview creature>:<name>"..., "Forms:end", then
    // the choices. A look that also waits for a spell is followed by "FormSpell:<display>:<spell
    // id>": numbers only, so older addons' substring checks never match it, and the addon reads
    // the name from the client's Spell.dbc. The class's configuration controls whether the addon gets the tab.
    void HandleGetForms(Player* player, std::string const& args)
    {
        if (!sTransmog->FormClassEnabled(player->getClass()))
            return;

        // Older clients would display the druid picker for these two classes.
        if ((player->getClass() == CLASS_MAGE || player->getClass() == CLASS_DEATH_KNIGHT) && args != "summons")
            return;

        // The tiles preview each look through a creature, and a 3.3.5 model frame only shows a
        // creature the client already has cached: send them all first (query responses).
        for (Transmog::FormEntry const& entry : sTransmog->forms)
            if (Transmog::FormKindClass(entry.kind) == player->getClass())
                if (CreatureTemplate const* creature = sObjectMgr->GetCreatureTemplate(entry.previewCreature))
                    player->GetSession()->SendPacket(&creature->queryData);

        LocaleConstant const locale = player->GetSession()->GetSessionDbLocaleIndex();
        SendToClient(player, "Forms:start:" + std::to_string(sTransmog->GetProgressionPhase(player)));
        for (uint8 i = 0; i < Transmog::FORM_KIND_COUNT; ++i)
        {
            Transmog::FormKind const kind = Transmog::FormKind(i);
            if (Transmog::FormKindClass(kind) != player->getClass())
                continue;

            uint32 const preview = sTransmog->GetDefaultFormPreview(player, kind);
            if (CreatureTemplate const* creature = sObjectMgr->GetCreatureTemplate(preview))
            {
                player->GetSession()->SendPacket(&creature->queryData);
                SendToClient(player, Acore::StringFormat("FormDefault:{}:{}", Transmog::FormKindName(kind), preview));
            }
        }
        for (Transmog::FormEntry const& entry : sTransmog->forms)
        {
            if (Transmog::FormKindClass(entry.kind) != player->getClass())
                continue;

            std::string line = "Form:" + std::to_string(entry.displayId) + ":"
                + (sTransmog->IsFormUnlocked(player, entry) ? "1" : "0") + ":"
                + std::to_string(entry.unlockPhase) + ":" + Transmog::FormKindName(entry.kind) + ":"
                + std::to_string(entry.previewCreature) + ":" + std::string(entry.GetName(locale));

            // End at a UTF-8 character boundary when a localised name exceeds the message limit.
            size_t length = std::min(line.size(), MAX_PAYLOAD);
            while (length < line.size() && (static_cast<unsigned char>(line[length]) & 0xC0) == 0x80)
                --length;

            SendToClient(player, line.substr(0, length));
            if (entry.unlockSpell)
                SendToClient(player, "FormSpell:" + std::to_string(entry.displayId) + ":" + std::to_string(entry.unlockSpell));
        }
        SendToClient(player, "Forms:end");
        SendFormStatus(player);
    }

    // "ApplyForm:<form>:<display>:paid", display 0 for the default look.
    void HandleApplyForm(Player* player, std::string_view args)
    {
        bool const confirmed = TakePriceConfirmation(args);
        size_t colon = args.find(':');
        Transmog::FormKind kind = colon == std::string_view::npos ? Transmog::FORM_KIND_NONE
            : Transmog::FormKindByName(std::string(args.substr(0, colon)));
        uint32 displayId;
        if (!sTransmog->FormClassEnabled(player->getClass()) || kind == Transmog::FORM_KIND_NONE ||
            !ParseUint32(args.substr(colon + 1), displayId) || (!confirmed && sTransmog->GetCosmeticCost(displayId)))
        {
            SendToClient(player, "ApplyFormResult:0::0");
            return;
        }

        TransmogApplyResult result = sTransmog->ApplyForm(player, kind, displayId);
        SendToClient(player, "ApplyFormResult:" + std::to_string(CosmeticApplyStatus(result)) + ":"
            + Transmog::FormKindName(kind) + ":" + std::to_string(displayId));
        SendFormStatus(player);
    }

    // Echo the request number. The item and quantity must match the price the addon displayed.
    void HandleBuyCosmeticUnlock(Player* player, std::string const& args)
    {
        auto parts = Acore::Tokenize(args, ':', true);
        uint32 id, item, quantity, request;
        if (parts.size() != 5 || !ParseUint32(parts[1], id) || !ParseUint32(parts[2], item)
            || !ParseUint32(parts[3], quantity) || !ParseUint32(parts[4], request))
            return;

        CosmeticUnlockResult result = CosmeticUnlockResult::Unavailable;
        if (id && item && quantity && item == sTransmog->CosmeticUnlockItem
            && quantity == sTransmog->CosmeticUnlockQuantity)
        {
            if (parts[0] == "backpack")
                result = sTransmog->BuyBackpackUnlock(player, id);
            else
                result = sTransmog->BuyFormUnlock(player, Transmog::FormKindByName(std::string(parts[0])), id);
        }
        else
            SendCosmeticUnlockPrice(player);

        SendToClient(player, "CosmeticUnlockResult:" + std::to_string(request) + ":" + std::to_string(uint32(result)));
    }

    // Collected illusions ("Illusions:start", id lists, "Illusions:end"), each with its
    // localized name ("IllusionName:<id>:<name>"), then the current weapon slot illusions.
    void HandleGetIllusions(Player* player, std::string const&)
    {
        if (!sTransmog->IllusionsEnable)
            return;

        WorldSession* session = player->GetSession();
        uint32 accountId = session->GetAccountId();
        std::vector<uint32> ids;
        {
            std::shared_lock<std::shared_mutex> lock(sTransmog->collectionMutex);
            if (auto it = sTransmog->illusionCache.find(accountId); it != sTransmog->illusionCache.end())
                ids.assign(it->second.begin(), it->second.end());
        }
        std::sort(ids.begin(), ids.end());

        SendToClient(player, "Illusions:start");
        std::vector<std::string> tokens;
        for (uint32 id : ids)
        {
            SpellItemEnchantmentEntry const* enchant = sSpellItemEnchantmentStore.LookupEntry(id);
            if (!enchant)
                continue;
            char const* name = enchant->description[session->GetSessionDbcLocale()];
            if (!name || !*name)
                name = enchant->description[DEFAULT_LOCALE];
            SendToClient(player, "IllusionName:" + std::to_string(id) + ":" + std::string(name ? name : ""));
            tokens.push_back(std::to_string(id));
        }
        SendTokens(player, "Illusions:", tokens);
        SendToClient(player, "Illusions:end");
        SendIllusionStatus(player);
    }

    // "ApplyIllusion:<slot>:<enchant>" with 0 to remove and HIDDEN_ILLUSION_ID to hide the glow.
    void HandleApplyIllusion(Player* player, std::string const& args)
    {
        std::vector<std::string_view> parts = Acore::Tokenize(args, ':', false);
        uint32 slot;
        uint32 enchantId;
        if (parts.size() != 2 || !ParseUint32(parts[0], slot) || !ParseUint32(parts[1], enchantId) || slot >= EQUIPMENT_SLOT_END)
        {
            SendToClient(player, "ApplyIllusionResult:0:0:0");
            return;
        }

        TransmogApplyResult result = sTransmog->ApplyIllusion(player, uint8(slot), enchantId);
        bool success = result == TransmogApplyResult::Success || result == TransmogApplyResult::AlreadyApplied;
        SendToClient(player, "ApplyIllusionResult:" + std::string(success ? "1" : "0") + ":" + std::to_string(slot) + ":" + std::to_string(enchantId));
        SendIllusionStatus(player);
    }

// Parse and validate untrusted addon input before calling the shared apply path.
    void HandleApply(Player* player, std::string const& args)
    {
        std::vector<std::string_view> parts = Acore::Tokenize(args, ':', false);
        if (parts.size() != 2)
        {
            SendApplyResult(player, false, 0, 0);
            return;
        }

        uint32 parsedSlot;
        uint32 itemEntry;
        if (!ParseUint32(parts[0], parsedSlot) || !ParseUint32(parts[1], itemEntry) ||
            parsedSlot >= EQUIPMENT_SLOT_END || itemEntry == 0)
        {
            SendApplyResult(player, false, 0, 0);
            return;
        }

        uint8 slot = static_cast<uint8>(parsedSlot);
        TransmogApplyResult result = sTransmog->ApplyAppearance(player, slot, itemEntry);
        bool success = result == TransmogApplyResult::Success ||
            result == TransmogApplyResult::AlreadyApplied;
        SendApplyResult(player, success, slot, itemEntry);
    }

// Removal is a state reset and does not require an appearance collection check.
    void HandleRemove(Player* player, std::string const& args)
    {
        uint32 parsedSlot;
        if (!ParseUint32(args, parsedSlot) || parsedSlot >= EQUIPMENT_SLOT_END)
        {
            SendApplyResult(player, false, 0, 0);
            return;
        }

        uint8 slot = static_cast<uint8>(parsedSlot);

        sTransmog->SetSlotAppearance(player, slot, 0);
        sTransmog->RefreshSlot(player, slot);
        SendApplyResult(player, true, slot, 0);
    }

    void HandleRemoveAll(Player* player, std::string const&)
    {
        sTransmog->ClearAllSlots(player);
        sTransmog->RefreshAllSlots(player);
        SendStatus(player);
    }

// Quote the equipped item's price using the same calculation as ApplyAppearance.
    void HandleCalculateCost(Player* player, std::string const& args)
    {
        uint64 totalCost = 0;
        uint32 request = 0;

        for (std::string_view pairStr : Acore::Tokenize(args, ',', false))
        {
            if (pairStr.empty())
                continue;

            // The request id lets the addon ignore a quote for a selection it has since changed.
            if (pairStr.starts_with("q:"))
            {
                ParseUint32(pairStr.substr(2), request);
                continue;
            }

            // The quote needs only the number of paid cosmetic selections; each is validated on apply.
            if (pairStr.starts_with("c:"))
            {
                uint32 count;
                if (ParseUint32(pairStr.substr(2), count) && count <= Transmog::FORM_KIND_COUNT + 1)
                    totalCost += uint64(count) * sTransmog->GetCosmeticCost(1);

                continue;
            }

            // Illusions come as "i<slot>:<enchant>"; removing or hiding one is free.
            if (pairStr[0] == 'i')
            {
                size_t sep = pairStr.find(':');
                uint32 enchantId;
                if (sep != std::string_view::npos && ParseUint32(pairStr.substr(sep + 1), enchantId) &&
                    enchantId != 0 && enchantId != HIDDEN_ILLUSION_ID)
                    totalCost += sTransmog->GetCosmeticCost(enchantId);
                continue;
            }

            size_t colon = pairStr.find(':');
            if (colon == std::string_view::npos)
                continue;

            uint32 parsedSlot;
            uint32 itemEntry;
            if (!ParseUint32(pairStr.substr(0, colon), parsedSlot) ||
                !ParseUint32(pairStr.substr(colon + 1), itemEntry) ||
                parsedSlot >= EQUIPMENT_SLOT_END || itemEntry == 0)
                continue;

            uint8 slot = static_cast<uint8>(parsedSlot);
            if (sTransmog->GetSlotAppearance(player->GetGUID(), slot) == itemEntry)
                continue;

            if (Item const* targetItem = player->GetItemByPos(INVENTORY_SLOT_BAG_0, slot))
                totalCost += sTransmog->GetAppearanceCost(*targetItem->GetTemplate(), itemEntry);
        }

        SendCost(player, totalCost, request);
    }

// /transmog asks to open the window away from an NPC; the server has the final say.
    void HandleRequestPortable(Player* player, std::string const&)
    {
        if (!sTransmog->OpenAnywhere)
        {
            ChatHandler(player->GetSession()).SendSysMessage(Tstr(player->GetSession(), LANG_TRANSMOG_OPEN_ANYWHERE_DISABLED));
            return;
        }

        sTransmog->ClearSelection(player->GetGUID());
        SendToClient(player, "Portable");
    }

// Dispatch only recognized module commands and ignore unrelated chat traffic.
    void Dispatch(Player* player, std::string const& message)
    {
        size_t colon = message.find(':');
        std::string command = colon == std::string::npos ? message : message.substr(0, colon);
        std::string args = colon == std::string::npos ? std::string() : message.substr(colon + 1);

        // Dropped without an answer: the addon only gets here by sending far faster than its UI does.
        if (!TakeToken(sBudgets[player->GetGUID().GetCounter()], CostOf(command)))
            return;

        if (command == "GetTransmogStatus")
            HandleGetTransmogStatus(player, args);
        // Keep tooltip collection requests on the same authenticated addon channel.
        else if (command == "GetCollectionStatus")
            HandleGetCollectionStatus(player, args);
        else if (command == "GetAvailableTransmogs")
            HandleGetAvailableTransmogs(player, args);
        else if (command == "Apply")
            HandleApply(player, args);
        else if (command == "Remove")
            HandleRemove(player, args);
        else if (command == "RemoveAll")
            HandleRemoveAll(player, args);
        else if (command == "CalculateCost")
            HandleCalculateCost(player, args);
        else if (command == "RequestPortable")
            HandleRequestPortable(player, args);
        else if (command == "GetSources")
            HandleGetSources(player, args);
        else if (command == "GetMissing")
            HandleGetMissing(player, args);
        else if (command == "GetOutfits")
            HandleGetOutfits(player, args);
        else if (command == "SaveOutfit")
            HandleSaveOutfit(player, args);
        else if (command == "DeleteOutfit")
            HandleDeleteOutfit(player, args);
        else if (command == "GetIllusions")
            HandleGetIllusions(player, args);
        else if (command == "ApplyIllusion")
            HandleApplyIllusion(player, args);
        else if (command == "GetBackpacks")
            HandleGetBackpacks(player, args);
        else if (command == "ApplyBackpack")
            HandleApplyBackpack(player, args);
        else if (command == "GetForms")
            HandleGetForms(player, args);
        else if (command == "ApplyForm")
            HandleApplyForm(player, args);
        else if (command == "BuyCosmeticUnlock")
            HandleBuyCosmeticUnlock(player, args);
    }
}

class TransmogAddonProtocolScript : public PlayerScript
{
public:
    TransmogAddonProtocolScript() : PlayerScript("TransmogAddonProtocolScript",
        {
            PLAYERHOOK_CAN_PLAYER_USE_PRIVATE_CHAT,
            PLAYERHOOK_ON_LOGOUT
        }) { }

    void OnPlayerLogout(Player* player) override
    {
        TransmogAddon::ForgetBudget(player);
    }

// Consume addon whisper commands without interfering with ordinary player chat.
    bool OnPlayerCanUseChat(Player* player, uint32 /*type*/, uint32 lang, std::string& msg, Player* receiver) override
    {
        if (!sTransmog->Enable)
            return true;

        if (lang != LANG_ADDON || !receiver || receiver != player)
            return true;

        std::string const prefixTab = std::string(TransmogAddon::PREFIX) + "\t";
        if (msg.compare(0, prefixTab.size(), prefixTab) != 0)
            return true;

        TransmogAddon::Dispatch(player, msg.substr(prefixTab.size()));
        return false;
    }
};

void AddSC_TransmogAddonProtocol()
{
    new TransmogAddonProtocolScript();
}
