-- Shaman presets. Spell names are looked up in your spellbook at runtime, so anything your
-- character doesn't have (yet) is skipped. { "A", "B" } means "A, or B if A isn't known".
--
-- Each spec has:
--   attacks   priority list for the "press this next" prompt, top to bottom
--   reminders upkeep that isn't part of the priority (imbue, shield, totems)
--   bar       spells per button group, most-used first; Setup maps groups to buttons
--   heals     healer cheat sheet shown in the legend and guide
local _, NS = ...
NS.Classes = NS.Classes or {}

local IMBUE = { "Windfury Weapon", "Flametongue Weapon", "Rockbiter Weapon" }

NS.Classes.SHAMAN = {
    order = { "ENHANCEMENT", "RESTORATION", "ELEMENTAL" },
    -- talent tab name -> spec key (used by auto-detect)
    tabs = { Enhancement = "ENHANCEMENT", Restoration = "RESTORATION", ["Elemental Combat"] = "ELEMENTAL", Elemental = "ELEMENTAL" },

    ENHANCEMENT = {
        label = "Enhancement",
        melee = "Stormstrike",   -- used to tell "in melee" from "at range"
        attacks = {
            { spell = "Stormstrike", tip = "Your hardest hit. Press it every time it comes up." },
            { spell = "Lava Lash", tip = "Off-hand strike. Use it right after Stormstrike." },
            { spell = "Flame Shock", every = 12, shared = "shock", tip = "Puts a burn on the target. Refresh it when it runs out." },
            { spell = "Earth Shock", shared = "shock", tip = "Your shock while the burn is ticking. Also stops a spell cast." },
            { spell = "Lightning Bolt", ranged = true, tip = "Only to pull, or while the target is out of reach." },
        },
        reminders = {
            { kind = "imbue", spell = IMBUE, tip = "Weapon imbue fell off." },
            { kind = "buff", spell = "Lightning Shield", every = 600, tip = "Keep Lightning Shield up." },
            { kind = "totem", slot = 2, spell = { "Strength of Earth Totem", "Stoneskin Totem" } },
            { kind = "totem", slot = 4, spell = { "Windfury Totem", "Grace of Air Totem" } },
            { kind = "totem", slot = 1, spell = { "Searing Totem" } },
            { kind = "totem", slot = 3, spell = { "Mana Spring Totem", "Healing Stream Totem" } },
        },
        bar = {
            main    = { "Stormstrike", "Earth Shock", "Flame Shock", { "Lava Lash", "Frost Shock" } },
            second  = { "Lightning Bolt", "Purge", { "Lesser Healing Wave", "Healing Wave" }, "Lightning Shield" },
            totems  = { { "Strength of Earth Totem", "Stoneskin Totem" }, { "Windfury Totem", "Grace of Air Totem" },
                        "Searing Totem", { "Mana Spring Totem", "Healing Stream Totem" } },
            utility = { "Ghost Wolf", IMBUE, "Frost Shock", "Grounding Totem", "Tremor Totem", "Earthbind Totem",
                        "Healing Wave", "Cure Poison", "Cure Disease", "Shamanistic Rage", "Feral Spirit",
                        { "Bloodlust", "Heroism" }, "Chain Lightning", "Stoneclaw Totem" },
        },
    },

    RESTORATION = {
        label = "Restoration",
        healer = true,
        -- Solo / downtime damage. In a group your prompt stays quiet and the legend does the work.
        attacks = {
            { spell = "Flame Shock", every = 12, tip = "Cheap damage while nobody needs healing." },
            { spell = "Lightning Bolt", tip = "Filler when the group is healthy." },
        },
        heals = {
            { spell = "Healing Wave", role = "Big heal", tip = "Slow and efficient. Start it early on the tank." },
            { spell = "Lesser Healing Wave", role = "Fast heal", tip = "Costs more. For someone dropping quickly." },
            { spell = "Chain Heal", role = "Group heal", tip = "Jumps to nearby injured players." },
            { spell = "Riptide", role = "Instant heal", tip = "Instant, and makes the next heal better." },
            { spell = "Earth Shield", role = "Tank shield", tip = "Keep it on the tank." },
            { spell = "Nature's Swiftness", role = "Emergency", tip = "Press it, then Healing Wave is instant." },
            { spell = "Mana Tide Totem", role = "Mana", tip = "Drop it when the group is low on mana." },
            { spell = { "Cleanse Spirit", "Cure Poison" }, role = "Cure poison" },
            { spell = "Cure Disease", role = "Cure disease" },
        },
        reminders = {
            { kind = "buff", spell = { "Water Shield", "Lightning Shield" }, every = 600, tip = "Keep your shield up." },
            { kind = "totem", slot = 3, spell = { "Mana Spring Totem", "Healing Stream Totem" } },
            { kind = "totem", slot = 2, spell = { "Stoneskin Totem", "Strength of Earth Totem" } },
            { kind = "totem", slot = 4, spell = { "Windfury Totem", "Grace of Air Totem" } },
        },
        bar = {
            main    = { "Healing Wave", "Lesser Healing Wave", "Chain Heal", { "Riptide", "Earth Shield", "Nature's Swiftness" } },
            second  = { "Nature's Swiftness", "Purge", { "Cleanse Spirit", "Cure Poison" }, "Cure Disease" },
            totems  = { { "Mana Spring Totem", "Healing Stream Totem" }, { "Stoneskin Totem", "Strength of Earth Totem" },
                        { "Windfury Totem", "Grace of Air Totem" }, "Searing Totem" },
            utility = { "Mana Tide Totem", "Earth Shield", "Earth Shock", "Flame Shock", "Lightning Bolt", "Ghost Wolf",
                        "Tremor Totem", "Grounding Totem", "Poison Cleansing Totem", "Disease Cleansing Totem",
                        { "Water Shield", "Lightning Shield" }, "Ancestral Spirit", "Healing Stream Totem" },
        },
    },
}
