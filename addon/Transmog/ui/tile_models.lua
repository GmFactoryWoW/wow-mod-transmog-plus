local Transmog = _G.Transmog
local L = Transmog.L

-- 3D previews in the Forms and Backpacks tiles and in the large preview.
-- A 3.3.5 model frame shows a creature only once the client has it cached, and loads a model
-- file in the background, so a preview is re-set until the frame reports a model (GetModel).
-- A tile shows its model after the camera and lighting are applied. The model sits on a layer
-- above the tile's button because the button's opaque background covers the tile frame.
-- A locked look keeps its colours under a dim light, with a padlock in the tile's corner.

local LIGHT = { 1, 0, 0, -0.707, -0.707, 0.7, 1.0, 1.0, 1.0, 0.8, 1.0, 1.0, 0.8 }
local DIM = { 1, 0, 0, -0.707, -0.707, 0.3, 1.0, 1.0, 1.0, 0.3, 1.0, 1.0, 0.8 }
local RETRY_EVERY = 0.4
local MAX_TRIES = 30 -- 12 seconds

-- Framing per tab: model scale, then SetPosition's depth (toward the camera), side and height.
-- /transmog tilecam changes it for the session, to find better numbers.
Transmog.tileCamera = {
    forms = { 1, 0, 0, 0 },
    backpacks = { 1, 0, 0, 0 },
}

local function loaded(model)
    local file = model:GetModel()
    return type(file) == "string" and file ~= ""
end

local function frameModel(model)
    local cam = model.cameraKey and Transmog.tileCamera[model.cameraKey]
    if cam then
        model:SetModelScale(cam[1])
        model:SetPosition(cam[2], cam[3], cam[4])
    end
    model:SetFacing(model.facing or 0.6)
    if model.cameraKey then
        model:SetLight(unpack(model.locked and DIM or LIGHT))
    end
end

local function revealModel(model)
    frameModel(model)
    if model.cameraKey then
        model:SetAlpha(1)
    end
    if model.onReady then
        model.onReady(model)
    end
end

local function load(model)
    if model.want.creature then
        model:SetCreature(model.want.creature)
    else
        model:SetModel(model.want.file)
    end
end

local loader = CreateFrame("Frame")
loader:Hide()
loader.pending = {}
loader.wait = 0
loader.reported = {}
loader:SetScript("OnUpdate", function(self, elapsed)
    self.wait = self.wait - elapsed
    local retry = self.wait <= 0
    if retry then
        self.wait = RETRY_EVERY
    end

    for model in pairs(self.pending) do
        if not model:IsVisible() or not model.want then
            self.pending[model] = nil
        elseif loaded(model) then
            self.pending[model] = nil
            revealModel(model)
        elseif retry then
            model.tries = model.tries + 1
            if model.tries > MAX_TRIES then
                self.pending[model] = nil
                local want = model.want
                model.wantKey = nil
                if model.onFail then
                    model.onFail(model)
                end
                if not self.reported.any then
                    self.reported.any = true
                    local what = want.creature and (L["creature "] .. want.creature) or want.file
                    DEFAULT_CHAT_FRAME:AddMessage(L.PreviewFailed:format(tostring(what)))
                end
            else
                load(model)
            end
        end
    end
    if not next(self.pending) then
        self:Hide()
    end
end)

local function setLocked(model, locked)
    model.locked = locked
    if model.lock then
        if locked then
            model.lock:Show()
        else
            model.lock:Hide()
        end
    end
end

function Transmog:UnlockCosmeticTile(frame, button)
    local model = frame.tileModel
    setLocked(model, false)
    if model.cameraKey and loaded(model) then
        model:SetLight(unpack(LIGHT))
    end
    frame.tileIcon:SetDesaturated(false)
    frame.tileIcon:SetVertexColor(1, 1, 1)
    if FashionTooltip:IsShown() and FashionTooltip:IsOwned(button) then
        frame.showCosmeticTooltip(button)
    end
end

