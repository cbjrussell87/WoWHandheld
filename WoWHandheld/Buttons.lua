-- Where does a spell live on the controller, and how to draw that button.
-- Backends answer in order; the first one that knows the spell wins.
--   find(spellID)  -> { layer = nil | "LT" | "RT" | "LT+RT", key = "PAD1" } or nil
--   plan(spec)     -> list of { id, name, layer, key, ... } for the quick setup
--   apply(plan)    -> number placed, or nil + reason
--   undo()         -> true when something was restored
local _, NS = ...
local B = { backends = {} }
NS.Buttons = B

local TEXT = {
    PAD1 = "A", PAD2 = "B", PAD3 = "X", PAD4 = "Y",
    PADDUP = "Up", PADDDOWN = "Down", PADDLEFT = "Left", PADDRIGHT = "Right",
    PADLTRIGGER = "LT", PADRTRIGGER = "RT", PADLSHOULDER = "LB", PADRSHOULDER = "RB",
    PADLSTICK = "L3", PADRSTICK = "R3", PADPADDLE1 = "R4", PADPADDLE2 = "L4", PADPADDLE3 = "R5", PADPADDLE4 = "L5",
}
local LAYER_KEYS = { LT = { "PADLTRIGGER" }, RT = { "PADRTRIGGER" }, ["LT+RT"] = { "PADLTRIGGER", "PADRTRIGGER" },
    LB = { "PADLSHOULDER" }, RB = { "PADRSHOULDER" } }

-- The game's own art for the connected controller (Xbox / PlayStation / Switch), else text.
local function glyph(key, size)
    local util = InputIconTextureSetUtility
    if util and util.GetNormalActiveInputIconButtonTexture and CreateAtlasMarkup then
        local ok, atlas = pcall(util.GetNormalActiveInputIconButtonTexture, key)
        if ok and atlas then return CreateAtlasMarkup(atlas, size, size) end
    end
    return "|cffffd200" .. (TEXT[key] or key) .. "|r"
end

