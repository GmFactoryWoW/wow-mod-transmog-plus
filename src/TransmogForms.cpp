#include "Transmog.h"
#include "Chat.h"
#include "ObjectAccessor.h"
#include "ObjectMgr.h"
#include "SpellAuraEffects.h"
#include "SpellMgr.h"
#include "TemporarySummon.h"
#include "Timer.h"
#include "TransmogAddonProtocol.h"
#include <array>
#include <memory>
#include <unordered_set>

// Druid form looks: retail form models (from the realm's client patch) shown in place of the
// stock bear, cat, travel, aquatic, flight, moonkin and tree models. The druid picks one look per
// form in the Forms tab; looks unlock with individual progression phases, and the stock look is
// always there. A look can also wait for a spell (mod_transmog_plus_form_spells): a mount module
// lists its mount's spell there, so a druid who knows the mount has its flight form. The look goes on whenever the core sets the form's stock model.
// A look can be in both the Travel and the Aquatic list (an otter): picked for both, the two forms
// work as one, like retail's Travel Form, and swap for free on entering and leaving water.
//
// Shaman totem looks work the same way, with the four totem elements in place of the forms: the
// shaman picks one look per element in the Totems tab, and it goes on the totem when the core
// gives it the race's stock model.
//
// Demons, mage elementals and death knight summons share the guardian appearance hooks.

namespace
{
    struct FormPlayerState
    {
        std::array<uint32, Transmog::FORM_KIND_COUNT> chosen{};
        std::unordered_set<uint32> purchased;
        uint32 lastWaterSwap = 0; // getMSTime() of the last Travel/Aquatic swap tried
    };

    std::unordered_map<ObjectGuid, std::unique_ptr<FormPlayerState>> formStates;
    std::shared_mutex formStatesMutex;

    bool HasPurchasedForm(ObjectGuid guid, uint32 displayId)
    {
        std::shared_lock lock(formStatesMutex);
        auto it = formStates.find(guid);
        return it != formStates.end() && it->second->purchased.contains(displayId);
    }

    constexpr char const* FORM_KIND_NAMES[Transmog::FORM_KIND_COUNT] = {
        "bear", "cat", "travel", "aquatic", "flight", "moonkin", "tree",
        "fire", "earth", "water", "air",
        "imp", "voidwalker", "succubus", "felhunter", "felguard", "infernal", "doomguard",
        "waterelemental", "ghoul", "armyghoul", "gargoyle", "bloodworm"
    };

    struct SummonKind
    {
        uint32 entry;
        Transmog::FormKind kind;
    };
    // The first entry for a kind also supplies the stock preview on the client.
    constexpr SummonKind SUMMON_KINDS[] = {
        { 416,   Transmog::FORM_KIND_DEMON_IMP },
        { 1860,  Transmog::FORM_KIND_DEMON_VOIDWALKER },
        { 1863,  Transmog::FORM_KIND_DEMON_SUCCUBUS },
        { 417,   Transmog::FORM_KIND_DEMON_FELHUNTER },
        { 17252, Transmog::FORM_KIND_DEMON_FELGUARD },
        { 89,    Transmog::FORM_KIND_DEMON_INFERNAL },
        { 11859, Transmog::FORM_KIND_DEMON_DOOMGUARD },
        { 510,   Transmog::FORM_KIND_WATER_ELEMENTAL },
        { 37994, Transmog::FORM_KIND_WATER_ELEMENTAL }, // Glyph of Eternal Water
        { 26125, Transmog::FORM_KIND_GHOUL },
        { 24207, Transmog::FORM_KIND_ARMY_GHOUL },
        { 27829, Transmog::FORM_KIND_GARGOYLE },
        { 28017, Transmog::FORM_KIND_BLOODWORM }
    };

    Transmog::FormKind FormKindOfSummon(uint32 entry)
    {
        for (SummonKind const& summon : SUMMON_KINDS)
            if (summon.entry == entry)
                return summon.kind;
        return Transmog::FORM_KIND_NONE;
    }

