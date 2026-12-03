-- Options panel drawn entirely by the addon (the Blizzard Settings panel is avoided on purpose).
-- D-pad up/down: move, left/right: change, A: toggle/activate, B: close. Touch works too.
local _, NS = ...
local O = {}
NS:RegisterModule(O)

local frame, rows, lines, sel = nil, nil, {}, 1

local function apply()
    NS.Tweaks:Apply()
    NS.HUD:Refresh()
end

local function bool(label, tbl, key)
    return { label = label,
        text = function() return NS.db[tbl][key] and "|cff40ff40On|r" or "|cffff6060Off|r" end,
        change = function() NS.db[tbl][key] = not NS.db[tbl][key]; apply() end }
end
local function range(label, tbl, key, lo, hi, stepSize, fmt)
    return { label = label,
        text = function() return (fmt or "%.2f"):format(NS.db[tbl][key]) end,
        change = function(dir)
            local v = NS.db[tbl][key] + stepSize * dir
            NS.db[tbl][key] = math.max(lo, math.min(hi, math.floor(v / stepSize + 0.5) * stepSize))
            apply()
        end }
end

local function buildRows()
    rows = {
        { label = "Class guide and quick setup",
          text = function() return "|cffffd200open|r" end,
          change = function() O:Close(); NS.Guide:Open() end },
        bool("Rotation prompt", "rotation", "enabled"),
        { label = "Spec",
          text = function()
              local spec = NS.Spec:Get()
              local label = spec and spec.label or "none"
              return NS.db.rotation.spec == "AUTO" and ("Auto (" .. label .. ")") or label
          end,
          change = function(dir) NS.Spec:Cycle(dir) end },
        bool("Upkeep reminders", "rotation", "reminders"),
        bool("Totem reminders", "rotation", "totems"),
        bool("Practice coach", "rotation", "coach"),
        bool("Always show button legend", "rotation", "legend"),
        bool("Threat bar in groups", "threat", "enabled"),
        range("Prompt size", "rotation", "scale", 0.6, 2, 0.1, "%.1f"),
        range("Prompt left / right", "rotation", "x", -800, 800, 20, "%d"),
        range("Prompt down / up", "rotation", "y", -500, 500, 20, "%d"),
        bool("Override UI scale", "scale", "enabled"),
        range("UI scale", "scale", "ui", 0.7, 1.5, 0.05),
        range("Chat font size", "scale", "chatFont", 10, 26, 1, "%d"),
        range("Tooltip scale", "scale", "tooltip", 1, 1.8, 0.05),
        range("Map scroll speed", "map", "scroll", 0.25, 3, 0.25, "x%.2f"),
        range("Map zoom speed", "map", "zoom", 0.25, 3, 0.25, "x%.2f"),
    }
end

local function refresh()
    for i, line in ipairs(lines) do
        line.value:SetText(rows[i].text())
        line.bg:SetShown(i == sel)
    end
end

local function move(d) sel = (sel - 1 + d) % #rows + 1; refresh() end
local function change(d) rows[sel].change(d); refresh() end

local function build()
    buildRows()
    local ROW, W = 30, 560
    frame = CreateFrame("Frame", "WoWHandheldOptions", UIParent)
    frame:SetSize(W, #rows * ROW + 100)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:EnableMouse(true)
    frame:Hide()
    local bg = frame:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(); bg:SetColorTexture(0.05, 0.05, 0.07, 0.94)

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    title:SetPoint("TOP", 0, -16); title:SetText("WoW Handheld")
    local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    hint:SetPoint("BOTTOM", 0, 14)
    hint:SetText("D-pad: move / change    A: toggle    B: close")

    for i, row in ipairs(rows) do
        local line = CreateFrame("Button", nil, frame)
        line:SetSize(W - 40, ROW - 4)
        line:SetPoint("TOP", 0, -52 - (i - 1) * ROW)
        line:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        line.bg = line:CreateTexture(nil, "BACKGROUND")
        line.bg:SetAllPoints(); line.bg:SetColorTexture(0.2, 0.5, 0.9, 0.35)
        local label = line:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        label:SetPoint("LEFT", 12, 0); label:SetText(row.label)
        line.value = line:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        line.value:SetPoint("RIGHT", -12, 0)
        -- Touch / mouse: left tap = toggle or increase, right click = decrease.
        line:SetScript("OnClick", function(_, btn)
            sel = i; change(btn == "RightButton" and -1 or 1)
        end)
        lines[i] = line
    end

    NS:ClickTarget("WoWHandheldOptUp", function() move(-1) end)
    NS:ClickTarget("WoWHandheldOptDown", function() move(1) end)
    NS:ClickTarget("WoWHandheldOptLeft", function() change(-1) end)
    NS:ClickTarget("WoWHandheldOptRight", function() change(1) end)
    NS:ClickTarget("WoWHandheldOptClose", function() O:Close() end)
end

function O:Open()
    if not frame then build() end
    frame:Show()
    refresh()
    -- In combat the panel still opens for touch use; pad navigation needs bindings.
    NS:Capture(frame, {
        PADDUP = "WoWHandheldOptUp", PADDDOWN = "WoWHandheldOptDown",
        PADDLEFT = "WoWHandheldOptLeft", PADDRIGHT = "WoWHandheldOptRight",
        PAD1 = "WoWHandheldOptRight", PAD2 = "WoWHandheldOptClose",
    })
end

function O:Close()
    if not (frame and frame:IsShown()) then return end
    frame:Hide()
    if InCombatLockdown() then NS:Release(frame) else ClearOverrideBindings(frame) end
end

function WoWHandheld_ToggleOptions()
    if frame and frame:IsShown() then O:Close() else O:Open() end
end

function O:OnInit()
    table.insert(NS.closeOnCombat, function()
        if frame and frame:IsShown() then frame:Hide(); ClearOverrideBindings(frame) end
    end)
end
