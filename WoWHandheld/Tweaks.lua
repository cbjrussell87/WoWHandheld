-- Small quality-of-life tweaks: scaling, gamepad map speed, vendor automation, waypoints.
local _, NS = ...
local T = {}
NS.Tweaks = T
NS:RegisterModule(T)

local function setCVar(name, value)
    if C_CVar and C_CVar.GetCVar(name) ~= nil then C_CVar.SetCVar(name, tostring(value)) end
end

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
        setCVar("autoLootDefault", db.tweaks.autoLoot and 1 or 0)
    end)
end

function T:OnInit() self:Apply() end

-- Vendor: sell grey items and repair.
NS:On("MERCHANT_SHOW", function()
    local db = NS.db.tweaks
    if db.sellJunk and C_Container then
        for bag = 0, (NUM_BAG_SLOTS or 4) do
            for slot = 1, C_Container.GetContainerNumSlots(bag) do
                local info = C_Container.GetContainerItemInfo(bag, slot)
                if info and info.quality == 0 and not info.hasNoValue then
                    C_Container.UseContainerItem(bag, slot)
                end
            end
        end
    end
    if db.repair and CanMerchantRepair and CanMerchantRepair() then
        local cost, canRepair = GetRepairAllCost()
        if canRepair and cost > 0 and GetMoney() >= cost then
            RepairAllItems()
            NS:Print("repaired for", C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString
                and C_CurrencyInfo.GetCoinTextureString(cost) or cost)
        end
    end
end)

function T.SortBags()
    if C_Container and C_Container.SortBags then C_Container.SortBags() end
end

-- Drop a map waypoint where you stand (mark a node, a corpse, a meeting spot).
function T.WaypointHere()
    local map = C_Map.GetBestMapForUnit("player")
    local pos = map and C_Map.GetPlayerMapPosition(map, "player")
    if not (pos and C_Map.CanSetUserWaypointOnMap(map)) then
        NS:Print("can't place a waypoint here.")
        return
    end
    C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(map, pos:GetXY()))
    NS:Print("waypoint set.")
end

function T.ClearWaypoint()
    if C_Map.HasUserWaypoint and C_Map.HasUserWaypoint() then C_Map.ClearUserWaypoint() end
end