    bool IsSummonClass(uint8 playerClass)
    {
        return playerClass == CLASS_WARLOCK || playerClass == CLASS_MAGE || playerClass == CLASS_DEATH_KNIGHT;
    }

    // Individual progression phases are quests base+1 .. base+MAX_PHASE.
    constexpr uint8 MAX_PHASE = 18;

    constexpr uint32 SPELL_TRAVEL_FORM = 783;
    constexpr uint32 SPELL_AQUATIC_FORM = 1066;
    constexpr uint32 SPELL_SWIFT_FLIGHT_FORM = 40120;
    // Must match the stock druid preview entries in the forms world SQL.
    constexpr uint32 DRUID_PREVIEW_ENTRY_BASE = 9510000;
    // A swap that can't happen (Travel Form underwater in a cave is indoors) waits this long
    // before it's tried again, not every movement packet.
    constexpr uint32 WATER_SWAP_RETRY_MS = 1000;

    // Bots never pick a look, so they skip the queries and the hook.
    bool Tracked(Player* player)
    {
        return sTransmog->Enable && sTransmog->FormClassEnabled(player->getClass()) && !Transmog_IsBotSession(player);
    }

    uint32 TotemSlotOf(Transmog::FormKind kind)
    {
        return SUMMON_SLOT_TOTEM_FIRE + (kind - Transmog::FORM_KIND_TOTEM_FIRE);
    }
}

char const* Transmog::FormKindName(FormKind kind)
{
    return kind < FORM_KIND_COUNT ? FORM_KIND_NAMES[kind] : "";
}

Transmog::FormKind Transmog::FormKindByName(std::string const& name)
{
    for (uint8 i = 0; i < FORM_KIND_COUNT; ++i)
        if (name == FORM_KIND_NAMES[i])
            return FormKind(i);
    return FORM_KIND_NONE;
}

Transmog::FormKind Transmog::FormKindOf(ShapeshiftForm form)
{
    switch (form)
    {
        case FORM_BEAR:
        case FORM_DIREBEAR:    return FORM_KIND_BEAR;
        case FORM_CAT:         return FORM_KIND_CAT;
        case FORM_TRAVEL:      return FORM_KIND_TRAVEL;
        case FORM_AQUA:        return FORM_KIND_AQUATIC;
        case FORM_FLIGHT:
        case FORM_FLIGHT_EPIC: return FORM_KIND_FLIGHT;
        case FORM_MOONKIN:     return FORM_KIND_MOONKIN;
        case FORM_TREE:        return FORM_KIND_TREE;
        default:               return FORM_KIND_NONE;
    }
}

Transmog::FormKind Transmog::FormKindOfTotemSlot(uint32 slot)
{
    if (slot < SUMMON_SLOT_TOTEM_FIRE || slot > SUMMON_SLOT_TOTEM_AIR)
        return FORM_KIND_NONE;
    return FormKind(FORM_KIND_TOTEM_FIRE + (slot - SUMMON_SLOT_TOTEM_FIRE));
}

uint8 Transmog::FormKindClass(FormKind kind)
{
    if (kind >= FORM_KIND_COUNT)
        return CLASS_NONE;
    if (kind >= FORM_KIND_GHOUL)
        return CLASS_DEATH_KNIGHT;
    if (kind == FORM_KIND_WATER_ELEMENTAL)
        return CLASS_MAGE;
    if (kind >= FORM_KIND_DEMON_IMP)
        return CLASS_WARLOCK;
    return kind >= FORM_KIND_TOTEM_FIRE ? CLASS_SHAMAN : CLASS_DRUID;
}

