-- Works out what to press next from the active spec's priority list, plus upkeep reminders.
-- It is a suggestion built from what the game lets addons see, not a simulation.
local _, NS = ...
local S = NS.Spells
local R = { stats = { hits = 0, total = 0, streak = 0, best = 0 } }
NS.Rotation = R
NS:RegisterModule(R)

local GCD_SLACK = 1.6   -- a spell this close to ready still counts as "next"

-- Spells that share a cooldown (the shocks): when the game hides cooldowns, casting one
-- starts the timer for all of them.
local function sharedSince(spec, entry, id)
    local since = S.SinceCast(id)
    if not entry.shared then return since end
    for _, other in ipairs(spec.attacks) do
        if other.shared == entry.shared then
            local oid = S.Find(other.spell)
            if oid then since = math.min(since, S.SinceCast(oid)) end
        end
    end
    return since
end

local function ready(spec, entry, id, ctx)
    if entry.ranged then
        if ctx.meleeKnown then
            if not ctx.outOfMelee then return false end
        elseif ctx.inCombat then
            return false
        end
    end
    if not S.Usable(id) or not S.InRange(id) then return false end
    if S.CooldownLeft(id) > GCD_SLACK then return false end
    if entry.shared and sharedSince(spec, entry, id) < (entry.sharedCD or 6) - GCD_SLACK then return false end
    if entry.every and S.SinceCastOnTarget(id) < entry.every then return false end
    return true
end

local function reminderDue(entry, id, name, ctx)
    if entry.kind == "imbue" then
        return S.HasWeaponImbue() == false
    elseif entry.kind == "buff" then
        local has = S.HasBuff(name)
        if has ~= nil then return not has end
        -- Hidden in combat: fall back to "we cast it, and that was long ago".
        local since = S.SinceCast(id)
        return since ~= math.huge and since > (entry.every or 600)
    elseif entry.kind == "totem" then
        return NS.db.rotation.totems and ctx.inCombat and ctx.hostile and S.HasTotem(entry.slot) == false
    end
    return false
end

-- Returns next (up to 3 { id, name, entry }) and reminders (same shape).
function R:Evaluate()
    local next, reminders = {}, {}
    local spec = NS.Spec:Get()
    if not spec or UnitIsDeadOrGhost("player") then return next, reminders end

    local ctx = { inCombat = UnitAffectingCombat("player"), hostile = S.HostileTarget() }
    local meleeID = spec.melee and S.Find(spec.melee)
    ctx.meleeKnown = meleeID ~= nil
    ctx.outOfMelee = meleeID ~= nil and not S.InRange(meleeID)

    local quietHealer = spec.healer and IsInGroup and IsInGroup()
    if ctx.hostile and not quietHealer then
        for _, entry in ipairs(spec.attacks or {}) do
            local id, name = S.Find(entry.spell)
            if id and ready(spec, entry, id, ctx) then
                next[#next + 1] = { id = id, name = name, entry = entry }
                if #next == 3 then break end
            end
        end
    end

    if NS.db.rotation.reminders and not (IsMounted and IsMounted()) then
        for _, entry in ipairs(spec.reminders or {}) do
            local id, name = S.Find(entry.spell)
            if id and reminderDue(entry, id, name, ctx) then
                reminders[#reminders + 1] = { id = id, name = name, entry = entry }
            end
        end
    end

    self.current = next[1] and next[1].id or nil
    return next, reminders
end

-- Coach: did the cast match what the prompt was showing?
local function onCast(spellID)
    local spec = NS.Spec:Get()
    if not (spec and R.current and NS.db.rotation.coach) then return end
    local inList = false
    for _, entry in ipairs(spec.attacks or {}) do
        if S.Find(entry.spell) == spellID then inList = true break end
    end
    if not inList then return end
    local st = R.stats
    st.total = st.total + 1
    if spellID == R.current then
        st.hits, st.streak = st.hits + 1, st.streak + 1
        st.best = math.max(st.best, st.streak)
    else
        st.streak = 0
    end
end

function R:ResetStats()
    self.stats = { hits = 0, total = 0, streak = 0, best = 0 }
end

function R:OnInit()
    table.insert(S.castListeners, onCast)
end
