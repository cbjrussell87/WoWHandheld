-- Options panel drawn entirely by the addon (the Blizzard Settings panel is avoided on purpose).
-- D-pad up/down: move, left/right: change, A: toggle/activate, B: close. Touch works too.
local _, NS = ...
local O = {}
NS:RegisterModule(O)

local frame, rows, lines, sel, capturing = nil, nil, {}, 1, false

local function apply() NS.Tweaks:Apply() end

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
        bool("Override UI scale", "scale", "enabled"),
        range("UI scale", "scale", "ui", 0.7, 1.5, 0.05),
        range("Chat font size", "scale", "chatFont", 10, 26, 1, "%d"),
        range("Tooltip scale", "scale", "tooltip", 1, 1.8, 0.05),
        range("Map scroll speed", "map", "scroll", 0.25, 3, 0.25, "x%.2f"),
        range("Map zoom speed", "map", "zoom", 0.25, 3, 0.25, "x%.2f"),
        bool("Sell grey items at vendors", "tweaks", "sellJunk"),
        bool("Auto-repair at vendors", "tweaks", "repair"),
        bool("Auto-loot", "tweaks", "autoLoot"),
        { label = "Radial aim stick",
          text = function() return NS.db.radial.stick == 1 and "Left" or "Right" end,
          change = function() NS.db.radial.stick = NS.db.radial.stick == 1 and 2 or 1 end },
        { label = "Radial button",
          text = function()
              if capturing then return "|cffffff00press a button...|r" end
              return NS.db.radial.key or "Key Bindings menu"
          end,
          change = function(dir)
              if dir < 0 then          -- left clears
                  NS.db.radial.key = false; NS.Radial:ApplyKey()
              elseif frame.EnableGamePadButton then
                  capturing = true; frame:EnableGamePadButton(true)
              end
          end },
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
    local ROW, W = 40, 560
    frame = CreateFrame("Frame", "WoWHandheldOptions", UIParent)
    frame:SetSize(W, #rows * ROW + 110)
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
        line:SetPoint("TOP", 0, -56 - (i - 1) * ROW)
        line:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        line.bg = line:CreateTexture(nil, "BACKGROUND")
        line.bg:SetAllPoints(); line.bg:SetColorTexture(0.2, 0.5, 0.9, 0.35)
        local label = line:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
        label:SetPoint("LEFT", 12, 0); label:SetText(row.label)
        line.value = line:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        line.value:SetPoint("RIGHT", -12, 0)
        -- Touch / mouse: left tap = toggle or increase, right click = decrease.
        line:SetScript("OnClick", function(_, btn)
            sel = i; change(btn == "RightButton" and -1 or 1)
        end)
        lines[i] = line
    end

    -- Used only while capturing a button for the radial.
    frame:SetScript("OnGamePadButtonDown", function(self, button)
        if not capturing then return end
        capturing = false
        self:EnableGamePadButton(false)
        NS.db.radial.key = button
        NS.Radial:ApplyKey()
        refresh()
    end)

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
    capturing = false
    if frame.EnableGamePadButton then frame:EnableGamePadButton(false) end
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