uint32 Transmog::GetDefaultFormPreview(Player* player, FormKind kind) const
{
    switch (FormKindClass(kind))
    {
        case CLASS_WARLOCK:
        case CLASS_MAGE:
        case CLASS_DEATH_KNIGHT:
            for (SummonKind const& summon : SUMMON_KINDS)
                if (summon.kind == kind)
                    return summon.entry;
            return 0;
        case CLASS_SHAMAN:
        {
            uint32 const display = sObjectMgr->GetModelForTotem(SummonSlot(TotemSlotOf(kind)), Races(player->getRace()));
            FormEntry const* appearance = GetForm(display, kind);
            return appearance ? appearance->previewCreature : 0;
        }
        case CLASS_DRUID:
        {
            constexpr ShapeshiftForm formsByKind[] = {
                FORM_BEAR, FORM_CAT, FORM_TRAVEL, FORM_AQUA, FORM_FLIGHT, FORM_MOONKIN, FORM_TREE
            };
            ShapeshiftForm form = formsByKind[kind];
            if (kind == FORM_KIND_FLIGHT && player->HasSpell(SPELL_SWIFT_FLIGHT_FORM))
                form = FORM_FLIGHT_EPIC;

            ShapeshiftForm const active = player->GetShapeshiftForm();
            if (FormKindOf(active) == kind)
                form = active;

            uint32 const display = player->GetModelForForm(form, 0);
            return display ? DRUID_PREVIEW_ENTRY_BASE + display : 0;
        }
        default:
            return 0;
    }
}

bool Transmog::FormClassEnabled(uint8 playerClass) const
{
    switch (playerClass)
    {
        case CLASS_DRUID:   return FormsEnable;
        case CLASS_SHAMAN:  return TotemsEnable;
        case CLASS_WARLOCK: return DemonsEnable;
        case CLASS_MAGE: return MageElementalsEnable;
        case CLASS_DEATH_KNIGHT: return DeathKnightSummonsEnable;
        default:            return false;
    }
}

std::string_view Transmog::FormEntry::GetName(LocaleConstant locale) const
{
    if (locale != DEFAULT_LOCALE && previewCreature)
    {
        if (CreatureLocale const* localizedCreature = sObjectMgr->GetCreatureLocale(previewCreature))
        {
            std::string_view const localizedName = ObjectMgr::GetLocaleString(localizedCreature->Name, locale);
            if (!localizedName.empty())
                return localizedName;
        }
    }

    return name;
}

void Transmog::LoadForms()
{
    forms.clear();
    if (!FormsEnable && !TotemsEnable && !DemonsEnable && !MageElementalsEnable && !DeathKnightSummonsEnable)
        return;

    QueryResult result = WorldDatabase.Query("SELECT f.DisplayId, f.Form, f.Name, f.UnlockPhase, f.PreviewCreature, IFNULL(s.SpellId, 0) "
        "FROM mod_transmog_plus_forms f LEFT JOIN mod_transmog_plus_form_spells s ON s.DisplayId = f.DisplayId "
        "ORDER BY f.SortOrder, f.DisplayId");
    if (!result)
    {
        LOG_WARN("module", "mod-transmog-plus: no class appearances found in mod_transmog_plus_forms");
        return;
    }

    do
    {
        Field* fields = result->Fetch();
        FormEntry entry;
        entry.displayId = fields[0].Get<uint32>();
        entry.kind = FormKindByName(fields[1].Get<std::string>());
        entry.name = fields[2].Get<std::string>();
        entry.unlockPhase = fields[3].Get<uint8>();
        entry.previewCreature = fields[4].Get<uint32>();
        entry.unlockSpell = fields[5].Get<uint32>();

        if (!entry.displayId || entry.kind == FORM_KIND_NONE)
        {
            LOG_ERROR("module", "mod-transmog-plus: form look {} skipped, unknown form '{}'", entry.displayId, fields[1].Get<std::string>());
            continue;
        }
        // An invalid unlock spell makes the progression requirement impossible to meet.
        if (entry.unlockSpell && !sSpellMgr->GetSpellInfo(entry.unlockSpell))
        {
            LOG_ERROR("module", "mod-transmog-plus: form look {} skipped, its unlock spell {} doesn't exist", entry.displayId, entry.unlockSpell);
            continue;
        }
        if (!FormClassEnabled(FormKindClass(entry.kind)))
            continue;

        forms.push_back(std::move(entry));
    } while (result->NextRow());

    LOG_INFO("module", "mod-transmog-plus: {} class appearances loaded", forms.size());
}

