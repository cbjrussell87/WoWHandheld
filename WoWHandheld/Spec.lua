-- Which preset applies: the talent tab with the most points, or the one picked in options.
local _, NS = ...
local Spec = {}
NS.Spec = Spec

local function classData()
    local _, class = UnitClass("player")
    return NS.Classes[class], class
end

-- Points per talent tab. On Forever the tabs are trait groups of one class tree.
local function detect(data)
    if not (C_ClassTalents and C_Traits and C_Traits.GetGroupDisplayInfoByTreeID) then return nil end
    local configID = C_ClassTalents.GetActiveConfigID()
    local config = configID and C_Traits.GetConfigInfo(configID)
    local treeID = config and config.treeIDs and config.treeIDs[1]
    if not treeID then return nil end
    local names, ids = {}, {}
    for _, g in ipairs(C_Traits.GetGroupDisplayInfoByTreeID(treeID) or {}) do
        names[g.groupID] = g.displayName
        ids[#ids + 1] = g.groupID
    end
    local best, bestSpent
    for _, info in ipairs(C_Traits.GetGroupCurrencyInfo(configID, ids) or {}) do
        local spent = 0
        for _, c in ipairs(info.currencyInfos or {}) do spent = spent + (c.spent or 0) end
        local key = data.tabs[names[info.traitNodeGroupID] or ""]
        if key and data[key] and spent > (bestSpent or 0) then best, bestSpent = key, spent end
    end
    return best
end

local current, currentKey
function Spec:Refresh()
    local data = classData()
    current, currentKey = nil, nil
    if not data then return end
    local key = NS.db.rotation.spec
    if key == "AUTO" or not data[key] then
        local ok, found = pcall(detect, data)
        key = ok and found or nil
    end
    key = key or data.order[1]
    current, currentKey = data[key], key
    if NS.OnSpecChanged then NS:OnSpecChanged() end
end

function Spec:Get() return current, currentKey end
function Spec:ClassData() return classData() end

-- Next choice for the options row: AUTO -> each spec with data -> AUTO.
function Spec:Cycle(dir)
    local data = classData()
    if not data then return end
    local list = { "AUTO" }
    for _, key in ipairs(data.order) do if data[key] then list[#list + 1] = key end end
    local at = 1
    for i, key in ipairs(list) do if key == NS.db.rotation.spec then at = i end end
    NS.db.rotation.spec = list[(at - 1 + dir) % #list + 1]
    self:Refresh()
end

function Spec:OnInit() self:Refresh() end
NS:RegisterModule(Spec)
for _, ev in ipairs({ "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED", "ACTIVE_TALENT_GROUP_CHANGED" }) do
    NS:On(ev, function() if NS.db then Spec:Refresh() end end)
end
