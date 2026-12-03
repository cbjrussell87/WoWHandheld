-- Controller Forever bridge. When Controller Forever (CF) is installed, A / B / X / Y with no
-- trigger and the extra buttons (LB, RB, sticks, paddles) are CF's own binds; the D-pad and
-- trigger + face buttons are still the game's gamepad slots, which the native backend reads.
--
-- CF has no published API for other addons. This file calls a handful of its internal
-- functions, the same ones its own Easy Setup uses, always through pcall and only after
-- checking they exist. If a CF update renames them, this backend switches itself off and the
-- addon carries on with the game's bars. No CF code is included here.
local _, NS = ...
local B, Native, S = NS.Buttons, NS.Buttons.Native, NS.Spells
local Bridge = { name = "Controller Forever" }
B.ControllerForever = Bridge

local FACE_PAD = { A = "PAD1", B = "PAD2", X = "PAD3", Y = "PAD4" }
local EXTRA_PAD = { LB = "PADLSHOULDER", RB = "PADRSHOULDER", L3 = "PADLSTICK", R3 = "PADRSTICK",
    R4 = "PADPADDLE1", L4 = "PADPADDLE2", R5 = "PADPADDLE3", L5 = "PADPADDLE4" }
local LAYERS = { bare = false, lt = "LT", rt = "RT", ltrt = "LT+RT" }
local COMBAT_SET, NORMAL_SET = "cfcombat", "none"

local function part(name, ...)
    local cf = rawget(_G, "ControllerForever")
    local mod = type(cf) == "table" and cf[name]
    if type(mod) ~= "table" then return nil end
    for i = 1, select("#", ...) do
        if type(mod[(select(i, ...))]) ~= "function" then return nil end
    end
    return mod
end

local function call(fn, ...)
    local ok, a, b = pcall(fn, ...)
    if ok then return a, b end
end

-- Which face-button set the preset belongs in: CF's combat set when the player uses one (so
-- A / B / X / Y keep Jump, Interact and so on outside a fight), otherwise the normal set.
local function faceSet()
    local rb = part("RuleBar", "faceCombatMode")
    local mode = rb and call(rb.faceCombatMode)
    return (mode == "combat" or mode == "target") and COMBAT_SET or NORMAL_SET
end
Bridge.faceSet = faceSet

function Bridge.available()
    return Native.available() and part("Conditional", "getEffectiveSlot", "getFormSlot", "updateFormSlot", "clearFormSlot") ~= nil
end

local function sameSpell(action, spellID, name)
    if type(action) ~= "table" or action.actionType ~= "spell" or action.enabled == false then return false end
    local id = action.spellID
    if not id or S.IsSecret(id) then return false end
    return id == spellID or (name ~= nil and C_Spell.GetSpellName(id) == name)   -- other rank, same spell
end

function Bridge.find(spellID)
    local cond = part("Conditional", "getEffectiveSlot")
    if not cond then return nil end
    local name = C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)
    local rb = part("RuleBar", "currentForm")
    local form = rb and call(rb.currentForm)
    if type(form) ~= "string" then form = NORMAL_SET end

    local sets = { form }
    if faceSet() == COMBAT_SET then table.insert(sets, 1, COMBAT_SET) end
    for _, set in ipairs(sets) do
        for face, pad in pairs(FACE_PAD) do
            if sameSpell(call(cond.getEffectiveSlot, face, set), spellID, name) then return { key = pad } end
        end
    end

    local sh = part("Shoulders", "getEffectiveAction", "isKeyEnabled")
    if sh then
        for key, pad in pairs(EXTRA_PAD) do
            if call(sh.isKeyEnabled, key) then
                for layer, label in pairs(LAYERS) do
                    if sameSpell(call(sh.getEffectiveAction, key, layer, form), spellID, name) then
                        return { layer = label or nil, key = pad }
                    end
                end
            end
        end
    end
    return nil   -- the native backend covers the D-pad and trigger + face slots
end