Transmog::FormEntry const* Transmog::GetForm(uint32 displayId, FormKind kind) const
{
    for (FormEntry const& entry : forms)
        if (entry.displayId == displayId && entry.kind == kind)
            return &entry;
    return nullptr;
}

void Transmog::LoadPlayerForms(ObjectGuid guid)
{
    auto state = std::make_unique<FormPlayerState>();
    if (HasFormUnlockStorage)
    {
        if (QueryResult result = CharacterDatabase.Query(
                "SELECT DisplayId FROM mod_transmog_plus_form_unlocks WHERE Owner = {}", guid.GetCounter()))
        {
            do
                state->purchased.insert(result->Fetch()[0].Get<uint32>());
            while (result->NextRow());
        }
    }

    if (QueryResult result = CharacterDatabase.Query("SELECT Form, DisplayId FROM mod_transmog_plus_form_choice WHERE Owner = {}", guid.GetCounter()))
    {
        do
        {
            Field* fields = result->Fetch();
            uint8 kind = fields[0].Get<uint8>();
            // A look removed from the table, or moved to another form, falls back to the default.
            uint32 displayId = fields[1].Get<uint32>();
            FormEntry const* entry = kind < FORM_KIND_COUNT ? GetForm(displayId, FormKind(kind)) : nullptr;
            if (!entry)
                continue;

            state->chosen[kind] = displayId;
            // Preserve a previously equipped look that used to be available without any requirement.
            if (!entry->unlockPhase && !entry->unlockSpell && state->purchased.insert(displayId).second
                && HasFormUnlockStorage)
                CharacterDatabase.Execute("INSERT IGNORE INTO mod_transmog_plus_form_unlocks (Owner, DisplayId) "
                    "VALUES ({}, {})", guid.GetCounter(), displayId);
        } while (result->NextRow());
    }

    std::unique_lock<std::shared_mutex> lock(formStatesMutex);
    formStates[guid] = std::move(state);
}

void Transmog::UnloadPlayerForms(ObjectGuid guid)
{
    std::unique_lock<std::shared_mutex> lock(formStatesMutex);
    formStates.erase(guid);
}

bool Transmog::IsFormUnlocked(Player const* player, FormEntry const& entry) const
{
    if ((entry.unlockPhase || entry.unlockSpell) && (!entry.unlockSpell || player->HasSpell(entry.unlockSpell))
        && (!entry.unlockPhase || entry.unlockPhase <= GetProgressionPhase(player)))
        return true;

    return HasPurchasedForm(player->GetGUID(), entry.displayId);
}

CosmeticUnlockResult Transmog::BuyFormUnlock(Player* player, FormKind kind, uint32 displayId)
{
    if (!CosmeticUnlockItem || !HasFormUnlockStorage || !Tracked(player) || kind >= FORM_KIND_COUNT
        || FormKindClass(kind) != player->getClass())
        return CosmeticUnlockResult::Unavailable;

    FormEntry const* entry = GetForm(displayId, kind);
    if (!entry)
        return CosmeticUnlockResult::Unavailable;

    if (IsFormUnlocked(player, *entry))
        return CosmeticUnlockResult::AlreadyUnlocked;

    auto payment = FindCosmeticUnlockPayment(player);
    if (payment.empty())
        return CosmeticUnlockResult::NotEnoughItems;

    ObjectGuid guid = player->GetGUID();
    {
        std::unique_lock lock(formStatesMutex);
        auto it = formStates.find(guid);
        if (it == formStates.end())
            return CosmeticUnlockResult::Unavailable;

        if (!it->second->purchased.insert(displayId).second)
            return CosmeticUnlockResult::AlreadyUnlocked;
    }

    auto trans = CharacterDatabase.BeginTransaction();
    trans->Append("INSERT IGNORE INTO mod_transmog_plus_form_unlocks (Owner, DisplayId) VALUES ({}, {})",
        guid.GetCounter(), displayId);
    CommitCosmeticUnlockPayment(player, payment, trans);
    return CosmeticUnlockResult::Success;
}

