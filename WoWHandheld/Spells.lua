-- Spell lookup and the few combat reads that stay available to addons on WoW Forever.
-- Health, power, auras and often cooldowns are hidden ("secret") in combat; whether a spell is
-- usable and in range is not, so the helper leans on those and on its own cast timers.
local _, NS = ...
local S = {}
NS.Spells = S

local cache = {}
local function wipeCache() cache = {} end
NS:On("SPELLS_CHANGED", wipeCache)
NS:On("LEARNED_SPELL_IN_SKILL_LINE", wipeCache)
NS:On("PLAYER_TALENT_UPDATE", wipeCache)
NS:On("TRAIT_CONFIG_UPDATED", wipeCache)

function S.IsSecret(v)
    return issecretvalue ~= nil and issecretvalue(v) or false
end

-- Looking a spell up by name only succeeds for spells in the player's own spellbook, and
-- returns the highest rank known - exactly what a preset needs.
local function lookup(name)
    local id
    if C_Spell.GetSpellIDForSpellIdentifier then
        id = C_Spell.GetSpellIDForSpellIdentifier(name)
    else
        local info = C_Spell.GetSpellInfo(name)
        id = info and info.spellID
    end
    if id and C_Spell.IsSpellPassive and C_Spell.IsSpellPassive(id) then return nil end
    return id
end

-- names: one spell name, or a list of alternatives (first one the player knows wins).
-- Returns spellID, name - or nil when none is known.
function S.Find(names)
    if type(names) == "string" then names = { names } end
    for _, name in ipairs(names) do
        local id = cache[name]
        if id == nil then
            local ok, found = pcall(lookup, name)
            id = ok and found or false
            cache[name] = id
        end
        if id then return id, name end
    end
    return nil
end

function S.Icon(id)
    return C_Spell.GetSpellTexture(id) or "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- Own cast log: last successful cast per spell, and per spell on the current target.
local lastCast, lastOnTarget = {}, {}
NS:On("PLAYER_TARGET_CHANGED", function() lastOnTarget = {} end)
S.castListeners = {}
NS:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit ~= "player" or S.IsSecret(spellID) then return end
    local now = GetTime()
    lastCast[spellID], lastOnTarget[spellID] = now, now
    for _, fn in ipairs(S.castListeners) do fn(spellID) end
end)

function S.SinceCast(id) return lastCast[id] and (GetTime() - lastCast[id]) or math.huge end
function S.SinceCastOnTarget(id) return lastOnTarget[id] and (GetTime() - lastOnTarget[id]) or math.huge end

-- Seconds until the spell is off cooldown. Uses the game's answer when it is readable,
-- otherwise the cast log plus the spell's base cooldown.
function S.CooldownLeft(id)
    local info = C_Spell.GetSpellCooldown(id)
    if info and not S.IsSecret(info.startTime) and not S.IsSecret(info.duration) then
        if not info.duration or info.duration == 0 then return 0 end
        return math.max(0, info.startTime + info.duration - GetTime())
    end
    local base = GetSpellBaseCooldown and GetSpellBaseCooldown(id)
    if base and not S.IsSecret(base) and base > 0 then
        return math.max(0, base / 1000 - S.SinceCast(id))
    end
    return 0
end

function S.Usable(id)
    local usable = C_Spell.IsSpellUsable(id)
    return usable and not S.IsSecret(usable)
end

-- false only when the game positively says "out of range".
function S.InRange(id, unit)
    return C_Spell.IsSpellInRange(id, unit or "target") ~= false
end

function S.HostileTarget()
    return UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDead("target")
end

-- true / false when the player's aura can be read, nil when the game hides it (in combat).
function S.HasBuff(name)
    if not (C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName) then return nil end
    if C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret() then return nil end
    local ok, aura = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", name, "HELPFUL")
    if not ok or S.IsSecret(aura) then return nil end
    return aura ~= nil
end

-- true / false / nil (unknown) for a temporary enchant on the main hand.
function S.HasWeaponImbue()
    if not GetWeaponEnchantInfo then return nil end
    local ok, has = pcall(GetWeaponEnchantInfo)
    if not ok or S.IsSecret(has) then return nil end
    return has and true or false
end

-- true / false / nil (unknown) for a live totem in a slot (1 fire, 2 earth, 3 water, 4 air).
function S.HasTotem(slot)
    if not GetTotemInfo then return nil end
    local ok, has = pcall(GetTotemInfo, slot)
    if not ok or S.IsSecret(has) then return nil end
    return has and true or false
end
