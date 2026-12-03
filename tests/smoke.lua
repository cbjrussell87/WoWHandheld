-- Offline smoke test with a minimal WoW API stub. Run via tests/run.py.
local named, binds, cvars = {}, {}, {}
local now, combat, grouped = 1000, false, false
local known = { ["Stormstrike"] = 17364, ["Earth Shock"] = 8042, ["Flame Shock"] = 8050, ["Frost Shock"] = 8056,
    ["Lightning Bolt"] = 403, ["Lightning Shield"] = 324, ["Windfury Weapon"] = 8232, ["Rockbiter Weapon"] = 8017,
    ["Strength of Earth Totem"] = 8075, ["Searing Totem"] = 3599, ["Healing Wave"] = 331,
    ["Lesser Healing Wave"] = 8004, ["Chain Heal"] = 1064, ["Purge"] = 370, ["Ghost Wolf"] = 2645,
    ["Cure Poison"] = 526, ["Mana Spring Totem"] = 5675 }
local cooldown, outOfRange, unusable, buffs, totems = {}, {}, {}, {}, {}
local imbued, target = true, true
local actions, cursor = {}, nil
local FIRST = 181

local function widget()
    local w = { shown = true, scripts = {} }
    return setmetatable(w, { __index = function(_, k)
        if k == "SetScript" then return function(self, n, f) self.scripts[n] = f end end
        if k == "Show" then return function(self) self.shown = true end end
        if k == "Hide" then return function(self) self.shown = false end end
        if k == "IsShown" then return function(self) return self.shown end end
        if k == "SetShown" then return function(self, v) self.shown = v and true or false end end
        if k == "SetText" then return function(self, v) self.text = v end end
        if k == "SetFormattedText" then return function(self, f, ...) self.text = f:format(...) end end
        if k == "SetValue" then return function(self, v) self.value = v end end
        if k == "GetFont" then return function() return "font", 12, "" end end
        if k == "CreateTexture" or k == "CreateFontString" then return function() return widget() end end
        if k == "RegisterEvent" then return function(self, e)
            if e == "BOGUS_EVENT" then error("unknown event") end
            local ev = rawget(self, "events") or {}; rawset(self, "events", ev); ev[e] = true
        end end
        return function() end
    end })
end