uint32 Transmog::GetChosenForm(ObjectGuid guid, FormKind kind) const
{
    if (kind >= FORM_KIND_COUNT)
        return 0;
    std::shared_lock<std::shared_mutex> lock(formStatesMutex);
    auto it = formStates.find(guid);
    return it == formStates.end() ? 0 : it->second->chosen[kind];
}

TransmogApplyResult Transmog::ApplyForm(Player* player, FormKind kind, uint32 displayId)
{
    if (kind >= FORM_KIND_COUNT || !Tracked(player) || FormKindClass(kind) != player->getClass())
        return TransmogApplyResult::InvalidAppearance;

    if (displayId)
    {
        FormEntry const* entry = GetForm(displayId, kind);
        if (!entry || !IsFormUnlocked(player, *entry))
            return TransmogApplyResult::InvalidAppearance;
    }

    uint32 const cost = GetCosmeticCost(displayId);
    ObjectGuid guid = player->GetGUID();
    {
        std::unique_lock<std::shared_mutex> lock(formStatesMutex);
        auto it = formStates.find(guid);
        if (it == formStates.end())
            return TransmogApplyResult::InvalidAppearance;
        if (it->second->chosen[kind] == displayId)
            return TransmogApplyResult::AlreadyApplied;
        if (cost && !player->HasEnoughMoney(cost))
            return TransmogApplyResult::NotEnoughMoney;

        it->second->chosen[kind] = displayId;
    }

    if (cost)
        player->ModifyMoney(-static_cast<int32>(cost), false);

    if (displayId)
        CharacterDatabase.Execute("REPLACE INTO mod_transmog_plus_form_choice (Owner, Form, DisplayId) VALUES ({}, {}, {})", guid.GetCounter(), uint32(kind), displayId);
    else
        CharacterDatabase.Execute("DELETE FROM mod_transmog_plus_form_choice WHERE Owner = {} AND Form = {}", guid.GetCounter(), uint32(kind));

    if (!player->IsInWorld())
        return TransmogApplyResult::Success;

    // A totem of that element is out: change it now. Setting the race's stock model again comes
    // back through ApplyTotemLook.
    if (FormKindClass(kind) == CLASS_SHAMAN)
    {
        uint32 slot = TotemSlotOf(kind);
        Creature* totem = player->GetMap()->GetCreature(player->m_SummonSlot[slot]);
        uint32 stock = sObjectMgr->GetModelForTotem(SummonSlot(slot), Races(player->getRace()));
        if (totem && totem->IsTotem() && stock)
            totem->SetDisplayId(stock);
        return TransmogApplyResult::Success;
    }

    // Update summons that are already active.
    if (IsSummonClass(player->getClass()))
    {
        ApplySummonLooks(player);
        return TransmogApplyResult::Success;
    }

    // Already in that form: put the new look on now. RestoreDisplayId sets the form's stock
    // model again, which comes back through ApplyFormLook.
    if (FormKindOf(player->GetShapeshiftForm()) == kind)
        player->RestoreDisplayId();
    return TransmogApplyResult::Success;
}

// Runs from every SetDisplayId. Only the form's stock model is swapped, so a transform (a costume,
// a polymorph that didn't break the form) is left alone.
void Transmog::ApplyFormLook(Player* player, uint32 displayId)
{
    FormKind kind = FormKindOf(player->GetShapeshiftForm());
    if (kind == FORM_KIND_NONE)
        return;

    uint32 look = GetChosenForm(player->GetGUID(), kind);
    if (!look || look == displayId)
        return;

    // A look whose phase the character no longer has (an individual progression reset) stays off.
    FormEntry const* entry = GetForm(look, kind);
    if (!entry || !IsFormUnlocked(player, *entry))
        return;

    Unit::AuraEffectList const& shapeshifts = player->GetAuraEffectsByType(SPELL_AURA_MOD_SHAPESHIFT);
    if (shapeshifts.empty())
        return;
    if (displayId != player->GetModelForForm(player->GetShapeshiftForm(), shapeshifts.front()->GetId()))
        return;

    // Not SetDisplayId: that would come back through this hook.
    player->SetUInt32Value(UNIT_FIELD_DISPLAYID, look);
}