function B:MarkupFor(hit, size)
    size = size or 20
    local parts = {}
    for _, key in ipairs(LAYER_KEYS[hit.layer or ""] or {}) do parts[#parts + 1] = glyph(key, size) end
    parts[#parts + 1] = glyph(hit.key, size)
    return table.concat(parts, " ")
end

function B:TextFor(hit)
    return (hit.layer and (hit.layer .. " + ") or "") .. (TEXT[hit.key] or hit.key)
end

local cache, cacheAt = {}, 0
function B:Invalidate() cache = {} end
for _, ev in ipairs({ "ACTIONBAR_SLOT_CHANGED", "UPDATE_BINDINGS", "ACTIONBAR_PAGE_CHANGED", "SPELLS_CHANGED" }) do
    NS:On(ev, function() cache = {} end)
end

function B:Find(spellID)
    local now = GetTime()
    if now - cacheAt > 1 then cache, cacheAt = {}, now end
    local hit = cache[spellID]
    if hit == nil then
        hit = false
        for _, backend in ipairs(self.backends) do
            local ok, found = pcall(backend.find, spellID)
            if ok and found then hit = found break end
        end
        cache[spellID] = hit
    end
    return hit or nil
end

function B:Markup(spellID, size)
    local hit = self:Find(spellID)
    return hit and self:MarkupFor(hit, size) or nil
end

-- The backend the quick setup writes to: the first one that is available.
function B:Active()
    for _, backend in ipairs(self.backends) do
        if backend.available() then return backend end
    end
end

---------------------------------------------------------------------------------------------
-- Backend: the game's own gamepad action bars.
-- A page has four bars of eight buttons; the bar is chosen by the triggers you hold:
--   slots 1-8 none, 9-16 LT, 17-24 RT, 25-32 LT+RT. Inside a bar: D-pad left/up/right/down,
--   then X / Y / B / A. Slots 5-8 (face buttons, no trigger) are the game's own
--   Interact / Inspect / Back / Jump and can't hold spells.
---------------------------------------------------------------------------------------------
local Native = { name = "the game's gamepad bars" }
B.Native = Native

local BAR_KEYS = { "PADDLEFT", "PADDUP", "PADDRIGHT", "PADDDOWN", "PAD3", "PAD4", "PAD2", "PAD1" }
local BAR_LAYER = { [0] = false, "LT", "RT", "LT+RT" }
local PER_PAGE, PAGES = 28, 3

function Native.available()
    return C_GamepadUI ~= nil and C_GamepadUI.GetFirstGamepadActionStorageSlotIndex ~= nil
        and C_InputInterfaceStyle ~= nil and Enum.InputDeviceInterfaceType ~= nil
        and C_InputInterfaceStyle.GetCurrentStyle() == Enum.InputDeviceInterfaceType.Gamepad
end

local function currentPage()
    local bar = GamepadMainActionBarFrame
    local unit = bar and bar.PageUnit
    if unit and unit.GetCurrentPage then
        local ok, page = pcall(unit.GetCurrentPage, unit)
        if ok and type(page) == "number" and page >= 1 and page <= PAGES then return page end
    end
    return 1
end

-- page-unit slot (1-32) <-> storage slot the action API uses
local function storageFor(page, s)
    if s >= 5 and s <= 8 then return nil end
    local first = C_GamepadUI.GetFirstGamepadActionStorageSlotIndex()
    return first + PER_PAGE * (page - 1) + (s <= 4 and s - 1 or s - 5)
end
local function slotFor(storage)
    local idx = storage - C_GamepadUI.GetFirstGamepadActionStorageSlotIndex()
    if idx < 0 or idx >= PER_PAGE * PAGES then return nil end
    local r = idx % PER_PAGE
    return math.floor(idx / PER_PAGE) + 1, (r < 4 and r + 1 or r + 5)
end
local function describe(s)
    return { layer = BAR_LAYER[math.floor((s - 1) / 8)] or nil, key = BAR_KEYS[(s - 1) % 8 + 1] }
end
Native.storageFor, Native.slotFor = storageFor, slotFor

function Native.find(spellID)
    if not Native.available() then return nil end
    local slots = C_ActionBar.FindSpellActionButtons(spellID)
    if not slots then return nil end
    local page, other = currentPage(), nil
    for _, storage in ipairs(slots) do
        local p, s = slotFor(storage)
        if p == page then return describe(s) end
        if p then other = other or describe(s) end
    end
    return other
end

-- Button groups, easiest reach first. Face order A, X, B, Y; D-pad order up, right, down, left.
local FACE, DPAD = { 8, 5, 7, 6 }, { 2, 3, 4, 1 }
local function group(barIndex, positions)
    local out = {}
    for i, pos in ipairs(positions) do out[i] = barIndex * 8 + pos end
    return out
end
Native.groups = {
    main    = group(2, FACE),                 -- RT + face
    second  = group(1, FACE),                 -- LT + face
    totems  = group(0, DPAD),                 -- D-pad
    utility = {},                             -- RT + D-pad, LT + D-pad, LT+RT + face, LT+RT + D-pad
}
for _, g in ipairs({ group(2, DPAD), group(1, DPAD), group(3, FACE), group(3, DPAD) }) do
    for _, s in ipairs(g) do table.insert(Native.groups.utility, s) end
end
Native.howTo = {
    "Hold |cffffd200RT|r: your four main spells are on A, X, B, Y.",
    "Hold |cffffd200LT|r: your second set is on A, X, B, Y.",
    "|cffffd200D-pad|r on its own: totems (or your third set).",
    "RT or LT with the D-pad, and LT+RT together: utility.",
    "A, X, B, Y with no trigger stay as the game's Jump, Interact, Back and Inspect.",
}

function Native.plan(spec)
    local plan, used = {}, {}
    for _, groupName in ipairs({ "main", "second", "totems", "utility" }) do
        local slots, at = Native.groups[groupName], 1
        for _, names in ipairs(spec.bar[groupName] or {}) do
            local id, name = NS.Spells.Find(names)
            if id and not used[id] and slots[at] then
                used[id] = true
                local hit = describe(slots[at])
                plan[#plan + 1] = { id = id, name = name, slot = slots[at], layer = hit.layer, key = hit.key, group = groupName }
                at = at + 1
            end
        end
    end
    return plan
end

local function pickup(kind, id)
    if kind == "spell" then C_Spell.PickupSpell(id)
    elseif kind == "item" then C_Item.PickupItem(id)
    elseif kind == "macro" then PickupMacro(id)
    else return false end
    return true
end

-- Put spells into storage slots; returns what was there before, and how many were placed.
-- note(storage) is called before each write (Controller Forever's slot guard wants to know).
function Native.place(items, note)
    local page, backup, placed = currentPage(), {}, 0
    for _, item in ipairs(items) do
        local storage = storageFor(page, item.slot)
        if storage then
            local kind, id = GetActionInfo(storage)
            backup[#backup + 1] = { storage = storage, kind = kind, id = id }
            if note then note(storage) end
            ClearCursor()
            C_Spell.PickupSpell(item.id)
            PlaceAction(storage)
            ClearCursor()
            placed = placed + 1
        end
    end
    return backup, placed
end

function Native.restore(backup, note)
    for _, old in ipairs(backup) do
        if note then note(old.storage) end
        ClearCursor()
        if old.kind and pickup(old.kind, old.id) then
            PlaceAction(old.storage)
        else
            PickupAction(old.storage)   -- slot was empty before: lift our spell out
        end
        ClearCursor()
    end
end

function Native.apply(plan)
    if InCombatLockdown() then return nil, "you are in combat" end
    local backup, placed = Native.place(plan)
    NS.db.nativeBackup = backup
    B:Invalidate()
    return placed
end

function Native.undo()
    local backup = NS.db.nativeBackup
    if not backup or InCombatLockdown() then return false end
    Native.restore(backup)
    NS.db.nativeBackup = nil
    B:Invalidate()
    return true
end

Native.group, Native.describe, Native.FACE, Native.DPAD = group, describe, FACE, DPAD
table.insert(B.backends, Native)
