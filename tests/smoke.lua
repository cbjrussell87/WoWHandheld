-- Offline smoke test with a minimal WoW API stub. Run via tests/run.py.
local scripts, named, binds, cvars, log = {}, {}, {}, {}, {}
local combat = false
local pad = { buttons = {}, sticks = { { x = 0, y = 0, len = 0 }, { x = 0, y = 0, len = 0 } } }

local function widget()
    local w = { shown = true, scripts = {} }
    local mt = {}
    mt.__index = function(t, k)
        if k == "SetScript" then return function(self, n, f) self.scripts[n] = f end end
        if k == "Show" then return function(self) self.shown = true end end
        if k == "Hide" then return function(self) self.shown = false end end
        if k == "IsShown" then return function(self) return self.shown end end
        if k == "SetShown" then return function(self, v) self.shown = v end end
        if k == "SetText" then return function(self, v) self.text = v end end
        if k == "GetFont" then return function() return "font", 12, "" end end
        if k == "CreateTexture" or k == "CreateFontString" then return function() return widget() end end
        if k == "RegisterEvent" then return function(self, e)
            if e == "BOGUS_EVENT" then error("unknown event") end
            local ev = rawget(self, "events") or {}; rawset(self, "events", ev); ev[e] = true
        end end
        return function() end
    end
    return setmetatable(w, mt)
end

local frames = {}
function CreateFrame(_, name) local f = widget(); if name then named[name] = f; _G[name] = f end
    frames[#frames + 1] = f; return f end
UIParent, GameTooltip = widget(), widget()
ChatFrame1 = widget()
NUM_CHAT_WINDOWS = 1
function InCombatLockdown() return combat end
function ClearOverrideBindings(o) binds[o] = nil end
function SetOverrideBinding(o, _, key, cmd) binds[o] = binds[o] or {}; binds[o][key] = "cmd:" .. cmd end
function SetOverrideBindingClick(o, _, key, btn) binds[o] = binds[o] or {}; binds[o][key] = btn end
function GetBuildInfo() return "1.60.1", "71139", "Nov 25 2026", 16001 end
function GetMoney() return 100000 end
function CanMerchantRepair() return true end
function GetRepairAllCost() return 500, true end
function RepairAllItems() log.repaired = true end
SlashCmdList = {}
C_CVar = { GetCVar = function(n) return cvars[n] or "1" end, GetCVarDefault = function() return "2" end,
    SetCVar = function(n, v) cvars[n] = v end }
C_GamePad = { GetActiveDeviceID = function() return 1 end, GetDeviceMappedState = function() return pad end }
C_Container = { GetContainerNumSlots = function() return 2 end,
    GetContainerItemInfo = function(_, s) return { quality = s == 1 and 0 or 3 } end,
    UseContainerItem = function() log.sold = (log.sold or 0) + 1 end, SortBags = function() log.sorted = true end }
C_Map = { GetBestMapForUnit = function() return 1 end,
    GetPlayerMapPosition = function() return { GetXY = function() return 0.5, 0.5 end } end,
    CanSetUserWaypointOnMap = function() return true end, SetUserWaypoint = function() log.wp = true end }
UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { m, x, y } end }
local printed = {}
function print(...) printed[#printed + 1] = table.concat({ ... }, " ", 1, select("#", ...)) end

local NS = {}
for _, file in ipairs(FILES) do
    local chunk = assert(loadstring(SOURCES[file], file))
    chunk("WoWHandheld", NS)
end

local function fire(event, ...)
    for _, f in ipairs(frames) do
        local ev = rawget(f, "events"); if ev and ev[event] then f.scripts.OnEvent(f, event, ...) end
    end
end
local function click(name) named[name].scripts.OnClick(named[name]) end
local function check(cond, msg) if not cond then error("FAIL: " .. msg .. "\n" .. table.concat(printed, "\n"), 2) end end

fire("ADDON_LOADED", "WoWHandheld")
fire("PLAYER_LOGIN")
check(WoWHandheldDB.radial.stick == 2, "defaults merged")
check(cvars.GamepadMapScrollSpeed == "2", "map cvar scaled")
NS:On("BOGUS_EVENT", function() end)  -- must not throw

-- Radial: open, navigate, confirm panel binding
WoWHandheld_ToggleRadial()
local rf = named.WoWHandheldRadial
check(rf:IsShown(), "radial opens")
check(binds[rf].PAD1 == "cmd:TOGGLEWORLDMAP", "A bound to map command, got " .. tostring(binds[rf].PAD1))
click("WoWHandheldRadialNext")
check(binds[rf].PAD1 == "cmd:OPENALLBAGS", "next -> bags")
rf.scripts.OnUpdate(rf, 0.02)
check(rf:IsShown(), "nav press does not close")
-- stick aim down (slot 5 of 8 = quests)
pad.sticks[2] = { x = 0, y = -1, len = 1 }
rf.scripts.OnUpdate(rf, 0.02)
check(binds[rf].PAD1 == "cmd:TOGGLEQUESTLOG", "stick down -> quests, got " .. tostring(binds[rf].PAD1))
pad.sticks[2] = { x = 0, y = 0, len = 0 }
-- A pressed (client runs the binding); radial should close within two frames
pad.buttons[1] = true
rf.scripts.OnUpdate(rf, 0.02); rf.scripts.OnUpdate(rf, 0.02)
check(not rf:IsShown() and binds[rf] == nil, "unhandled press closes and unbinds")
pad.buttons[1] = false

-- Radial: func slot via confirm button
WoWHandheld_ToggleRadial()
for _ = 1, 5 do click("WoWHandheldRadialNext") end   -- slot 6 = SORT
check(binds[rf].PAD1 == "WoWHandheldRadialConfirm", "func slot uses confirm button")
click("WoWHandheldRadialConfirm")
check(log.sorted and not rf:IsShown(), "sort ran and radial closed")

-- Combat: refuses to open; closes on combat start
combat = true; WoWHandheld_ToggleRadial(); check(not rf:IsShown(), "no radial in combat"); combat = false
WoWHandheld_ToggleRadial(); fire("PLAYER_REGEN_DISABLED")
check(not rf:IsShown() and binds[rf] == nil, "combat start closes radial")

-- Options
WoWHandheld_ToggleOptions()
local of = named.WoWHandheldOptions
check(of:IsShown() and binds[of].PADDUP == "WoWHandheldOptUp", "options open + bound")
click("WoWHandheldOptRight"); check(WoWHandheldDB.scale.enabled == true, "toggle bool")
click("WoWHandheldOptDown"); click("WoWHandheldOptRight")
check(math.abs(WoWHandheldDB.scale.ui - 1.05) < 1e-6, "range step")
for _ = 1, 9 do click("WoWHandheldOptDown") end
click("WoWHandheldOptRight"); of.scripts.OnGamePadButtonDown(of, "PADRSTICK")
check(WoWHandheldDB.radial.key == "PADRSTICK", "captured radial key")
click("WoWHandheldOptClose"); check(not of:IsShown() and binds[of] == nil, "options close")

-- Vendor + waypoint
fire("MERCHANT_SHOW")
check(log.sold == 5 and log.repaired, "sold greys and repaired, sold=" .. tostring(log.sold))
NS.Tweaks.WaypointHere(); check(log.wp, "waypoint")
for _, p in ipairs(printed) do check(not p:find("ff5555"), "error printed: " .. p) end
return "all smoke checks passed"