// Travel and Aquatic Form wearing the same look work as one form: into the water, Travel Form
// turns into Aquatic Form, and back on land Aquatic Form turns into Travel Form, with no mana and
// no global cooldown. Runs after every movement packet, once the core has updated whether the
// druid is in the water. Two different looks (or none) leave both forms as they are.
void Transmog::SwapTravelAquatic(Player* player, MovementInfo const& movementInfo)
{
    uint32 spellId;
    if (player->GetShapeshiftForm() == FORM_TRAVEL && player->IsInWater())
        spellId = SPELL_AQUATIC_FORM;
    // Not in mid-air: a leap out of the water lands back in it.
    else if (player->GetShapeshiftForm() == FORM_AQUA && !player->IsInWater()
        && !movementInfo.HasMovementFlag(MOVEMENTFLAG_FALLING | MOVEMENTFLAG_FALLING_FAR))
        spellId = SPELL_TRAVEL_FORM;
    else
        return;

    if (!player->IsAlive() || player->IsInFlight() || player->GetVehicle() || !player->HasSpell(spellId))
        return;

    uint32 look;
    {
        std::unique_lock<std::shared_mutex> lock(formStatesMutex);
        auto it = formStates.find(player->GetGUID());
        if (it == formStates.end())
            return;
        FormPlayerState& state = *it->second;
        look = state.chosen[FORM_KIND_TRAVEL];
        if (!look || look != state.chosen[FORM_KIND_AQUATIC])
            return;
        uint32 now = getMSTime();
        if (state.lastWaterSwap && getMSTimeDiff(state.lastWaterSwap, now) < WATER_SWAP_RETRY_MS)
            return;
        state.lastWaterSwap = now;
    }

    // A look whose phase the character no longer has (an individual progression reset) doesn't swap.
    FormEntry const* travel = GetForm(look, FORM_KIND_TRAVEL);
    FormEntry const* aquatic = GetForm(look, FORM_KIND_AQUATIC);
    if (!travel || !aquatic || !IsFormUnlocked(player, *travel) || !IsFormUnlocked(player, *aquatic))
        return;

    player->CastSpell(player, spellId, TRIGGERED_FULL_MASK);
}

// Runs from every SetDisplayId of a totem. The core gives a shaman's totem its race's model when
// it's summoned (Totem::InitStats); the look the shaman picked for that element replaces it.
void Transmog::ApplyTotemLook(Unit* totem, uint32 displayId)
{
    TempSummon const* summon = totem->ToTempSummon();
    if (!summon || !summon->m_Properties)
        return;

    FormKind kind = FormKindOfTotemSlot(summon->m_Properties->Slot);
    if (kind == FORM_KIND_NONE)
        return;

    Player* owner = ObjectAccessor::GetPlayer(*totem, summon->GetSummonerGUID());
    if (!owner || !Tracked(owner))
        return;

    uint32 look = GetChosenForm(owner->GetGUID(), kind);
    if (!look || look == displayId)
        return;

    // A look whose phase the character no longer has (an individual progression reset) stays off.
    FormEntry const* entry = GetForm(look, kind);
    if (!entry || !IsFormUnlocked(owner, *entry))
        return;

    // Not SetDisplayId: that would come back through this hook.
    totem->SetUInt32Value(UNIT_FIELD_DISPLAYID, look);
}

