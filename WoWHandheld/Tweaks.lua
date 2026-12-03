-- Handheld tweaks: UI scaling and the native gamepad map's scroll / zoom speed.
local _, NS = ...
local T = {}
NS.Tweaks = T
NS:RegisterModule(T)

-- Multiply one of the game's gamepad map CVars relative to its default.
local function scaleCVar(name, mult)
    if not (C_CVar and C_CVar.GetCVarDefault) then return end
    local def = tonumber(C_CVar.GetCVarDefault(name))
    if def then C_CVar.SetCVar(name, tostring(def * mult)) end
end

function T:Apply()
    local db = NS.db
    NS:AfterCombat(function()
        if db.scale.enabled then UIParent:SetScale(db.scale.ui) end
        for i = 1, (NUM_CHAT_WINDOWS or 10) do
            local cf = _G["ChatFrame" .. i]
            local font, _, flags = cf and cf:GetFont()
            if font then cf:SetFont(font, db.scale.chatFont, flags) end
        end
        if GameTooltip then GameTooltip:SetScale(db.scale.tooltip) end
        scaleCVar("GamepadMapScrollSpeed", db.map.scroll)
        scaleCVar("GamepadMapScrollSpeedFullScreen", db.map.scroll)
        scaleCVar("GamepadMapZoomSpeed", db.map.zoom)
    end)
end

function T:OnInit() self:Apply() end