local frames = {}
function CreateFrame(_, name) local f = widget(); if name then named[name] = f; _G[name] = f end
    frames[#frames + 1] = f; return f end
UIParent, GameTooltip, ChatFrame1 = widget(), widget(), widget()
NUM_CHAT_WINDOWS = 1
function GetTime() return now end
function InCombatLockdown() return combat end
function UnitAffectingCombat() return combat end
function UnitClass() return "Shaman", "SHAMAN", 7 end
function UnitExists() return target end
function UnitCanAttack() return true end
function UnitIsDead() return false end
function UnitIsDeadOrGhost() return false end
function IsInGroup() return grouped end
function IsMounted() return false end
function GetWeaponEnchantInfo() return imbued end
function GetTotemInfo(slot) return totems[slot] or false end
function UnitDetailedThreatSituation() return false, 1, 42 end
function GetThreatStatusColor() return 1, 1, 0 end
function ClearOverrideBindings(o) binds[o] = nil end
function SetOverrideBinding(o, _, key, cmd) binds[o] = binds[o] or {}; binds[o][key] = "cmd:" .. cmd end
function SetOverrideBindingClick(o, _, key, btn) binds[o] = binds[o] or {}; binds[o][key] = btn end
function GetBuildInfo() return "1.60.1", "71139", "Nov 25 2026", 16001 end
function ClearCursor() cursor = nil end
function GetActionInfo(slot) local a = actions[slot]; if a then return a[1], a[2] end end
function PlaceAction(slot) actions[slot], cursor = cursor, actions[slot] end
function PickupAction(slot) cursor, actions[slot] = actions[slot], nil end
function PickupMacro(id) cursor = { "macro", id } end
SlashCmdList = {}
Enum = { InputDeviceInterfaceType = { Mkb = 0, Gamepad = 1 } }
C_InputInterfaceStyle = { GetCurrentStyle = function() return 1 end }
C_GamepadUI = { GetFirstGamepadActionStorageSlotIndex = function() return FIRST end }
C_CVar = { GetCVar = function(n) return cvars[n] or "1" end, GetCVarDefault = function() return "2" end,
    SetCVar = function(n, v) cvars[n] = v end }
C_Item = { PickupItem = function(id) cursor = { "item", id } end }
C_Spell = {
    GetSpellIDForSpellIdentifier = function(name) return known[name] end,
    IsSpellPassive = function() return false end,
    GetSpellTexture = function(id) return id end,
    IsSpellUsable = function(id) return not unusable[id] end,
    IsSpellInRange = function(id) if outOfRange[id] then return false end return true end,
    GetSpellCooldown = function(id)
        local c = cooldown[id]
        if c and c.start + c.dur > now then return { startTime = c.start, duration = c.dur } end
        return { startTime = 0, duration = 0 }
    end,
    PickupSpell = function(id) cursor = { "spell", id } end,
}
C_ActionBar = { FindSpellActionButtons = function(id)
    local out = {}
    for slot, a in pairs(actions) do if a[1] == "spell" and a[2] == id then out[#out + 1] = slot end end
    return #out > 0 and out or nil
end }
C_UnitAuras = { GetAuraDataBySpellName = function(_, name) return buffs[name] and {} or nil end }
C_ClassTalents = { GetActiveConfigID = function() return 1 end }
C_Traits = {
    GetConfigInfo = function() return { treeIDs = { 9 } } end,
    GetGroupDisplayInfoByTreeID = function() return {
        { groupID = 1, displayName = "Elemental Combat" }, { groupID = 2, displayName = "Enhancement" },
        { groupID = 3, displayName = "Restoration" } } end,
    GetGroupCurrencyInfo = function() return {
        { traitNodeGroupID = 2, currencyInfos = { { spent = 31 } } },
        { traitNodeGroupID = 3, currencyInfos = { { spent = 5 } } } } end,
}
local printed = {}
function print(...) printed[#printed + 1] = table.concat({ ... }, " ", 1, select("#", ...)) end

local NS = {}
for _, file in ipairs(FILES) do
    local chunk = assert(loadstring(SOURCES[file], file))
    chunk("WoWHandheld", NS)
end

local function fire(event, ...)
    for _, f in ipairs(frames) do
        local ev = rawget(f, "events")
        if ev and ev[event] then f.scripts.OnEvent(f, event, ...) end
    end
end
local function click(name) named[name].scripts.OnClick(named[name]) end
local function check(cond, msg) if not cond then error("FAIL: " .. msg .. "\n" .. table.concat(printed, "\n"), 2) end end
local function cast(name, cd)
    local id = known[name]
    if cd then cooldown[id] = { start = now, dur = cd } end
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", id)
end
local function names(list) local out = {} for i, e in ipairs(list) do out[i] = e.name end return table.concat(out, ",") end

fire("ADDON_LOADED", "WoWHandheld")
fire("PLAYER_LOGIN")
NS:On("BOGUS_EVENT", function() end)  -- must not throw
check(cvars.GamepadMapScrollSpeed == "2", "map cvar scaled")

-- Spec detection
local spec, key = NS.Spec:Get()
check(key == "ENHANCEMENT", "auto-detected spec, got " .. tostring(key))

-- Priority
local R = NS.Rotation
local next, due = R:Evaluate()
check(names(next) == "Stormstrike,Flame Shock,Earth Shock", "opening priority, got " .. names(next))
check(#due == 1 and due[1].name == "Lightning Shield", "shield reminder out of combat, got " .. names(due))
buffs["Lightning Shield"] = true
cast("Stormstrike", 8)
next = R:Evaluate()
check(names(next) == "Flame Shock,Earth Shock", "after Stormstrike, got " .. names(next))
cast("Flame Shock")
next = R:Evaluate()
check(#next == 0, "shocks share a cooldown, got " .. names(next))
now = now + 5
check(names(R:Evaluate()) == "Earth Shock", "Earth Shock while the burn ticks, got " .. names(R:Evaluate()))
now = now + 8
check(names(R:Evaluate()) == "Stormstrike,Flame Shock,Earth Shock", "burn expired, got " .. names(R:Evaluate()))
outOfRange[known["Stormstrike"]] = true
check(names(R:Evaluate()) == "Flame Shock,Earth Shock,Lightning Bolt", "at range, got " .. names(R:Evaluate()))
outOfRange = {}
unusable[known["Stormstrike"]] = true
check(names(R:Evaluate()) == "Flame Shock,Earth Shock", "unusable spell skipped")
unusable = {}

-- Reminders
imbued = false
next, due = R:Evaluate()
check(names(due) == "Windfury Weapon", "imbue reminder, got " .. names(due))
imbued, combat = true, true
next, due = R:Evaluate()
check(names(due) == "Strength of Earth Totem,Searing Totem,Mana Spring Totem", "totem reminders in combat, got " .. names(due))
totems = { true, true, true, true }
WoWHandheldDB.rotation.totems = true
next, due = R:Evaluate()
check(#due == 0, "no reminders when totems are down")
combat = false

-- Coach
R:ResetStats(); R:Evaluate()
cast("Stormstrike", 8); R:Evaluate()
cast("Earth Shock")
check(R.stats.total == 2 and R.stats.hits == 1 and R.stats.streak == 0, "coach counts hit then miss")
now = now + 30

-- Quick setup on the native bars
local B = NS.Buttons
local plan = B.Native.plan(spec)
local function at(name) for _, p in ipairs(plan) do if p.name == name then return B:TextFor(p) end end end
check(at("Stormstrike") == "RT + A" and at("Earth Shock") == "RT + X" and at("Flame Shock") == "RT + B"
    and at("Frost Shock") == "RT + Y", "main group on RT + face")
check(at("Lightning Bolt") == "LT + A" and at("Strength of Earth Totem") == "Up", "second group and totems")
actions[FIRST + 4 + (24 - 9)] = { "macro", 7 }   -- something already on RT + A
check(B:Find(known["Stormstrike"]) == nil, "unbound before setup")
WoWHandheld_ToggleGuide()
local gf = named.WoWHandheldGuide
check(gf:IsShown() and binds[gf].PAD1 == "WoWHandheldGuideA", "guide opens")
check(gf.body.text:find("Stormstrike"), "setup page lists the plan")
click("WoWHandheldGuideA")
check(gf.body.text:find("spells placed"), "apply reports, got " .. gf.body.text)
now = now + 2
local hit = B:Find(known["Stormstrike"])
check(hit and hit.layer == "RT" and hit.key == "PAD1", "Stormstrike found on RT + A")
check(B:Markup(known["Strength of Earth Totem"], 20):find("Up"), "glyph text fallback")
for _ = 1, 3 do click("WoWHandheldGuideNext"); check(#gf.body.text > 20, "page renders") end
click("WoWHandheldGuideNext")
click("WoWHandheldGuideX")
now = now + 2
check(B:Find(known["Stormstrike"]) == nil, "undo removes our spell")
local kind, id = GetActionInfo(FIRST + 4 + (24 - 9))
check(kind == "macro" and id == 7, "undo restores what was there")
click("WoWHandheldGuideClose"); check(not gf:IsShown() and binds[gf] == nil, "guide closes")

-- HUD
local hud = named.WoWHandheldHUD
hud.scripts.OnUpdate(hud, 0.2)
check(hud:IsShown(), "prompt visible")

-- Options: switch to Restoration
WoWHandheld_ToggleOptions()
local of = named.WoWHandheldOptions
check(of:IsShown() and binds[of].PADDUP == "WoWHandheldOptUp", "options open")
click("WoWHandheldOptDown"); click("WoWHandheldOptRight")
check(WoWHandheldDB.rotation.enabled == false and not hud:IsShown(), "prompt toggles off")
click("WoWHandheldOptRight")
click("WoWHandheldOptDown"); click("WoWHandheldOptRight"); click("WoWHandheldOptRight")
spec, key = NS.Spec:Get()
check(key == "RESTORATION", "spec cycles to Restoration, got " .. tostring(key))
click("WoWHandheldOptClose"); check(not of:IsShown() and binds[of] == nil, "options close")

-- Restoration: heal cheat sheet; quiet prompt in a group
local rows = NS.HUD:LegendRows()
check(rows[1].role == "Big heal" and rows[1].name == "Healing Wave", "healer legend")
check(#R:Evaluate() > 0, "solo healer still gets damage prompts")
grouped = true
check(#R:Evaluate() == 0, "healer prompt is quiet in a group")
combat = true
hud.scripts.OnUpdate(hud, 0.2)
plan = B.Native.plan(spec)
check(at("Healing Wave") == "RT + A" and at("Chain Heal") == "RT + B", "resto main group")

-- Combat closes panels
combat = false; WoWHandheld_ToggleGuide(); fire("PLAYER_REGEN_DISABLED")
check(not gf:IsShown() and binds[gf] == nil, "combat start closes guide")

-- Controller Forever bridge (a stand-in with the handful of functions the bridge calls)
combat, grouped = false, false
WoWHandheldDB.rotation.spec = "ENHANCEMENT"; NS.Spec:Refresh(); spec = NS.Spec:Get()
actions = {}
local cfSlots = { cfcombat = { A = { actionType = "macro", macroText = "/dance", face = "A" } }, none = {} }
local noted, refreshed, lockOn = 0, 0, false
ControllerForever = {
    refuseBindChange = function() return lockOn end,
    Conditional = {
        getFormSlot = function(face, set) return cfSlots[set] and cfSlots[set][face] end,
        getEffectiveSlot = function(face, set)
            local own = cfSlots[set] and cfSlots[set][face]
            return own or cfSlots.none[face]
        end,
        updateFormSlot = function(face, set, changes)
            if lockOn then return nil, "locked" end
            cfSlots[set] = cfSlots[set] or {}; cfSlots[set][face] = changes; return changes
        end,
        clearFormSlot = function(face, set) cfSlots[set][face] = nil end,
    },
    RuleBar = { faceCombatMode = function() return "combat" end, currentForm = function() return "none" end },
    Shoulders = {
        isKeyEnabled = function(key) return key == "LB" end,
        getEffectiveAction = function(key, layer)
            if key == "LB" and layer == "rt" then return { actionType = "spell", spellID = known["Purge"] } end
        end,
    },
    SlotGuard = { noteOwnWrite = function() noted = noted + 1 end },
    Defaults = { refreshAfter = function() refreshed = refreshed + 1 end },
}
local CFB = B.ControllerForever
check(B:Active() == CFB, "Controller Forever backend takes over when present")
plan = CFB.plan(spec)
check(at("Stormstrike") == "A" and at("Earth Shock") == "X" and at("Lightning Bolt") == "RT + A"
    and at("Ghost Wolf") == "LT + A", "CF layout: main on bare faces, got " .. tostring(at("Stormstrike")))
for _, p in ipairs(plan) do check(p.layer ~= "LT+RT", "LT+RT left to CF wheels") end
lockOn = true
check(CFB.apply(plan) == nil, "respects Lock My Binds")
lockOn = false
local placed = CFB.apply(plan)
check(placed == #plan, "all placed, got " .. tostring(placed))
check(cfSlots.cfcombat.A.spellID == known["Stormstrike"] and cfSlots.none.A == nil, "faces go to the combat set")
check(noted == #plan - 4 and refreshed == 1, "slot guard told, CF refreshed once")
now = now + 2
hit = B:Find(known["Stormstrike"])
check(hit and hit.key == "PAD1" and hit.layer == nil, "prompt reads CF face bind")
hit = B:Find(known["Purge"])
check(hit and hit.key == "PADLSHOULDER" and hit.layer == "RT", "prompt reads CF extra button")
hit = B:Find(known["Lightning Bolt"])
check(hit and hit.key == "PAD1" and hit.layer == "RT", "native slots still read with CF")
check(CFB.undo() and cfSlots.cfcombat.A.macroText == "/dance" and cfSlots.cfcombat.X == nil, "undo restores CF faces")
now = now + 2
check(B:Find(known["Lightning Bolt"]) == nil, "undo clears native slots")
WoWHandheld_ToggleGuide(); check(gf.body.text:find("combat set"), "guide explains the combat set"); WoWHandheld_ToggleGuide()
ControllerForever.Conditional.updateFormSlot = nil   -- a CF update renamed something
check(B:Active() == B.Native, "falls back to the game's bars when CF internals change")
ControllerForever = nil

for _, p in ipairs(printed) do check(not p:find("ff5555"), "error printed: " .. p) end
return "all smoke checks passed"
