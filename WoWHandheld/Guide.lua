-- Class guide: quick setup (one tap puts the preset on your buttons), the priority list in
-- plain words, how the layers work, and practice stats. Drawn by the addon itself.
-- D-pad left/right: page.  A: page action.  X: second action.  B: close.
local _, NS = ...
local S = NS.Spells
local G = {}
NS.Guide = G
NS:RegisterModule(G)

local frame, page, status = nil, 1, nil
local W, H = 640, 560

local function glyphLine(item)
    return ("%s   %s"):format(NS.Buttons:MarkupFor(item, 22), item.name)
end

local pages = {
    {
        title = function(spec) return "Quick setup: " .. spec.label end,
        body = function(spec)
            local backend = NS.Buttons:Active()
            if not backend then
                return "Turn on the Gamepad UI first (Options > Gameplay > Controller), then come back here."
            end
            local lines = { "This puts your " .. spec.label .. " spells on these buttons, using " .. backend.name .. ".",
                "Anything already on those buttons is saved so you can undo it." }
            if backend.note then lines[#lines + 1] = backend.note() end
            lines[#lines + 1] = ""
            local plan = backend.plan(spec)
            if #plan == 0 then lines[#lines + 1] = "No known spells from this preset yet." end
            for _, item in ipairs(plan) do lines[#lines + 1] = glyphLine(item) end
            return table.concat(lines, "\n")
        end,
        hint = "A: apply    X: undo last apply",
        a = function(spec)
            local backend = NS.Buttons:Active()
            if not backend then return end
            local placed, why = backend.apply(backend.plan(spec))
            status = placed and (placed .. " spells placed.") or ("Couldn't apply: " .. tostring(why) .. ".")
        end,
        x = function()
            local backend = NS.Buttons:Active()
            status = (backend and backend.undo()) and "Previous buttons restored." or "Nothing to undo."
        end,
    },
    {
        title = function(spec) return spec.healer and "Your heals" or "What to press, in order" end,
        body = function(spec)
            local lines = {}
            if spec.healer then
                lines[#lines + 1] = "Pick the heal that fits; the legend on the right shows these while you're in a group.\n"
                for _, e in ipairs(spec.heals or {}) do
                    local id, name = S.Find(e.spell)
                    if id then
                        lines[#lines + 1] = ("|cffffd200%s|r  %s  %s"):format(e.role, name, NS.Buttons:Markup(id, 20) or "")
                        if e.tip then lines[#lines + 1] = "    |cffb0b0b0" .. e.tip .. "|r" end
                    end
                end
            else
                lines[#lines + 1] = "Press the highest one on this list that is ready. The prompt on screen does this for you.\n"
                local n = 0
                for _, e in ipairs(spec.attacks or {}) do
                    local id, name = S.Find(e.spell)
                    if id then
                        n = n + 1
                        lines[#lines + 1] = ("%d.  %s  %s"):format(n, name, NS.Buttons:Markup(id, 20) or "|cffff8080unbound|r")
                        if e.tip then lines[#lines + 1] = "    |cffb0b0b0" .. e.tip .. "|r" end
                    end
                end
            end
            local keep = {}
            for _, e in ipairs(spec.reminders or {}) do
                local _, name = S.Find(e.spell)
                if name then keep[#keep + 1] = name end
            end
            if #keep > 0 then
                lines[#lines + 1] = "\n|cffffd200Keep up:|r " .. table.concat(keep, ", ")
                lines[#lines + 1] = "    |cffb0b0b0A small icon with ! appears next to the prompt when one is missing.|r"
            end
            return table.concat(lines, "\n")
        end,
    },
    {
        title = function() return "How the buttons are laid out" end,
        body = function()
            local backend = NS.Buttons:Active()
            if not backend then return "Turn on the Gamepad UI to see this page." end
            return table.concat(backend.howTo, "\n\n")
        end,
    },
    {
        title = function() return "Practice" end,
        body = function(spec)
            local st = NS.Rotation.stats
            local lines = {
                "Find a training dummy or an easy enemy and follow the big icon: it shows the next spell and the button for it.",
                "The two smaller icons are what comes after.",
                "",
                "The coach counts how often your press matched the prompt.",
                "",
                ("This session: |cffffd200%d|r of %d on prompt, best streak |cffffd200%d|r."):format(st.hits, st.total, st.best),
            }
            if spec.healer then
                table.insert(lines, 1, "As a healer there is no fixed order. Practise finding each heal without looking, using the legend.\n")
            end
            return table.concat(lines, "\n")
        end,
        hint = "X: reset practice stats",
        x = function() NS.Rotation:ResetStats(); status = "Stats reset." end,
    },
}

local function render()
    local spec = NS.Spec:Get()
    if not spec then
        frame.title:SetText("WoW Handheld")
        frame.body:SetText("No preset for this class yet.")
        frame.hint:SetText("B: close")
        return
    end
    local p = pages[page]
    frame.title:SetText(p.title(spec))
    frame.body:SetText(p.body(spec) .. (status and ("\n\n|cff40ff40" .. status .. "|r") or ""))
    frame.hint:SetText(("%s    D-pad: page %d / %d    B: close"):format(p.hint or "", page, #pages))
end

local function act(which)
    local spec = NS.Spec:Get()
    local fn = spec and pages[page][which]
    if fn then fn(spec) end
    render()
end

local function turn(d)
    page, status = (page - 1 + d) % #pages + 1, nil
    render()
end

local function build()
    frame = CreateFrame("Frame", "WoWHandheldGuide", UIParent)
    frame:SetSize(W, H)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:EnableMouse(true)
    frame:Hide()
    local bg = frame:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(); bg:SetColorTexture(0.05, 0.05, 0.07, 0.94)
    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    frame.title:SetPoint("TOP", 0, -16)
    frame.body = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    frame.body:SetPoint("TOPLEFT", 28, -60)
    frame.body:SetWidth(W - 56)
    frame.body:SetJustifyH("LEFT")
    frame.body:SetJustifyV("TOP")
    frame.body:SetSpacing(4)
    frame.hint = frame:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    frame.hint:SetPoint("BOTTOM", 0, 14)

    NS:ClickTarget("WoWHandheldGuidePrev", function() turn(-1) end)
    NS:ClickTarget("WoWHandheldGuideNext", function() turn(1) end)
    NS:ClickTarget("WoWHandheldGuideA", function() act("a") end)
    NS:ClickTarget("WoWHandheldGuideX", function() act("x") end)
    NS:ClickTarget("WoWHandheldGuideClose", function() G:Close() end)
end

function G:Open(startPage)
    if InCombatLockdown() then return NS:Print("the guide opens out of combat.") end
    if not frame then build() end
    page, status = startPage or 1, nil
    frame:Show()
    render()
    NS:Capture(frame, {
        PADDLEFT = "WoWHandheldGuidePrev", PADDRIGHT = "WoWHandheldGuideNext",
        PADLSHOULDER = "WoWHandheldGuidePrev", PADRSHOULDER = "WoWHandheldGuideNext",
        PAD1 = "WoWHandheldGuideA", PAD3 = "WoWHandheldGuideX", PAD2 = "WoWHandheldGuideClose",
    })
end

function G:Close()
    if not (frame and frame:IsShown()) then return end
    frame:Hide()
    if InCombatLockdown() then NS:Release(frame) else ClearOverrideBindings(frame) end
end

function WoWHandheld_ToggleGuide()
    if frame and frame:IsShown() then G:Close() else G:Open() end
end

function G:OnInit()
    table.insert(NS.closeOnCombat, function()
        if frame and frame:IsShown() then frame:Hide(); ClearOverrideBindings(frame) end
    end)
end
