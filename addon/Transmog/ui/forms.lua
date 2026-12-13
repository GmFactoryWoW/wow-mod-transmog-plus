local Transmog = _G.Transmog
local L = Transmog.L

-- Forms: druid shapeshift looks, one choice per form, like the retail barber shop. The server
-- sends every look (Form:<display>:<unlocked>:<phase>:<form>:<preview creature>:<name>), followed
-- by FormSpell:<display>:<spell id> for a look that comes with a spell (a mount), and the
-- current choice per form. Tiles preview each look through a creature that uses its display
-- (3.3.5 model frames can't show a display id); locked looks show dimmed, with a padlock.
-- Shamans get the same tab as Totems: one look per totem element in place of the forms.
-- Warlocks get it as Demons: one look per demon.
-- Mages and death knights use the same picker for their summons.

local DRUID_FORMS = {
    { key = "bear",    name = GetSpellInfo(5487) or L["Bear Form"],
      icon = "Interface\\Icons\\Ability_Racial_BearForm" },
    { key = "cat",     name = GetSpellInfo(768) or L["Cat Form"],
      icon = "Interface\\Icons\\Ability_Druid_CatForm" },
    { key = "travel",  name = GetSpellInfo(783) or L["Travel Form"],
      icon = "Interface\\Icons\\Ability_Druid_TravelForm" },
    { key = "aquatic", name = GetSpellInfo(1066) or L["Aquatic Form"],
      icon = "Interface\\Icons\\Ability_Druid_AquaticForm" },
    { key = "flight",  name = GetSpellInfo(33943) or L["Flight Form"],
      icon = "Interface\\Icons\\Ability_Druid_FlightForm" },
    { key = "moonkin", name = GetSpellInfo(24858) or L["Moonkin Form"],
      icon = "Interface\\Icons\\Spell_Nature_ForceOfNature" },
    { key = "tree",    name = GetSpellInfo(33891) or L["Tree of Life"],
      icon = "Interface\\Icons\\Ability_Druid_TreeofLife" },
}

local DIRE_BEAR_NAME = GetSpellInfo(9634) or L["Dire Bear Form"]
local SWIFT_FLIGHT_NAME = GetSpellInfo(40120) or L["Swift Flight Form"]

local SHAMAN_TOTEMS = {
    { key = "fire",  name = L["Fire Totem"],  icon = "Interface\\Icons\\Spell_Fire_SearingTotem" },
    { key = "earth", name = L["Earth Totem"], icon = "Interface\\Icons\\Spell_Nature_StrengthOfEarthTotem02" },
    { key = "water", name = L["Water Totem"], icon = "Interface\\Icons\\Spell_Nature_ManaRegenTotem" },
    { key = "air",   name = L["Air Totem"],   icon = "Interface\\Icons\\Spell_Nature_Windfury" },
}

local WARLOCK_DEMONS = {
    { key = "imp",        name = L["Imp"],        icon = "Interface\\Icons\\Spell_Shadow_SummonImp" },
    { key = "voidwalker", name = L["Voidwalker"], icon = "Interface\\Icons\\Spell_Shadow_SummonVoidWalker" },
    { key = "succubus",   name = L["Succubus"],   icon = "Interface\\Icons\\Spell_Shadow_SummonSuccubus" },
    { key = "felhunter",  name = L["Felhunter"],  icon = "Interface\\Icons\\Spell_Shadow_SummonFelHunter" },
    { key = "felguard",   name = L["Felguard"],   icon = "Interface\\Icons\\Spell_Shadow_SummonFelGuard" },
    { key = "infernal",   name = L["Infernal"],   icon = "Interface\\Icons\\Spell_Shadow_SummonInfernal" },
    { key = "doomguard",  name = L["Doomguard"],  icon = "Interface\\Icons\\Spell_Shadow_AntiMagicShell" },
}

local function summonInfo(key, name, spell)
    return {
        key = key, name = L[name],
        icon = select(3, GetSpellInfo(spell)) or "Interface\\Icons\\INV_Misc_QuestionMark",
    }
end

local MAGE_ELEMENTALS = {
    summonInfo("waterelemental", "Water Elemental", 31687),
}

local DEATH_KNIGHT_SUMMONS = {
    summonInfo("ghoul", "Ghoul", 46584),
    summonInfo("armyghoul", "Army of the Dead", 42650),
    summonInfo("gargoyle", "Gargoyle", 49206),
    summonInfo("bloodworm", "Bloodworm", 50452),
}

local playerClass, TOTEMS, DEMONS, ELEMENTALS, SUMMONS, FORMS, TAB_NAME

function Transmog:InitializeFormClass(class)
    playerClass = class
    TOTEMS = class == "SHAMAN"
    DEMONS = class == "WARLOCK"
    ELEMENTALS = class == "MAGE"
    SUMMONS = class == "DEATHKNIGHT"
    FORMS = TOTEMS and SHAMAN_TOTEMS or DEMONS and WARLOCK_DEMONS
        or ELEMENTALS and MAGE_ELEMENTALS or SUMMONS and DEATH_KNIGHT_SUMMONS or DRUID_FORMS
    TAB_NAME = TOTEMS and L["Totems"] or DEMONS and L["Demons"]
        or ELEMENTALS and L["Elementals"] or SUMMONS and L["Summons"] or L["Forms"]
    self.formKey = FORMS[1].key
end

function Transmog:RequestFormLooks()
    self:aSend((ELEMENTALS or SUMMONS) and "GetForms:summons" or "GetForms")
end

local function formInfo(key)
    for _, f in ipairs(FORMS) do
        if f.key == key then
            return f
        end
    end
end

function Transmog:FormUnlockHint(entry)
    if self.cosmeticUnlockItem then return "" end
    if entry.spell then
        return L["Comes with "] .. entry.spell .. "."
    end
    if entry.phase and entry.phase > 0 then
        local names = self.PHASE_NAMES or {}
        return L["Unlocks when you clear "] .. (names[entry.phase] or (L["progression phase "] .. entry.phase)) .. "."
    end
    return L["Not unlockable yet."]
end

function Transmog:RestoreFormPreviewModel()
    local model = TransmogFramePlayerModel
    local scale = model.formPreviewScale
    if not scale then return end

    self:ForgetPreview(model)
    model.formPreviewScale = nil
    model:SetUnit("player")
    model:SetModelScale(scale)
    self:RefreshPreviewModel()
end

-- The big character model shows the selected look or the hovered tile.
function Transmog:PreviewFormLook(preview)
    if not preview or preview == 0 then
        self:RestoreFormPreviewModel()
        return
    end

    local model = TransmogFramePlayerModel
    -- Creature cameras can be tilted. Zoom the model without translating it along a world axis.
    model.formPreviewScale = model.formPreviewScale or model:GetModelScale()
    -- If the look never loads, show the character again rather than an empty frame.
    self:ShowPreview(model, { creature = preview }, nil, false, function()
        self:RestoreFormPreviewModel()
    end)
end

function Transmog:SelectedFormLook(key)
    return self.lockedFormPreview or self.formPending[key] or (self.formChosen or {})[key] or 0
end

local function findFormLook(list, key, id)
    for _, entry in ipairs(list) do
        if entry.id == id and entry.form == key then
            return entry
        end
    end
end

function Transmog:SelectedFormPreview()
    local id = self:SelectedFormLook(self.formKey)
    if id == 0 then return self.formDefaultPreviews[self.formKey] or 0 end
    local entry = findFormLook(self.formList, self.formKey, id)
    return entry and entry.preview or 0
end

function Transmog:SetFormsTabActive(active)
    if not TransmogFrameFormsButton then
        return
    end
    self:SetTabLook(TransmogFrameFormsButton, active)
    TransmogFrameFormsButtonText:SetText((active and HIGHLIGHT_FONT_COLOR_CODE or NORMAL_FONT_COLOR_CODE) .. TAB_NAME)
end

-- The form picker: one icon per form above the grid.
function Transmog:FormPicker()
    if self.formPicker then
        return self.formPicker
    end
    local picker = CreateFrame("Frame", "TransmogFrameFormPicker", TransmogFrame)
    picker:SetWidth(table.getn(FORMS) * 26)
    picker:SetHeight(22)
    picker:SetPoint("TOPLEFT", TransmogFrame, "TOPLEFT", 268, -80)
    picker.buttons = {}
    for i, f in ipairs(FORMS) do
        local b = CreateFrame("Button", "TransmogFrameFormPicker" .. f.key, picker)
        b:SetWidth(22)
        b:SetHeight(22)
        b:SetPoint("LEFT", picker, "LEFT", (i - 1) * 26, 0)
        b:SetNormalTexture(f.icon)
        b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        b.selected = b:CreateTexture(nil, "OVERLAY")
        b.selected:SetTexture("Interface\\Buttons\\CheckButtonHilight")
        b.selected:SetBlendMode("ADD")
        b.selected:SetAllPoints(b)
        b.key = f.key
        b:SetScript("OnClick", function(button)
            if Transmog.lockedFormPreview and Transmog.formKey ~= button.key then
                Transmog.lockedFormPreview = nil
                Transmog:calculateCost()
            end
            Transmog.formKey = button.key
            Transmog.currentPage = 1
            PlaySound("igMainMenuOptionCheckBoxOn")
            Transmog:RenderForms()
        end)
        b:SetScript("OnEnter", function(button)
            GameTooltip:SetOwner(button, "ANCHOR_TOP")
            GameTooltip:AddLine(formInfo(button.key).name, 1, 1, 1)
            local unlocked, total = Transmog:CountForms(button.key)
            GameTooltip:AddLine(unlocked .. "/" .. total .. L[" looks unlocked"], 1, 0.82, 0)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        picker.buttons[f.key] = b
    end
    self.formPicker = picker
    return picker
end

function Transmog:CountForms(key)
    local unlocked, total = 0, 0
    for _, entry in ipairs(self.formList) do
        if not key or entry.form == key then
            total = total + 1
            if entry.unlocked then
                unlocked = unlocked + 1
            end
        end
    end
    return unlocked, total
end

local function updateFormCount(self)
    local unlocked, total = self:CountForms()
    TransmogFrameCollectedCollectedStatus:SetText(TAB_NAME .. ": " .. unlocked .. "/" .. total)
end

local function updateFormSelection(self, previous)
    local selected = self:SelectedFormLook(self.formKey)
    if selected ~= previous then
        for i, frame in ipairs(self.ItemButtons) do
            if frame:IsShown() and (frame.id == selected or frame.id == previous) then
                self:SetTileLook(getglobal('TransmogLook' .. i .. 'Button'), frame.id == selected)
            end
        end
    end
    self:PreviewFormLook(self:SelectedFormPreview())
end

-- The tiles are shared with the other tabs: give them their item model back.
function Transmog:LeaveFormsView()
    if self.lockedFormPreview then
        self.lockedFormPreview = nil
        self:calculateCost()
    end
    self:SetFormsTabActive(false)
    self:RestoreFormPreviewModel()
    if self.formPicker then
        self.formPicker:Hide()
    end
    self:HideTilePreviews()
    for i in pairs(self.ItemButtons) do
        local model = getglobal('TransmogLook' .. i .. 'ItemModel')
        if model then
            model:Show()
        end
    end
end

function Transmog:OnFormsStart(phase)
    self.formList = {}
    self.formDefaultPreviews = {}
    self.formPhase = phase or 0
end

function Transmog:OnForm(display, unlocked, phase, form, preview, name)
    table.insert(self.formList, {
        id = display, unlocked = unlocked == 1, phase = phase, form = form, preview = preview, name = L[name],
    })
end

-- Always right after its Form line. The name comes from the client's own Spell.dbc.
function Transmog:OnFormSpell(display, spellId)
    local entry = self.formList and self.formList[#self.formList]
    if entry and entry.id == display and spellId then
        entry.spell = GetSpellInfo(spellId) or L["a spell you haven't learned"]
    end
end

local function stageFormLook(self, id)
    local key = self.formKey
    self.lockedFormPreview = nil
    if id == (self.formChosen[key] or 0) then
        self.formPending[key] = nil
    else
        self.formPending[key] = id
    end
end

function Transmog:RefreshFormCollection()
    if self.tab ~= 'forms' or not TransmogFrame:IsVisible() then return end

    if self.lockedFormPreview then
        local entry = findFormLook(self.formList, self.formKey, self.lockedFormPreview)
        if not entry then
            self.lockedFormPreview = nil
            self:calculateCost()
        elseif entry.unlocked then
            stageFormLook(self, entry.id)
            self:calculateCost()
        end
    end
    self:RenderForms()
end

function Transmog:OnFormsLoaded()
    self.serverSupportsForms = true
    if TransmogFrameFormsButton then
        TransmogFrameFormsButton:Show()
        self:SetFormsTabActive(self.tab == 'forms')
    end
    self:RefreshFormCollection()
end

local function unlockFormLooks(self, purchasedId, unlockedByForm)
    local changed = {}
    local currentChanged = false
    for _, entry in ipairs(self.formList) do
        local unlocked = unlockedByForm and unlockedByForm[entry.form]
        if not entry.unlocked and (entry.id == purchasedId or (unlocked and unlocked[entry.id])) then
            entry.unlocked = true
            changed[entry] = true
            currentChanged = currentChanged or entry.form == self.formKey
        end
    end
    if not next(changed) or self.tab ~= 'forms' or not TransmogFrame:IsVisible() then return end

    if self.lockedFormPreview and changed[findFormLook(self.formList, self.formKey, self.lockedFormPreview)] then
        stageFormLook(self, self.lockedFormPreview)
        self:calculateCost()
    end
    if currentChanged then
        self:RenderForms()
    else
        updateFormCount(self)
    end
end

function Transmog:OnFormLookPurchased(id)
    unlockFormLooks(self, id)
end

-- "bear=95003,cat=0,..."
function Transmog:OnFormStatus(text)
    self.formChosen = {}
    local changed = false
    for key, display in string.gmatch(text, "(%a+)=(%d+)") do
        local id = tonumber(display)
        self.formChosen[key] = id
        if self.formPending[key] == id then
            self.formPending[key] = nil
            changed = true
        end
    end
    if changed then self:calculateCost() end
    if self.tab == 'forms' and TransmogFrame:IsVisible() then
        self:RenderForms()
    end
end

function Transmog:OnFormsUnlocked(phase, sentDelta)
    self.formPhase = tonumber(phase) or self.formPhase
    if not sentDelta then self:RequestFormLooks() end
end

function Transmog:OnFormUnlockDelta(appearances)
    local unlocked = {}
    for kind, id in appearances:gmatch("(%a+),(%d+)") do
        unlocked[kind] = unlocked[kind] or {}
        unlocked[kind][tonumber(id)] = true
    end
    unlockFormLooks(self, nil, unlocked)
end

function Transmog:ApplyFormResult(success, key, id)
    if success == 1 and key and key ~= "" then
        self.formChosen[key] = id
        self.formPending[key] = nil
    elseif success == 2 then
        DEFAULT_CHAT_FRAME:AddMessage(L["Not enough money"])
    else
        if key then self.formPending[key] = nil end
        DEFAULT_CHAT_FRAME:AddMessage(L["|cffff4444[Transmog]|r Couldn't change the look (not unlocked yet?)."])
        if self.tab == 'forms' and TransmogFrame:IsVisible() then self:RenderForms() end
    end
    self:FinishApply(success)
end

function Transmog:TryForm(id)
    if (self.pendingApplyCount or 0) > 0 then return end
    local key = self.formKey
    local entry = findFormLook(self.formList, key, id)
    if id ~= 0 and not entry then return end

    local previous = self:SelectedFormLook(key)
    if entry and not entry.unlocked then
        self.lockedFormPreview = id
    else
        stageFormLook(self, id)
    end

    updateFormSelection(self, previous)
    self:calculateCost()
end

-- Show the selected collection filter for the picked form.
function Transmog:RenderForms()
    self:hideItems(true)
    self:hideItemBorders()
    self:hidePlayerItemsBorders()
    TransmogFrameSplash:Hide()
    TransmogFrameInstructions:Hide()
    TransmogFrameNoTransmogs:Hide()
    self:ShowAppearanceFilters()

    local key = self.formKey
    local picker = self:FormPicker()
    picker:Show()
    for k, b in pairs(picker.buttons) do
        if k == key then
            b.selected:Show()
        else
            b.selected:Hide()
        end
    end

    updateFormCount(self)

    local info = formInfo(key)
    local includeMissing = self.cosmeticMissing.forms
    local entries = { {
        id = 0, name = L["Default %s"]:format(info.name), unlocked = true,
        icon = info.icon, preview = self.formDefaultPreviews[key],
    } }
    for _, entry in ipairs(self.formList) do
        if entry.form == key and (entry.unlocked or includeMissing) then
            table.insert(entries, entry)
        end
    end

    local count = table.getn(entries)
    self.totalPages = math.max(1, self:ceil(count / self.ipp))
    if self.currentPage > self.totalPages then
        self.currentPage = self.totalPages
    end

    local selected = self:SelectedFormLook(key)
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

            local button = getglobal('TransmogLook' .. itemIndex .. 'Button')
            button:SetID(entry.id)
            getglobal('TransmogLook' .. itemIndex .. 'ButtonRevert'):Hide()
            getglobal('TransmogLook' .. itemIndex .. 'ButtonCheck'):Hide()
            Transmog:SetTileLook(button, entry.id == selected)

            AddButtonOnEnterTextTooltip(button, "|cffff80ff" .. entry.name, function()
                if entry.id == 0 then
                    local defaultHint = TOTEMS and L["Your race's %s."]
                        or DEMONS and L["The %s's own look."] or L["Your usual %s."]
                    return defaultHint:format(info.name)
                end
                if entry.unlocked then
                    return entry.id == self.formChosen[key] and L["You're using this look."]
                        or L["Click to preview this look for %s."]:format(info.name)
                end
                return L["|cffff4444Locked.|r "] .. self:FormUnlockHint(entry)
            end)
            -- Restore the selected preview after hovering another tile.
            local onEnter, onLeave = button:GetScript("OnEnter"), button:GetScript("OnLeave")
            local preview = entry.preview
            button:SetScript("OnEnter", function(...)
                if onEnter then onEnter(...) end
                if Transmog.tab == 'forms' then
                    Transmog:PreviewFormLook(preview)
                end
            end)
            button:SetScript("OnLeave", function(...)
                if onLeave then onLeave(...) end
                if Transmog.tab == 'forms' then
                    Transmog:PreviewFormLook(Transmog:SelectedFormPreview())
                end
            end)

            getglobal('TransmogLook' .. itemIndex .. 'ItemModel'):Hide()
            local model, icon = self:TilePreview(frame, button, "creature")
            if not preview or preview == 0 then
                self:ForgetPreview(model)
                model:Hide()
                icon:SetTexture(entry.icon or info.icon)
                icon:Show()
            else
                icon:Hide()
                model:Show()
                self:ShowPreview(model, { creature = preview }, 'forms', not entry.unlocked, function()
                    icon:SetTexture(entry.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
                    icon:Show()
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

    self:PreviewFormLook(self:SelectedFormPreview())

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

function Transmog:ShowFormsView()
    self.currentPage = 1
    local previousKey = self.formKey
    -- Open on the form the druid is in, if it's one with looks.
    local form = playerClass == "DRUID" and GetShapeshiftForm and GetShapeshiftForm() or 0
    if form > 0 then
        local _, name = GetShapeshiftFormInfo(form)
        for _, f in ipairs(FORMS) do
            if name and (name == f.name or (f.key == "bear" and name == DIRE_BEAR_NAME)
                    or (f.key == "flight" and name == SWIFT_FLIGHT_NAME)) then
                self.formKey = f.key
            end
        end
    end
    -- A warlock's tab opens on the demon that is out. The Infernal shares the Doomguard's family,
    -- and the others go by names of their own (Zhar'tuk the Imp), so: its name, else its family.
    if DEMONS then
        local name, family = UnitName("pet"), UnitCreatureFamily("pet")
        local byFamily
        for _, f in ipairs(FORMS) do
            if name == f.name then
                self.formKey = f.key
                byFamily = nil
                break
            elseif family == f.name then
                byFamily = f.key
            end
        end
        if byFamily then
            self.formKey = byFamily
        end
    end
    if self.lockedFormPreview and self.formKey ~= previousKey then
        self.lockedFormPreview = nil
        self:calculateCost()
    end
    self:RenderForms()
end