-- Shows a creature ({ creature = entry }) or a model file ({ file = path }) in a model frame.
-- cameraKey picks the framing (nil: leave the frame's own). onReady runs after the model is framed.
function Transmog:ShowPreview(model, want, cameraKey, locked, onFail, onReady)
    local key = want.creature or want.file
    model.cameraKey = cameraKey
    model.onFail = onFail
    model.onReady = onReady
    setLocked(model, locked)
    if model.wantKey ~= key then
        model.wantKey = key
        model.want = want
        model.tries = 0
        model:ClearModel()
        load(model)
    end
    if loaded(model) then
        loader.pending[model] = nil
        revealModel(model)
    else
        if cameraKey then
            model:SetAlpha(0)
        end
        if not next(loader.pending) then
            loader.wait = RETRY_EVERY
        end
        loader.pending[model] = true
        loader:Show()
    end
end

function Transmog:ForgetPreview(model)
    model.want = nil
    model.wantKey = nil
    model.onReady = nil
    loader.pending[model] = nil
    if model.cameraKey then
        model:SetAlpha(1)
    end
    if model.lock then
        model.lock:Hide()
    end
end

-- The preview layer of a tile: a model and an icon above its button, and a padlock above the
-- model for a locked look. kind is "creature" (Forms, Totems) or "file" (Backpacks), and each
-- gets its own model frame: a frame that has shown a creature keeps showing it when it's then
-- given a model file, so the Backpacks tab drew the totems or forms that tile had last held.
local function newTileModel(layer, button)
    local model = CreateFrame("PlayerModel", nil, layer)
    model:SetWidth(76)
    model:SetHeight(96)
    model:SetPoint("CENTER", button, "CENTER", 0, 0)
    model:SetFrameLevel(layer:GetFrameLevel() + 1)
    model:EnableMouse(false)
    local lockLayer = CreateFrame("Frame", nil, layer)
    lockLayer:SetAllPoints(button)
    lockLayer:SetFrameLevel(model:GetFrameLevel() + 1)
    lockLayer:EnableMouse(false)
    model.lock = lockLayer:CreateTexture(nil, "OVERLAY")
    model.lock:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-LOCK")
    model.lock:SetTexCoord(0, 0.71875, 0, 0.875)
    model.lock:SetWidth(12)
    model.lock:SetHeight(14)
    model.lock:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -8, 10)
    model.lock:Hide()
    model:Hide()
    return model
end

function Transmog:TilePreview(frame, button, kind)
    if not frame.tileModels then
        local layer = CreateFrame("Frame", nil, frame)
        layer:SetAllPoints(button)
        layer:SetFrameLevel(button:GetFrameLevel() + 2)
        layer:EnableMouse(false)
        local icon = layer:CreateTexture(nil, "OVERLAY")
        icon:SetWidth(48)
        icon:SetHeight(48)
        icon:SetPoint("CENTER", button, "CENTER", 0, 4)
        frame.tileLayer, frame.tileIcon, frame.tileModels = layer, icon, {}
    end
    for other, model in pairs(frame.tileModels) do
        if other ~= kind then
            self:ForgetPreview(model)
            model:Hide()
        end
    end
    if not frame.tileModels[kind] then
        frame.tileModels[kind] = newTileModel(frame.tileLayer, button)
    end
    frame.tileModel = frame.tileModels[kind]
    return frame.tileModel, frame.tileIcon
end

function Transmog:HideTilePreviews()
    for _, frame in pairs(self.ItemButtons) do
        if frame.tileModels then
            for _, model in pairs(frame.tileModels) do
                self:ForgetPreview(model)
                model:Hide()
            end
            frame.tileIcon:Hide()
        end
    end
end

-- /transmog tilecam <scale> <depth> <side> <height>: frames the Forms or Backpacks tiles
-- (whichever tab is open) for this session.
function Transmog:TileCameraCommand(args)
    local key = self.tab
    if not self.tileCamera[key] or not TransmogFrame:IsVisible() then
        DEFAULT_CHAT_FRAME:AddMessage(L["|cffff80ff[Transmog]|r Open the Forms or Backpacks tab first."])
        return
    end
    local vals = {}
    for v in string.gmatch(args or "", "%S+") do
        table.insert(vals, tonumber(v))
    end
    local cam = self.tileCamera[key]
    for i = 1, 4 do
        if vals[i] then
            cam[i] = vals[i]
        end
    end
    for _, frame in pairs(self.ItemButtons) do
        if frame.tileModel and frame.tileModel:IsVisible() and loaded(frame.tileModel) then
            frameModel(frame.tileModel)
        end
    end
    DEFAULT_CHAT_FRAME:AddMessage(string.format(L.TileSettings,
        key, cam[1], cam[2], cam[3], cam[4]))
end
