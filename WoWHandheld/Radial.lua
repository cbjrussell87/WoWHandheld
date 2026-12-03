-- Radial quick menu. Toggle it, pick with the stick or D-pad, A confirms, B (or any other
-- button) closes. Unavailable in combat because bindings can't change there.
local _, NS = ...
local R = {}
NS.Radial = R
NS:RegisterModule(R)

-- binding = a game binding command the client runs itself (taint-free way to open panels)
-- func    = plain addon Lua
NS.Actions = {
    MAP       = { label = "Map",        icon = "INV_Misc_Map_01",          binding = "TOGGLEWORLDMAP" },
    BAGS      = { label = "Bags",       icon = "INV_Misc_Bag_08",          binding = "OPENALLBAGS" },
    CHARACTER = { label = "Character",  icon = "INV_Chest_Chain_04",       binding = "TOGGLECHARACTER0" },
    SPELLBOOK = { label = "Spellbook",  icon = "INV_Misc_Book_09",         binding = "TOGGLESPELLBOOK" },
    QUESTS    = { label = "Quests",     icon = "INV_Misc_Note_01",         binding = "TOGGLEQUESTLOG" },
    SOCIAL    = { label = "Social",     icon = "INV_Letter_15",            binding = "TOGGLESOCIAL" },
    MENU      = { label = "Game menu",  icon = "INV_Misc_Gear_01",         binding = "TOGGLEGAMEMENU" },
    SORT      = { label = "Sort bags",  icon = "INV_Misc_Bag_10",          func = function() NS.Tweaks.SortBags() end },
    WAYPOINT  = { label = "Mark spot",  icon = "INV_Misc_Flag_02",         func = function() NS.Tweaks.WaypointHere() end },
    CLEARWP   = { label = "Clear mark", icon = "Spell_ChargeNegative",     func = function() NS.Tweaks.ClearWaypoint() end },
    OPTIONS   = { label = "Handheld",   icon = "INV_Misc_Wrench_01",       func = function() WoWHandheld_ToggleOptions() end },
}

local RADIUS, SIZE = 150, 72
local frame, buttons, selected
local navStamp, seenStamp, pendingClose, prevDown, idle = 0, 0, false, nil, 0

local function slots() return NS.db.radial.slots end
local function action(i) return NS.Actions[slots()[i]] end

local function bind()
    local a = action(selected)
    NS:Capture(frame, {
        PADDLEFT = "WoWHandheldRadialPrev", PADDUP = "WoWHandheldRadialPrev",
        PADDRIGHT = "WoWHandheldRadialNext", PADDDOWN = "WoWHandheldRadialNext",
        PAD2 = "WoWHandheldRadialClose",
        PAD1 = (a and a.binding) and { command = a.binding } or "WoWHandheldRadialConfirm",
    })
end

local function select(i)
    if i == selected then return end
    selected = i
    for n, b in ipairs(buttons) do
        b:SetScale(n == i and 1.25 or 1)
        b:SetAlpha(n == i and 1 or 0.7)
    end
    local a = action(i)
    frame.title:SetText(a and a.label or "")
    bind()
end

local function step(d)
    navStamp, idle = navStamp + 1, 0
    local n = #slots()
    select((selected - 1 + d) % n + 1)
end

local function build()
    frame = CreateFrame("Frame", "WoWHandheldRadial", UIParent)
    frame:SetSize(RADIUS * 2 + SIZE * 2, RADIUS * 2 + SIZE * 2)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:Hide()

    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    frame.title:SetPoint("CENTER", 0, 10)
    local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    hint:SetPoint("TOP", frame.title, "BOTTOM", 0, -6)
    hint:SetText("A select   B close")

    buttons = {}
    local n = #slots()
    for i = 1, n do
        local a = action(i)
        local ang = math.rad(90 - (i - 1) * 360 / n)   -- slot 1 on top, clockwise
        local b = CreateFrame("Button", nil, frame)
        b:SetSize(SIZE, SIZE)
        b:SetPoint("CENTER", frame, "CENTER", math.cos(ang) * RADIUS, math.sin(ang) * RADIUS)
        local tex = b:CreateTexture(nil, "ARTWORK")
        tex:SetAllPoints()
        tex:SetTexture("Interface\\Icons\\" .. (a and a.icon or "INV_Misc_QuestionMark"))
        -- Touchscreen: tap selects; addon actions run straight away. Panel actions need A,
        -- because only the client may run a binding command.
        b:SetScript("OnClick", function()
            navStamp, idle = navStamp + 1, 0
            select(i)
            if a and a.func then R:Close(); NS:Try("radial", a.func) end
        end)
        buttons[i] = b
    end

    frame:SetScript("OnUpdate", function(_, dt)
        idle = idle + dt
        if idle > 10 then return R:Close() end
        local st = NS:PadState()
        if not st then return end

        -- Stick aim.
        local s = st.sticks and st.sticks[NS.db.radial.stick]
        if s and s.len and s.len > 0.6 then
            idle = 0
            local deg = math.deg(math.atan2(s.y, s.x))
            local cnt = #buttons
            select(math.floor(((90 - deg) % 360) / (360 / cnt) + 0.5) % cnt + 1)
        end

        -- Any button press we didn't handle ourselves (A running a panel binding included)
        -- closes the radial. One frame of grace lets our own click handlers claim the press.
        if st.buttons then
            local pressed = false
            if prevDown then
                for i, down in pairs(st.buttons) do
                    if down and not prevDown[i] then pressed = true end
                end
            end
            prevDown = prevDown or {}
            for i, down in pairs(st.buttons) do prevDown[i] = down end
            if pendingClose then
                pendingClose = false
                if navStamp == seenStamp then return R:Close() end
            elseif pressed and navStamp == seenStamp then
                pendingClose = true
            end
        end
        seenStamp = navStamp
    end)

    NS:ClickTarget("WoWHandheldRadialPrev", function() step(-1) end)
    NS:ClickTarget("WoWHandheldRadialNext", function() step(1) end)
    NS:ClickTarget("WoWHandheldRadialClose", function() R:Close() end)
    NS:ClickTarget("WoWHandheldRadialConfirm", function()
        local a = action(selected)
        R:Close()
        if a and a.func then a.func() end
    end)
end

function R:Open()
    if InCombatLockdown() then return NS:Print("radial is unavailable in combat.") end
    if not frame then build() end
    navStamp, seenStamp, pendingClose, prevDown, idle = 0, 0, false, nil, 0
    selected = nil
    frame:Show()
    select(1)
end

function R:Close()
    if not (frame and frame:IsShown()) then return end
    frame:Hide()
    if InCombatLockdown() then NS:Release(frame) else ClearOverrideBindings(frame) end
end

function R:Toggle()
    if frame and frame:IsShown() then R:Close() else R:Open() end
end
function WoWHandheld_ToggleRadial() R:Toggle() end

-- Optional direct pad button for the radial (set from the options panel).
local keyOwner = CreateFrame("Frame")
function R:ApplyKey()
    NS:AfterCombat(function()
        ClearOverrideBindings(keyOwner)
        local key = NS.db.radial.key
        if key then SetOverrideBindingClick(keyOwner, false, key, "WoWHandheldRadialToggle") end
    end)
end

function R:OnInit()
    NS:ClickTarget("WoWHandheldRadialToggle", function() R:Toggle() end)
    table.insert(NS.closeOnCombat, function()
        if frame and frame:IsShown() then frame:Hide(); ClearOverrideBindings(frame) end
    end)
    self:ApplyKey()
end
