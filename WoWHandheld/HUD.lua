-- On-screen prompt: the next spell with the controller button that casts it, two "then"
-- icons, upkeep reminders, the coach line, a threat bar and an optional button legend.
local _, NS = ...
local S = NS.Spells
local H = {}
NS.HUD = H
NS:RegisterModule(H)

local root, main, thens, reminders, coach, threat, legend
local MAX_REMINDERS, MAX_LEGEND = 4, 12

local function slot(parent, size, fontObject)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetAllPoints()
    f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    f.key = f:CreateFontString(nil, "OVERLAY", fontObject)
    f.key:SetPoint("TOP", f, "BOTTOM", 0, -2)
    return f
end

local function fill(f, item, glyphSize)
    if not item then f:Hide() return end
    f.icon:SetTexture(S.Icon(item.id))
    f.key:SetText(NS.Buttons:Markup(item.id, glyphSize) or "|cffff8080unbound|r")
    f:Show()
end

local function build()
    root = CreateFrame("Frame", "WoWHandheldHUD", UIParent)
    root:SetSize(260, 120)
    root:SetFrameStrata("MEDIUM")

    main = slot(root, 64, "GameFontNormalLarge")
    main:SetPoint("CENTER", root, "CENTER", -40, 0)
    main.name = main:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    main.name:SetPoint("BOTTOM", main, "TOP", 0, 4)

    thens = {}
    for i = 1, 2 do
        thens[i] = slot(root, 36, "GameFontHighlightSmall")
        thens[i]:SetPoint("LEFT", i == 1 and main or thens[i - 1], "RIGHT", 14, 0)
        thens[i]:SetAlpha(0.75)
    end

    reminders = {}
    for i = 1, MAX_REMINDERS do
        local r = slot(root, 30, "GameFontHighlightSmall")
        r:SetPoint("RIGHT", i == 1 and main or reminders[i - 1], "LEFT", -12, 0)
        r.mark = r:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        r.mark:SetPoint("TOPRIGHT", 4, 6)
        r.mark:SetText("|cffffd200!|r")
        reminders[i] = r
    end

    coach = root:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    coach:SetPoint("TOP", main, "BOTTOM", 0, -26)

    -- Threat: the game may hide the number in some content, but a status bar can still show it.
    threat = CreateFrame("StatusBar", nil, root)
    threat:SetSize(140, 8)
    threat:SetPoint("TOP", coach, "BOTTOM", 0, -4)
    threat:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    threat:SetMinMaxValues(0, 100)
    local bg = threat:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(); bg:SetColorTexture(0, 0, 0, 0.5)
    threat.label = threat:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    threat.label:SetPoint("LEFT", threat, "RIGHT", 4, 0)
    threat.label:SetText("threat")
    threat:Hide()

    legend = CreateFrame("Frame", "WoWHandheldLegend", UIParent)
    legend:SetSize(260, 20)
    legend:SetPoint("RIGHT", UIParent, "RIGHT", -24, 0)
    legend.lines = {}
    for i = 1, MAX_LEGEND do
        local line = legend:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        line:SetPoint("TOPRIGHT", legend, "TOPRIGHT", 0, -(i - 1) * 22)
        line:SetJustifyH("RIGHT")
        legend.lines[i] = line
    end
    legend:Hide()

    local acc = 0
    root:SetScript("OnUpdate", function(_, dt)
        acc = acc + dt
        if acc >= 0.1 then acc = 0; NS:Try("hud", H.Update, H) end
    end)
    H:Place()
end

function H:Place()
    if not root then return end
    local db = NS.db.rotation
    root:ClearAllPoints()
    root:SetPoint("CENTER", UIParent, "CENTER", db.x, db.y)
    root:SetScale(db.scale)
end

local function updateThreat()
    if not (NS.db.threat.enabled and UnitAffectingCombat("player") and S.HostileTarget()
        and IsInGroup and IsInGroup() and UnitDetailedThreatSituation) then
        threat:Hide()
        return
    end
    local _, status, pct = UnitDetailedThreatSituation("player", "target")
    if pct == nil then threat:Hide() return end
    threat:SetValue(pct)   -- accepts hidden values
    local r, g, b = 0.6, 0.6, 0.6
    if status ~= nil and not S.IsSecret(status) and GetThreatStatusColor then
        r, g, b = GetThreatStatusColor(status)
    end
    threat:SetStatusBarColor(r, g, b)
    threat:Show()
end

-- Legend rows: a healer's cheat sheet, otherwise the priority list.
function H:LegendRows()
    local spec = NS.Spec:Get()
    local rows = {}
    if not spec then return rows end
    for _, entry in ipairs(spec.heals or spec.attacks or {}) do
        local id, name = S.Find(entry.spell)
        if id then rows[#rows + 1] = { id = id, name = name, role = entry.role, tip = entry.tip } end
    end
    return rows
end

local function updateLegend()
    local spec = NS.Spec:Get()
    local want = spec and (NS.db.rotation.legend or (spec.healer and IsInGroup and IsInGroup()))
    if not want then legend:Hide() return end
    local rows = H:LegendRows()
    for i, line in ipairs(legend.lines) do
        local row = rows[i]
        if row then
            line:SetText(("%s  %s"):format(row.role or row.name, NS.Buttons:Markup(row.id, 20) or "|cffff8080unbound|r"))
        else
            line:SetText("")
        end
    end
    legend:Show()
end

function H:Update()
    local db = NS.db.rotation
    local next, due = NS.Rotation:Evaluate()

    fill(main, next[1], 26)
    main.name:SetText(next[1] and next[1].name or "")
    fill(thens[1], next[2], 16)
    fill(thens[2], next[3], 16)
    for i, r in ipairs(reminders) do fill(r, due[i], 14) end

    local st = NS.Rotation.stats
    if db.coach and st.total > 0 and next[1] then
        coach:SetFormattedText("streak %d   %d%% on prompt", st.streak, st.hits / st.total * 100)
    else
        coach:SetText("")
    end
    updateThreat()
    updateLegend()
end

function H:Refresh()
    if not root then return end
    root:SetShown(NS.db.rotation.enabled and NS.Spec:Get() ~= nil)
    if not root:IsShown() then legend:Hide() end
    self:Place()
end

function NS:OnSpecChanged() H:Refresh() end

function H:OnInit()
    build()
    self:Refresh()
end