// Swap the summon model while preserving any temporary transformation.
void Transmog::ApplySummonLook(Player* owner, Creature* summon)
{
    FormKind const kind = FormKindOfSummon(summon->GetEntry());
    if (kind == FORM_KIND_NONE || owner->getClass() != FormKindClass(kind) || !Tracked(owner))
        return;

    uint32 const stock = summon->GetNativeDisplayId();
    uint32 const worn = summon->GetDisplayId();
    if (worn != stock && !GetForm(worn, kind))
        return;

    // Restore the native model when the selected look is unavailable.
    uint32 look = GetChosenForm(owner->GetGUID(), kind);
    FormEntry const* entry = look ? GetForm(look, kind) : nullptr;
    if (!entry || !IsFormUnlocked(owner, *entry))
        look = stock;

    // Keep the summon scale and avoid re-entering the display hook.
    if (look != worn)
        summon->SetUInt32Value(UNIT_FIELD_DISPLAYID, look);
}

void Transmog::ApplySummonLooks(Player* player)
{
    for (Unit* controlled : player->m_Controlled)
        if (Creature* summon = controlled->ToCreature())
            if (summon->GetOwnerGUID() == player->GetGUID())
                ApplySummonLook(player, summon);
}

// After a phase is cleared: how many looks it opened up, in chat and to the addon.
void Transmog::AnnounceFormUnlocks(Player* player, uint8 phase)
{
    uint32 count = 0;
    for (FormEntry const& entry : forms)
        if (entry.unlockPhase == phase && FormKindClass(entry.kind) == player->getClass()
            && IsFormUnlocked(player, entry) && !HasPurchasedForm(player->GetGUID(), entry.displayId))
            ++count;
    TransmogAddon::SendFormsUnlocked(player, GetProgressionPhase(player));
    if (!count)
        return;

    TransmogString text = LANG_TRANSMOG_FORMS_UNLOCKED;
    if (player->getClass() == CLASS_SHAMAN)
        text = LANG_TRANSMOG_TOTEMS_UNLOCKED;
    else if (player->getClass() == CLASS_WARLOCK)
        text = LANG_TRANSMOG_DEMONS_UNLOCKED;
    else if (IsSummonClass(player->getClass()))
    {
        // A server can be upgraded before the catalog and its localized messages are installed.
        if (!sObjectMgr->GetModuleString("mod-transmog-plus", LANG_TRANSMOG_SUMMONS_UNLOCKED))
            return;
        text = LANG_TRANSMOG_SUMMONS_UNLOCKED;
    }

    WorldSession* session = player->GetSession();
    ChatHandler(session).PSendSysMessage("|cffff80ff{}|r {}", count, GetUnlockMessage(session, text));
}

// After learning a spell: each look of the player's class it unlocks, in chat and to the addon.
void Transmog::AnnounceSpellFormUnlocks(Player* player, uint32 spellId)
{
    WorldSession* session = player->GetSession();
    std::unordered_set<uint32> announced;
    for (FormEntry const& entry : forms)
    {
        if (entry.unlockSpell != spellId || FormKindClass(entry.kind) != player->getClass()
            || HasPurchasedForm(player->GetGUID(), entry.displayId) || !IsFormUnlocked(player, entry))
            continue;
        // A look in two forms' lists (Travel and Aquatic) is one look.
        if (!announced.insert(entry.displayId).second)
            continue;

        ChatHandler(session).PSendSysMessage("|cffff80ff[{}]|r {}", entry.GetName(session->GetSessionDbLocaleIndex()),
            GetUnlockMessage(session, LANG_TRANSMOG_FORM_LOOK_UNLOCKED));
    }
    if (!announced.empty())
        TransmogAddon::SendFormsUnlocked(player, GetProgressionPhase(player));
}

class TransmogFormPlayerScript : public PlayerScript
{
public:
    TransmogFormPlayerScript() : PlayerScript("TransmogFormPlayerScript", {
        PLAYERHOOK_ON_LOGIN,
        PLAYERHOOK_ON_LOGOUT,
        PLAYERHOOK_ON_DELETE,
        PLAYERHOOK_ON_PLAYER_COMPLETE_QUEST,
        PLAYERHOOK_ON_AFTER_GUARDIAN_INIT_STATS_FOR_LEVEL,
        PLAYERHOOK_ON_LEARN_SPELL
    }) { }