-- Main four on A / X / B / Y alone (CF binds); the rest on the game's slots. LT+RT is left
-- alone: CF uses those chords for its wheels.
local groups = {
    main    = { "A", "X", "B", "Y" },
    second  = Native.group(2, Native.FACE),      -- RT + face
    totems  = Native.group(0, Native.DPAD),      -- D-pad
    utility = {},                                -- LT + face, RT + D-pad, LT + D-pad
}
for _, g in ipairs({ Native.group(1, Native.FACE), Native.group(2, Native.DPAD), Native.group(1, Native.DPAD) }) do
    for _, s in ipairs(g) do table.insert(groups.utility, s) end
end

Bridge.howTo = {
    "|cffffd200A, X, B, Y|r with no trigger: your four main spells.",
    "Hold |cffffd200RT|r: your second set is on A, X, B, Y.",
    "|cffffd200D-pad|r on its own: totems (or your third set).",
    "Hold |cffffd200LT|r for A, X, B, Y, and RT or LT with the D-pad: utility.",
    "LT+RT together is left to Controller Forever's wheels.",
    "If you use Controller Forever's combat set, the main four only take over in a fight; "
        .. "outside one A, X, B, Y keep what you had (Jump, Interact...).",
}

function Bridge.note()
    if faceSet() == COMBAT_SET then
        return "The main four go into Controller Forever's combat set, so A, X, B, Y keep what they do outside a fight."
    end
    return "|cffff8080A, X, B, Y will change everywhere, including outside combat.|r To keep Jump and Interact "
        .. "there, turn on Controller Forever's combat set for A/B/X/Y first, then come back."
end

function Bridge.plan(spec)
    local plan, used = {}, {}
    for _, groupName in ipairs({ "main", "second", "totems", "utility" }) do
        local spots, at = groups[groupName], 1
        for _, names in ipairs(spec.bar[groupName] or {}) do
            local id, name = S.Find(names)
            if id and not used[id] and spots[at] then
                used[id] = true
                local spot = spots[at]
                local item = { id = id, name = name, group = groupName }
                if type(spot) == "string" then
                    item.face, item.key = spot, FACE_PAD[spot]
                else
                    local hit = Native.describe(spot)
                    item.slot, item.layer, item.key = spot, hit.layer, hit.key
                end
                plan[#plan + 1] = item
                at = at + 1
            end
        end
    end
    return plan
end

local function noteWrite(storage)
    local guard = part("SlotGuard", "noteOwnWrite")
    if guard then call(guard.noteOwnWrite, storage) end
end

local function refresh()
    local defaults = part("Defaults", "refreshAfter")
    if defaults then call(defaults.refreshAfter) end
    B:Invalidate()
end

local function locked()
    local cf = rawget(_G, "ControllerForever")
    return type(cf) == "table" and type(cf.refuseBindChange) == "function" and call(cf.refuseBindChange, true) and true or false
end

local KEEP = { "actionType", "spellID", "macroText", "macroName", "macroIcon", "macroID" }

function Bridge.apply(plan)
    if InCombatLockdown() then return nil, "you are in combat" end
    if locked() then return nil, "Controller Forever's Lock My Binds is on" end
    local cond = part("Conditional", "getFormSlot", "updateFormSlot")
    if not cond then return nil, "this Controller Forever version isn't supported" end

    local set, faces, native, placed = faceSet(), {}, {}, 0
    for _, item in ipairs(plan) do
        if item.face then
            local old, copy = call(cond.getFormSlot, item.face, set), false
            if type(old) == "table" and old.actionType then
                copy = {}
                for _, k in ipairs(KEEP) do copy[k] = old[k] end
            end
            if call(cond.updateFormSlot, item.face, set, { actionType = "spell", spellID = item.id }) then
                faces[item.face] = copy
                placed = placed + 1
            end
        else
            native[#native + 1] = item
        end
    end
    local backup, count = Native.place(native, noteWrite)
    NS.db.cfBackup = { set = set, faces = faces, native = backup }
    refresh()
    return placed + count
end

function Bridge.undo()
    local saved = NS.db.cfBackup
    local cond = part("Conditional", "updateFormSlot", "clearFormSlot")
    if not saved or not cond or InCombatLockdown() or locked() then return false end
    for face, old in pairs(saved.faces) do
        if old then call(cond.updateFormSlot, face, saved.set, old) else call(cond.clearFormSlot, face, saved.set) end
    end
    Native.restore(saved.native, noteWrite)
    NS.db.cfBackup = nil
    refresh()
    return true
end

table.insert(B.backends, 1, Bridge)
