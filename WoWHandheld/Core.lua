-- WoW Handheld core: saved variables, events, gamepad helpers.
--
-- Rules this addon follows on WoW Forever's native Gamepad UI (community-reported pitfalls):
--   * never call ToggleCharacter / OpenWorldMap / OpenAllBags / ShowUIPanel from addon code
--   * never show a StaticPopup or a Blizzard context menu
--   * never register in the Blizzard Settings panel
--   * only touch bindings out of combat
-- Game panels are opened by pointing an override binding at the game's own binding command,
-- so the client runs it, not us.
local ADDON, NS = ...

BINDING_HEADER_WOWHANDHELD = "WoW Handheld"
BINDING_NAME_WOWHANDHELD_OPTIONS = "Toggle handheld options"
BINDING_NAME_WOWHANDHELD_GUIDE = "Toggle class guide"

local defaults = {
    scale    = { enabled = false, ui = 1.0, chatFont = 16, tooltip = 1.15 },
    map      = { scroll = 1.0, zoom = 1.0 },   -- multipliers on the game's default gamepad map speeds
    rotation = {
        enabled = true,
        spec = "AUTO",        -- "AUTO" or a spec key from the class data (e.g. "ENHANCEMENT")
        reminders = true,     -- weapon imbue / shield / totem reminders
        totems = true,
        coach = true,         -- streak and accuracy under the prompt
        legend = false,       -- always-on list of your buttons
        scale = 1.0,
        x = 0, y = -140,      -- offset from screen centre
    },
    threat   = { enabled = true },
}

local function merge(dst, src)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            merge(dst[k], v)
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

function NS:Print(...) print("|cff33ccffWoW Handheld|r:", ...) end

function NS:Try(label, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then self:Print("|cffff5555" .. label .. ":|r", err) end
    return ok
end

-- Events ---------------------------------------------------------------------------------
local frame = CreateFrame("Frame")
local handlers = {}
function NS:On(event, fn)
    if not handlers[event] then
        -- Registering an event the client doesn't know throws; don't let that abort the file.
        if not pcall(frame.RegisterEvent, frame, event) then return end
        handlers[event] = {}
    end
    table.insert(handlers[event], fn)
end
frame:SetScript("OnEvent", function(_, event, ...)
    for _, fn in ipairs(handlers[event] or {}) do NS:Try(event, fn, ...) end
end)

local pending = {}
function NS:AfterCombat(fn)
    if InCombatLockdown() then pending[#pending + 1] = fn else NS:Try("deferred", fn) end
end
NS:On("PLAYER_REGEN_ENABLED", function()
    local q = pending; pending = {}
    for _, fn in ipairs(q) do NS:Try("deferred", fn) end
end)

NS.modules = {}
function NS:RegisterModule(mod) table.insert(self.modules, mod) end

NS:On("ADDON_LOADED", function(name)
    if name ~= ADDON then return end
    WoWHandheldDB = WoWHandheldDB or {}
    merge(WoWHandheldDB, defaults)
    NS.db = WoWHandheldDB
end)
NS:On("PLAYER_LOGIN", function()
    for _, m in ipairs(NS.modules) do
        if m.OnInit then NS:Try("init", m.OnInit, m) end
    end
    if not NS.db.seenIntro then
        NS.db.seenIntro = true
        NS:Print("open options from the addon compartment, or bind 'Toggle handheld options' under Key Bindings > AddOns.")
    end
end)

-- Gamepad helpers ------------------------------------------------------------------------
-- Raw pad state (non-consuming poll). Returns nil if the client lacks the API.
function NS:PadState()
    local gp = C_GamePad
    if not (gp and gp.GetActiveDeviceID and gp.GetDeviceMappedState) then return nil end
    local id = gp.GetActiveDeviceID()
    return id and gp.GetDeviceMappedState(id) or nil
end

-- Temporarily route pad buttons while one of our frames is open.
-- binds: key -> "ButtonName" (click that button) or { command = "BINDINGCOMMAND" }.
function NS:Capture(owner, binds)
    if InCombatLockdown() then return false end
    ClearOverrideBindings(owner)
    for key, target in pairs(binds) do
        if type(target) == "table" then
            SetOverrideBinding(owner, true, key, target.command)
        else
            SetOverrideBindingClick(owner, true, key, target)
        end
    end
    return true
end
function NS:Release(owner)
    NS:AfterCombat(function() ClearOverrideBindings(owner) end)
end
-- PLAYER_REGEN_DISABLED fires just before lockdown, so bindings can still be cleared here.
NS.closeOnCombat = {}
NS:On("PLAYER_REGEN_DISABLED", function()
    for _, close in ipairs(NS.closeOnCombat) do close() end
end)

-- Invisible helper button that override bindings can click.
function NS:ClickTarget(name, fn)
    local b = CreateFrame("Button", name, UIParent)
    b:RegisterForClicks("AnyDown")
    b:SetScript("OnClick", function() NS:Try(name, fn) end)
    return b
end

-- Slash command. Known client bug: with Chat Style = Classic and the Gamepad UI on, ANY addon
-- slash command can freeze the client, so the binding / compartment are the preferred routes.
SLASH_WOWHANDHELD1 = "/wh"
SlashCmdList.WOWHANDHELD = function(msg)
    if msg == "info" then
        NS:Print("client", GetBuildInfo())
    else
        WoWHandheld_ToggleOptions()
    end
end