    void OnPlayerLogin(Player* player) override
    {
        if (!Tracked(player))
            return;

        sTransmog->LoadPlayerForms(player->GetGUID());
        // Shapeshift auras come back before this state exists: put the look on now.
        if (Transmog::FormKindOf(player->GetShapeshiftForm()) != Transmog::FORM_KIND_NONE)
            player->RestoreDisplayId();
        if (IsSummonClass(player->getClass()))
            sTransmog->ApplySummonLooks(player);
    }

    void OnPlayerLogout(Player* player) override
    {
        sTransmog->UnloadPlayerForms(player->GetGUID());
    }

    void OnPlayerDelete(ObjectGuid guid, uint32) override
    {
        CharacterDatabase.Execute("DELETE FROM mod_transmog_plus_form_choice WHERE Owner = {}", guid.GetCounter());
        if (sTransmog->HasFormUnlockStorage)
            CharacterDatabase.Execute("DELETE FROM mod_transmog_plus_form_unlocks WHERE Owner = {}", guid.GetCounter());
    }

    // A pet or guardian of the player is out and has its stats: summoned, back after a flight or a
    // login, or levelled.
    void OnPlayerAfterGuardianInitStatsForLevel(Player* player, Guardian* guardian) override
    {
        if (IsSummonClass(player->getClass()))
            sTransmog->ApplySummonLook(player, guardian);
    }

    // Individual progression records a cleared phase by rewarding quest base+phase.
    void OnPlayerCompleteQuest(Player* player, Quest const* quest) override
    {
        if (!quest || !Tracked(player))
            return;

        uint32 id = quest->GetQuestId();
        uint32 base = sTransmog->BackpackPhaseQuestBase;
        if (id > base && id <= base + MAX_PHASE)
            sTransmog->AnnounceFormUnlocks(player, uint8(id - base));
    }

    // Learning a spell some look waits for (a mount that brings its form look along).
    void OnPlayerLearnSpell(Player* player, uint32 spellId) override
    {
        if (Tracked(player))
            sTransmog->AnnounceSpellFormUnlocks(player, spellId);
    }
};

class TransmogFormUnitScript : public UnitScript
{
public:
    TransmogFormUnitScript() : UnitScript("TransmogFormUnitScript", true, {
        UNITHOOK_ON_DISPLAYID_CHANGE
    }) { }

    void OnDisplayIdChange(Unit* unit, uint32 displayId) override
    {
        if (!unit)
            return;

        if (unit->IsTotem())
        {
            if (sTransmog->Enable && sTransmog->TotemsEnable)
                sTransmog->ApplyTotemLook(unit, displayId);
            return;
        }

        // A summon given its own model back after a transform.
        if (Creature* creature = unit->ToCreature())
        {
            if (sTransmog->Enable && displayId == creature->GetNativeDisplayId() && creature->GetOwnerGUID().IsPlayer())
                if (Player* owner = ObjectAccessor::GetPlayer(*creature, creature->GetOwnerGUID()))
                    sTransmog->ApplySummonLook(owner, creature);
            return;
        }

        Player* player = unit->ToPlayer();
        if (player && player->getClass() == CLASS_DRUID && Tracked(player))
            sTransmog->ApplyFormLook(player, displayId);
    }
};

class TransmogFormMovementScript : public MovementHandlerScript
{
public:
    TransmogFormMovementScript() : MovementHandlerScript("TransmogFormMovementScript", {
        MOVEMENTHOOK_ON_PLAYER_MOVE
    }) { }

    void OnPlayerMove(Player* player, MovementInfo movementInfo, uint32 /*opcode*/) override
    {
        if (player && sTransmog->FormsWaterSwap && player->getClass() == CLASS_DRUID && Tracked(player))
            sTransmog->SwapTravelAquatic(player, movementInfo);
    }
};

void AddSC_TransmogForms()
{
    new TransmogFormPlayerScript();
    new TransmogFormUnitScript();
    new TransmogFormMovementScript();
}
